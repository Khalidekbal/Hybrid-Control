// Furuta Pendulum - Hybrid Control (Swing-Up + Stabilization) - ESP-IDF v5.x
// Hardware: ESP32 + L298N + JGA25-370 12V 210RPM (Arm) + 600PPR Encoder
// (Pendulum)
//
// v6: new swing-up law.
//   1. The energy law now sets an ARM ANGLE target, at most SWING_ARM_DEG, and
//      a PD loop on the arm encoder tracks it. Arm travel is therefore bounded
//      by design and the result barely depends on the L298N/gearbox dead zone.
//   2. As the energy reaches the upright value the target shrinks to 0, so the
//      arm is already near center when the pendulum arrives at the top.
//   3. Handoff guard also checks that the pendulum is catchable and that the
//      arm is near center and slow, so the stabilizer has room to work.
//   4. [w] = swing-up ONLY: stops the motor at the handoff point and reports it.
//      [i] = measure the pendulum's natural frequency from a free swing.

#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "driver/gpio.h"
#include "driver/ledc.h"
#include "driver/uart.h"
#include "esp_attr.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// ============================================================================
// 1. PIN DEFINITIONS & HARDWARE CONFIG
// ============================================================================
#define PIN_ENA GPIO_NUM_5
#define PIN_IN1 GPIO_NUM_19
#define PIN_IN2 GPIO_NUM_21
#define ARM_A GPIO_NUM_25
#define ARM_B GPIO_NUM_26
#define PEN_A GPIO_NUM_32
#define PEN_B GPIO_NUM_33
#define PIN_ESTOP GPIO_NUM_23

#define PWM_FREQ 5000
#define PWM_TIMER LEDC_TIMER_0
#define PWM_MODE LEDC_LOW_SPEED_MODE
#define PWM_CHANNEL LEDC_CHANNEL_0
#define PWM_DUTY_RES LEDC_TIMER_8_BIT
#define PWM_MAX 255

// Encoder resolutions (4x quadrature decoding)
#define PEN_CPR 2400.0f // 600 P/R x 4
#define ARM_CPR 1496.0f // JGA25-370 12V 210RPM (~34:1 * 11 PPR * 4)

// Polarity signs (+1 or -1): flip if positive PWM/angle moves opposite to
// convention
#define MOTOR_SIGN (+1)
#define ARM_ENC_SIGN (+1)
#define PEN_ENC_SIGN (-1) // was +1; runs 5-7: measured pumping = -0.6 x model

// E-STOP input: pin HIGH = stop. Must read HIGH for this many consecutive
// control ticks (5 ms each) to count.
#define ESTOP_DEBOUNCE_TICKS 4 // 4 x 5 ms = 20 ms

// ============================================================================
// 2. PHYSICAL PARAMETERS (User Hardware)
// ============================================================================
#define PENDULUM_MASS_KG 0.040f                   // 40 grams
#define PENDULUM_LENGTH_M 0.135f                  // 135 mm total rod length
#define PENDULUM_COM_M (PENDULUM_LENGTH_M * 0.5f) // 67.5 mm center of mass
#define ARM_LENGTH_M 0.0573f                      // 57.3 mm motor axis to pivot
#define GRAVITY_MPS2 9.81f
#define MOTOR_SUPPLY_V 12.0f
// Natural frequency squared of the hanging pendulum, w0^2 = m*g*l/J1 = 3g/(2L)
// for a uniform rod (= 109.0). [i] measures the real value; then update this line.
// Measured on the rig 15 Dec 2026 from a free swing: T = 0.610 s -> 107.6
// (log tools/logs/run_20261215_190728_i.log)
#define PEND_W0SQ_DEFAULT 107.6f

// ============================================================================
// 3. CONTROL LOOP, SAFETY LIMITS & HYBRID THRESHOLDS
// ============================================================================
#define CTRL_PERIOD_MS 5 // 200 Hz deterministic control loop
#define CTRL_DT (CTRL_PERIOD_MS / 1000.0f)
#define VEL_LPF_ALPHA                                                          \
  0.18f // Low-pass filter on encoder derivative (~8 Hz cutoff at 200 Hz)

// Arm angle limits (prevents 360-deg rotation & wire wrap)
#define ARM_SOFT_ZONE_DEG 50.0f   // Smooth deceleration starts at +/-50 deg
#define ARM_SWING_LIMIT_DEG 70.0f // Swing-up outer limit (+/-70 deg)
#define ARM_BRAKE_LIMIT_DEG 75.0f // Last-ditch full-reverse brake (+/-75 deg)
#define ARM_HARD_LIMIT_DEG 85.0f  // Emergency motor cutoff limit (+/-85 deg)
#define ARM_SOFT_ZONE_RAD (ARM_SOFT_ZONE_DEG * (float)M_PI / 180.0f)
#define ARM_SWING_LIMIT_RAD (ARM_SWING_LIMIT_DEG * (float)M_PI / 180.0f)
#define ARM_BRAKE_LIMIT_RAD (ARM_BRAKE_LIMIT_DEG * (float)M_PI / 180.0f)
#define ARM_HARD_LIMIT_RAD (ARM_HARD_LIMIT_DEG * (float)M_PI / 180.0f)

// Hybrid state transition guards (theta1 = 0 is upright)
#define CAPTURE_ANGLE_DEG 12.0f // Hand over when |theta1| < 12 deg (was 18: all lost catches started at the edge) ...
#define CAPTURE_Z_RAD 0.25f // ...and |theta1 + dtheta1/w0| < this: the unstable
                            // part of the motion, i.e. what must be caught
#define CAPTURE_ARM_DEG 25.0f    // was 40; rig: re-catches at 37-39 deg always failed, normal catches |th0| < 10
#define CAPTURE_ARM_VEL 8.0f    // ...and |dtheta0/dt| < this (rad/s)
#define CAPTURE_E_MIN (0.01f) // change 8: rig catches with |dth1| < 3.5 at 17-18 deg (E < ~0.01) held 2/8
#ifndef CAPTURE_E_MAX
#define CAPTURE_E_MAX (0.045f) // change 32: back from 0.07 (change 31, s10: E 0.069 catch held but took 7.7 s to settle, arm +30 deg); change 16 value
#endif
#define FALLBACK_ANGLE_DEG 35.0f // Fall back to swing-up if |theta1| > 35 deg
#define CAPTURE_ANGLE_RAD (CAPTURE_ANGLE_DEG * (float)M_PI / 180.0f)
#define FALLBACK_ANGLE_RAD (FALLBACK_ANGLE_DEG * (float)M_PI / 180.0f)
#define STAB_ARM_FALLBACK_DEG 50.0f // leave STABILIZE if |theta0| > this (before the 75/85 deg limits)
#define STAB_ARM_FALLBACK_RAD (STAB_ARM_FALLBACK_DEG * (float)M_PI / 180.0f)

// ============================================================================
// 4. CONTROLLER GAINS (Tunable for Hardware Identification)
// ============================================================================
// Swing-up: energy law -> arm angle target -> PD on the arm encoder
#define SWING_ARM_DEG 45.0f // Pumping stroke. was 38; run 2 on rig stalled at 40-88 deg with full stroke
#define SWING_K_E 0.9f      // Stroke reduction as energy nears the target
#define SWING_K_E_OVER 1.0f // Energy removal when over target. was 0.5; series 6 & 8 missed by arriving over-energy
#define SWING_STROKE_MIN 0.35f // change 19: rig: arm strokes under ~13 deg lose energy per half swing (was 0.08; 0.50 whirls, g42)
#ifndef SWING_STROKE_OVER
#define SWING_STROKE_OVER 0.30f // change 29: 0.45 -> 0.30 (s2/s3: 0.45 took E from +0.2..+0.8 to -0.2..-0.8 in one half swing)
#endif
#ifndef SWING_STROKE_OVER_MIN
#define SWING_STROKE_OVER_MIN 0.10f // change 30: 0.25 -> 0.10 (s4/s5: -0.25 took E from +0.01..+0.2 to -0.34 on average; change 12 was for the old flipping law)
#endif
#define SWING_OVER_MIN_E 0.03f // ...applied when E is this far above the target
#define SWING_E_TARGET 0.015f  // In units of m*g*l, slightly above upright (0)
#define SWING_W0SQ_KE 96.0f // swing-up energy only. 107.6 overshoots (g19), 86 undershoots (g20)
// change 27: energy feedback = energy at the last turning point (cos(th1)-1, exact, no velocity),
// held for the next half swing; over-the-top passes set it from the speed at th1 = 0.
// Rig logs: the running estimate swung -0.6..+0.3 inside one half swing (true -0.01..-0.2),
// so the stroke flipped between pumping and removal and the swing stalled 7-38 deg short.
// Stroke near the target = SWING_STROKE_MIN + pumpScale*SWING_K_TP*E_err (sim, 30 rigs: K 1/2/3/4, 2 best).
// SWING_TP_E 0 restores the hybrid_pid_v4 swing-up exactly.
#ifndef SWING_TP_E
#define SWING_TP_E 1
#endif
#ifndef SWING_K_TP
#define SWING_K_TP 1.0f // change 28: 2.0 -> 1.0 (s1: 2.0 locked into a period-2 cycle on the rig, E -0.75 <-> +0.6)
#endif
#define SWING_PUMP_MIN 0.8f  // rad/s, avoids amplifying noise at small swings
#define SWING_PUMP_GAIN 0.8f
#define SWING_LEAD_S 0.045f // was 0.095 (sim); run 1 on rig: arm led pendulum velocity by ~45 deg
#define SWING_KP 50.0f // V per rad of arm error. Run 6 tried 30: worse, reverted
#define SWING_REF_TAU 0.025f // s, low-pass on the arm target (breaks arm<->pendulum slam loop)
#define SWING_KD 0.95f // V per rad/s of arm speed. Run 4 tried 1.4: worse, reverted
#define SWING_WHIRL_E 0.25f   // Energy that counts as "went over the top"
#define SWING_STALL_TICKS 350 // 200 ticks = 1 s; stalled this long -> pump harder
#define SWING_KICK_DEG 25.0f // Arm step that starts the first swing
#define SWING_KICK_ANG_RAD (10.0f * (float)M_PI / 180.0f)
#define SWING_KICK_VEL_RADPS 1.0f
#define SWING_MAX_V 12.0f
#define SWING_ONLY_TIMEOUT_US 20000000LL // [w] gives up after 20 s
#define END_BRAKE_US 800000LL // [w] end (CAPTURE/TIMEOUT): brake, don't coast
// Push-back voltage of the stabilizer's arm limit
#define SWING_BOUNCE_V 4.5f

// Motor sign test ([t] = +pulse, [T] = -pulse), only from IDLE.
// Drives pulseSetV for pulseSetMs, cut early if the arm moves PULSE_ABORT_DEG,
// then reports th0/th1 movement PULSE_SETTLE_US after the drive ends.
// [+]/[-] change the voltage, []]/[[] change the length (IDLE only).
#define PULSE_V 3.0f        // default voltage
#define PULSE_V_MAX 8.0f
#define PULSE_MS 80         // default length
#define PULSE_MS_MAX 400
#define PULSE_SETTLE_US 300000LL
#define PULSE_ABORT_DEG 20.0f

// Stabilization Mode 1: LQR  u = -(K[0]*th0 + K[1]*dth0 + K[2]*th1 + K[3]*dth1)
static float K_LQR[4] = {-1.5f, -1.2f, 22.0f, 2.2f}; // K1 was -0.8 (hybrid_v1); sim with 20 ms delay: 10/10 rigs hold vs 6/10

// Stabilization Mode 2: Pole Placement (full-state feedback)
// PP v1 (session 4): Ackermann on the 5 ms rig model (sim_test/pp_design.py), poles
// s = -25.2 +/- 12.2j (wn 28, zeta 0.9), -8, -2.1 (arm pole = the LQR slow pole). Placeholder was {-1.8,-1.0,26,2.6}.
static float K_PP[4] = {-1.414f, -1.201f, 26.334f, 2.408f};

// Stabilization Mode 3: PID (session 5, sim_test/pid_design.py + pid_arm_scan.py)
// Pendulum PD + arm PID, SAME sign convention as LQR/PP (the old code had every sign reversed):
//   xi += th0*dt (clamped, frozen while the output is saturated, reset at capture)
//   u = -(PID_KP_ARM*th0 + PID_KD_ARM*dth0 + PID_KP_PEN*th1 + PID_KD_PEN*dth1 + PID_KI_ARM*xi)
// The integral is on the ARM angle: an integral of the pendulum angle is uncontrollable on a
// Furuta pendulum (dth1 + bp*th1 - w0sq*int(th1) - Kp*dth0 is constant for any input), its only
// steady effect is an arm offset. The arm integral removes the arm offset (pendulum zero error).
// PID v1 (change 22): P and D gains = LQR v4 (rig-proven), integral designed on the linear loop.
// Was (wrong sign, pendulum integral): KP_PEN 22, KI_PEN 10, KD_PEN 2.2, KP_ARM -1.5, KD_ARM -0.8, limit 0.5.
#ifndef PID_KP_PEN
#define PID_KP_PEN 28.0f // change 26: 26 -> 28 (linear zeta 0.64 -> 0.72); 26 = hybrid_pid_v3; 24 = hybrid_pid_v2
#endif
#ifndef PID_KD_PEN
#define PID_KD_PEN 2.2f
#endif
#ifndef PID_KP_ARM
#define PID_KP_ARM (-1.2f) // change 23: -1.5 -> -1.2 (setting D; the integral now centers the arm)
#endif
#ifndef PID_KD_ARM
#define PID_KD_ARM (-1.2f)
#endif
#ifndef PID_KI_ARM
#define PID_KI_ARM (-0.6f)
#endif
#define PID_INT_LIMIT 1.0f // rad*s: |KI*xi| <= 0.6 V (cancels a pendulum zero error up to ~1.5 deg)

// Optional deadzone compensation for L298N + JGA25-370 gearbox stiction (PWM
// counts, 0..255)
#define MOTOR_DEADZONE_PWM 0
#define STAB_DEADBAND_V 5.2f // change 17: break-away now 5.43 V, keep ~0.25 V below it (5.0 rejected, g39)
#define STAB_DZ_MIN_V 0.05f  // below this |u| no compensation (no chatter at rest)

// ============================================================================
// 5. TYPES & GLOBAL STATE
// ============================================================================
typedef enum {
  STATE_IDLE = 0,
  STATE_SWINGUP,
  STATE_STABILIZE,
  STATE_ESTOP
} hybrid_state_t;

typedef enum {
  CTRL_LQR = 1,
  CTRL_POLE_PLACEMENT = 2,
  CTRL_PID = 3
} stab_mode_t;

// Quadrature state
static portMUX_TYPE enc_mux = portMUX_INITIALIZER_UNLOCKED;
static volatile int32_t armCount = 0;
static volatile int32_t penCount = 0;
static volatile uint8_t armPrev = 0;
static volatile uint8_t penPrev = 0;
static const int8_t QTAB[16] = {0,  -1, 1, 0, 1, 0, 0,  -1,
                                -1, 0,  0, 1, 0, 1, -1, 0};
// Encoder diagnostic ([e]): edges seen on each pin since boot
static volatile uint32_t armEdgeA = 0, armEdgeB = 0;
static volatile uint32_t penEdgeA = 0, penEdgeB = 0;
static bool encDiag = false;

// Control & telemetry state
static hybrid_state_t hybridState = STATE_IDLE;
static stab_mode_t stabMode = CTRL_LQR;
static bool balanceOnly = false;
static bool printing = true;
static bool csvMode = false;

static float prevTheta0 = 0.0f;
static float prevTheta1Raw = 0.0f;
static float dTheta0 = 0.0f;
static float dTheta1 = 0.0f;
static float pidIntegral = 0.0f;
static float lastCmdVolts = 0.0f;
static int lastPwm = 0;
static TaskHandle_t ctrlTaskHandle = NULL;
static bool zeroAtUpright = false;
static bool swingOnly = false;
static float pendW0sq = PEND_W0SQ_DEFAULT;
static int kickDir = 1;
static float pumpScale = 1.0f; // learned; kept between trials until reset
static float diagRef = 0.0f;   // last swing-up arm target (rad), for [h]
static float diagRefRaw = 0.0f; // same, before the low-pass
static float refFilt = 0.0f;    // low-passed arm target (rad)
static bool hiRate = false;    // [h]: 100 Hz D,... lines during SWINGUP
static int diagCounter = 0;
static bool whirling = false;
static int stallTicks = 0;
static float eHold = -2.0f;     // change 27: turning-point energy (m*g*l units)
static float prevDth1 = 0.0f;   // for turning-point detection
static float prevTh1 = (float)M_PI;
static float peakDeg = 0.0f; // closest approach to upright in this trial
static float armMaxDeg = 0.0f;
static int64_t swingStartUs = 0;
static int64_t brakeUntilUs = 0; // end-of-[w] brake active while nowUs < this

// Free-swing identification ([i])
static int idCrossings = -1; // -1 = not running
static int64_t idFirstUs = 0;
static int64_t idStartUs = 0;
static float idPrevPhi = 0.0f;
static float idPeak = 0.0f;
static float idAmpSum = 0.0f;

// Motor sign test pulse ([t]/[T])
static int64_t pulseStartUs = -1; // -1 = no pulse
static float pulseVolts = 0.0f;
static float pulseTh0Start = 0.0f;
static bool pulseDriveDone = false;
static float pulseSetV = PULSE_V;
static int pulseSetMs = PULSE_MS;
static float pulseTh1Start = 0.0f;
static float pulsePeakDth0 = 0.0f;
static int64_t pulseEndUs = 0;

// Debounced E-STOP input
static int estopHighCount = 0;
static bool estopActive = false;

static void start_swingup(bool only) {
  swingOnly = only;
  balanceOnly = false;
  pidIntegral = 0.0f;
  idCrossings = -1;
  kickDir = 1;
  whirling = false;
  stallTicks = 0;
  eHold = -2.0f;
  prevDth1 = 0.0f;
  prevTh1 = (float)M_PI;
  peakDeg = 180.0f;
  refFilt = 0.0f;
  armMaxDeg = 0.0f;
  swingStartUs = esp_timer_get_time();
  hybridState = STATE_SWINGUP;
}

static void ctrl_timer_cb(void *arg) {
  (void)arg;
  if (ctrlTaskHandle != NULL) {
    xTaskNotifyGive(ctrlTaskHandle);
  }
}

// ============================================================================
// 6. HELPERS & INTERRUPTS
// ============================================================================
static inline uint64_t millis_now(void) {
  return (uint64_t)(esp_timer_get_time() / 1000ULL);
}

static inline float wrap_to_pi(float angle) {
  while (angle > (float)M_PI)
    angle -= 2.0f * (float)M_PI;
  while (angle < -(float)M_PI)
    angle += 2.0f * (float)M_PI;
  return angle;
}

static inline float clampf(float x, float lo, float hi) {
  if (x < lo)
    return lo;
  if (x > hi)
    return hi;
  return x;
}

// Pendulum energy relative to upright, in units of m*g*l:
// -2 = hanging at rest, 0 = upright at rest
static inline float pendulum_energy(float th1, float dth1) {
  return 0.5f * dth1 * dth1 / pendW0sq + cosf(th1) - 1.0f;
}

// Is the pendulum in a state the stabilizer can catch?
static bool capture_ready(float th0, float dth0, float th1, float dth1) {
  const float d2r = (float)M_PI / 180.0f;
  return fabsf(th1) < CAPTURE_ANGLE_RAD &&
         fabsf(th1 + dth1 / sqrtf(pendW0sq)) < CAPTURE_Z_RAD &&
         fabsf(th0) < CAPTURE_ARM_DEG * d2r && fabsf(dth0) < CAPTURE_ARM_VEL &&
         pendulum_energy(th1, dth1) > CAPTURE_E_MIN &&
         pendulum_energy(th1, dth1) < CAPTURE_E_MAX;
}

static const char *state_name(hybrid_state_t s) {
  switch (s) {
  case STATE_IDLE:
    return "IDLE";
  case STATE_SWINGUP:
    return "SWINGUP";
  case STATE_STABILIZE:
    return "STABILIZE";
  case STATE_ESTOP:
    return "ESTOP";
  default:
    return "UNKNOWN";
  }
}

static const char *stab_name(stab_mode_t m) {
  switch (m) {
  case CTRL_LQR:
    return "LQR";
  case CTRL_POLE_PLACEMENT:
    return "POLE";
  case CTRL_PID:
    return "PID";
  default:
    return "?";
  }
}

static void IRAM_ATTR armISR(void *arg) {
  (void)arg;
  uint8_t c =
      ((uint8_t)gpio_get_level(ARM_A) << 1) | (uint8_t)gpio_get_level(ARM_B);
  portENTER_CRITICAL_ISR(&enc_mux);
  if ((c ^ armPrev) & 2)
    armEdgeA++;
  if ((c ^ armPrev) & 1)
    armEdgeB++;
  armCount += QTAB[(armPrev << 2) | c];
  armPrev = c;
  portEXIT_CRITICAL_ISR(&enc_mux);
}

static void IRAM_ATTR penISR(void *arg) {
  (void)arg;
  uint8_t c =
      ((uint8_t)gpio_get_level(PEN_A) << 1) | (uint8_t)gpio_get_level(PEN_B);
  portENTER_CRITICAL_ISR(&enc_mux);
  if ((c ^ penPrev) & 2)
    penEdgeA++;
  if ((c ^ penPrev) & 1)
    penEdgeB++;
  penCount += QTAB[(penPrev << 2) | c];
  penPrev = c;
  portEXIT_CRITICAL_ISR(&enc_mux);
}

// ============================================================================
// 7. MOTOR DRIVER (L298N)
// ============================================================================
static void pwmWrite(int duty) {
  ledc_set_duty(PWM_MODE, PWM_CHANNEL, (uint32_t)duty);
  ledc_update_duty(PWM_MODE, PWM_CHANNEL);
}

static void setMotorPwm(int d) {
  d *= MOTOR_SIGN;
  if (d > PWM_MAX)
    d = PWM_MAX;
  if (d < -PWM_MAX)
    d = -PWM_MAX;
  gpio_set_level(PIN_IN1, d > 0 ? 1 : 0);
  gpio_set_level(PIN_IN2, d < 0 ? 1 : 0);
  pwmWrite(abs(d));
  lastPwm = d;
}

static void setMotorVolts(float volts) {
  volts = clampf(volts, -MOTOR_SUPPLY_V, MOTOR_SUPPLY_V);
  lastCmdVolts = volts;

  if (fabsf(volts) < 0.25f) {
    setMotorPwm(0);
    return;
  }

  float norm = volts / MOTOR_SUPPLY_V;
  int pwm = (int)roundf(norm * (float)(PWM_MAX - MOTOR_DEADZONE_PWM));
  pwm += (volts > 0.0f) ? MOTOR_DEADZONE_PWM : -MOTOR_DEADZONE_PWM;
  setMotorPwm(pwm);
}

static void stopMotor(void) {
  lastCmdVolts = 0.0f;
  setMotorPwm(0);
}

// L298N fast stop: ENA high with IN1 = IN2 shorts the motor, so its own
// back-EMF brakes it. No drive voltage is applied.
static void brakeMotor(void) {
  lastCmdVolts = 0.0f;
  gpio_set_level(PIN_IN1, 1);
  gpio_set_level(PIN_IN2, 1);
  pwmWrite(PWM_MAX);
  lastPwm = 0;
}

static void zeroEncoders(bool upright) {
  portENTER_CRITICAL(&enc_mux);
  armCount = 0;
  penCount = 0;
  portEXIT_CRITICAL(&enc_mux);
  zeroAtUpright = upright;
  prevTheta0 = 0.0f;
  prevTheta1Raw = 0.0f;
  dTheta0 = 0.0f;
  dTheta1 = 0.0f;
  pidIntegral = 0.0f;
}

// ============================================================================
// 8. CONTROLLERS (SWING-UP & STABILIZATION)
// ============================================================================
static float compute_swingup_volts(float th0, float dth0, float th1,
                                   float dth1) {
  const float d2r = (float)M_PI / 180.0f;
  float ref;

  // change 27: turning point (dth1 changes sign) -> exact energy cos(th1)-1;
  // pass over the top (th1 changes sign near upright) -> 0.5*dth1^2/w0sq.
  if ((dth1 > 0.0f) != (prevDth1 > 0.0f))
    eHold = cosf(th1) - 1.0f;
  if ((th1 > 0.0f) != (prevTh1 > 0.0f) && fabsf(th1) < 0.5f * (float)M_PI)
    eHold = 0.5f * dth1 * dth1 / pendW0sq;
  prevDth1 = dth1;
  prevTh1 = th1;

  if (fabsf(fabsf(th1) - (float)M_PI) < SWING_KICK_ANG_RAD &&
      fabsf(dth1) < SWING_KICK_VEL_RADPS) {
    // Hanging still: step the arm side to side until the pendulum moves
    ref = (float)kickDir * SWING_KICK_DEG * d2r;
    if (fabsf(th0 - ref) < 8.0f * d2r)
      kickDir = -kickDir;
  } else {
    // Pumping power is dth1*cos(th1)*arm_acceleration. An arm that oscillates
    // as -dth1*cos(th1) accelerates as +dth1*cos(th1), so it always adds energy
    // (and removes it when E is above the target and the sign flips).
    // change 9: kinetic term with the w0sq seen during driven swings (rig logs: 78-101, median ~83)
    float E = 0.5f * dth1 * dth1 / SWING_W0SQ_KE + cosf(th1) - 1.0f;
#if SWING_TP_E
    E = eHold;
#endif
    float pump_amp = sqrtf(2.0f * pendW0sq * fmaxf(E + 2.0f, 0.0f));
    // Use the pendulum state SWING_LEAD_S ahead: cancels filter + arm lag
    float th1_mid = th1 + dth1 * 0.5f * SWING_LEAD_S;
    float dth1_p = dth1 + pendW0sq * sinf(th1_mid) * SWING_LEAD_S;
    float th1_p = th1 + 0.5f * (dth1 + dth1_p) * SWING_LEAD_S;
    float pump = clampf(SWING_PUMP_GAIN * dth1_p * cosf(th1_p) /
                            fmaxf(pump_amp, SWING_PUMP_MIN),
                        -1.0f, 1.0f);
    float E_err = SWING_E_TARGET - E;

    // Self-adjust the pumping strength to this rig's friction
    if (E < 0.0f)
      whirling = false;
    if (!whirling && E > SWING_WHIRL_E) { // went over the top: pump softer
      whirling = true;
      pumpScale = fmaxf(pumpScale * 0.85f, 0.4f);
      stallTicks = 0;
    } else if (!whirling && ++stallTicks > SWING_STALL_TICKS) { // pump harder
      pumpScale = fminf(pumpScale * 1.2f, 2.5f);
      stallTicks = 0;
    }
    float stroke = (E_err > 0.0f)
#if SWING_TP_E // change 27: break-even stroke + proportional term (old law sat on the 0.35 floor near the top)
                       ? clampf(SWING_STROKE_MIN + pumpScale * SWING_K_TP * E_err, SWING_STROKE_MIN, 1.0f)
#else
                       ? clampf(pumpScale * SWING_K_E * E_err, SWING_STROKE_MIN, 1.0f)
#endif
                       : fmaxf(SWING_K_E_OVER * E_err, -SWING_STROKE_OVER);
    if (E_err < -SWING_OVER_MIN_E) // change 12: removal stroke must beat the motor dead band
      stroke = fminf(stroke, -SWING_STROKE_OVER_MIN);
    ref = -stroke * pump * SWING_ARM_DEG * d2r;
  }

  diagRefRaw = ref;
  refFilt += (CTRL_DT / (SWING_REF_TAU + CTRL_DT)) * (ref - refFilt);
  ref = refFilt;
  diagRef = ref;
  float u = SWING_KP * (ref - th0) - SWING_KD * dth0;

  // Last-ditch brake beyond ARM_BRAKE_LIMIT_DEG, before the hard cutoff
  if (fabsf(th0) > ARM_BRAKE_LIMIT_RAD)
    u = (th0 > 0.0f) ? -SWING_MAX_V : SWING_MAX_V;

  return clampf(u, -SWING_MAX_V, SWING_MAX_V);
}


// Pendulum-coupling delay compensation (rig fit 15 Dec 2026: the pendulum feels the
// motor-shaft arm motion ~20 ms late, gearbox backlash). In STABILIZE the pendulum state is
// predicted STAB_PRED_STEPS ticks ahead from the arm motion of the last STAB_PRED_STEPS ticks,
// which the pendulum has not felt yet. 0 = off.
#ifndef STAB_PRED_STEPS
#define STAB_PRED_STEPS 4
#endif
#define STAB_PRED_KP 0.70f // pendulum accel per arm accel (fit_pendulum.py)
#define ARM_HIST_N 8
static float th0Hist[ARM_HIST_N], w0Hist[ARM_HIST_N];
static int armHistIdx = 0;
static float compute_stabilize_volts(float th0, float dth0, float th1,
                                     float dth1, float dt) {
  float u = 0.0f;

  if (STAB_PRED_STEPS > 0) {
    const float T = STAB_PRED_STEPS * CTRL_DT;
    int j = armHistIdx - 1 - STAB_PRED_STEPS;
    while (j < 0)
      j += ARM_HIST_N;
    float dv = dth0 - w0Hist[j];                // arm velocity change not yet felt
    float dx = th0 - th0Hist[j] - w0Hist[j] * T; // arm displacement beyond constant speed
    float g = pendW0sq * sinf(th1);
    float c = cosf(th1);
    float th1p = th1 + dth1 * T + 0.5f * g * T * T + STAB_PRED_KP * c * dx;
    float dth1p = dth1 + g * T + STAB_PRED_KP * c * dv;
    th1 = th1p;
    dth1 = dth1p;
  }

  if (stabMode == CTRL_LQR) {
    u = -(K_LQR[0] * th0 + K_LQR[1] * dth0 + K_LQR[2] * th1 + K_LQR[3] * dth1);
  } else if (stabMode == CTRL_POLE_PLACEMENT) {
    u = -(K_PP[0] * th0 + K_PP[1] * dth0 + K_PP[2] * th1 + K_PP[3] * dth1);
  } else {
    float xi = clampf(pidIntegral + th0 * dt, -PID_INT_LIMIT, PID_INT_LIMIT);
    u = -(PID_KP_ARM * th0 + PID_KD_ARM * dth0 + PID_KP_PEN * th1 + PID_KD_PEN * dth1 +
          PID_KI_ARM * xi);
    // anti-windup: keep the new integral only if the output is not saturated and the arm is
    // not in the soft-limit zone (conditional integration)
    if (fabsf(u) + STAB_DEADBAND_V < MOTOR_SUPPLY_V && fabsf(th0) < ARM_SWING_LIMIT_RAD)
      pidIntegral = xi;
  }

  // Motor dead-band compensation (stabilize only; swing-up unchanged).
  // Rig fit 15 Dec 2026: the arm does not move below ~5.7 V.
  if (fabsf(u) > STAB_DZ_MIN_V)
    u += (u > 0.0f) ? STAB_DEADBAND_V : -STAB_DEADBAND_V;

  // Soft arm boundary protection during stabilization as well
  if (th0 >= ARM_SWING_LIMIT_RAD && u > 0.0f) {
    u = -SWING_BOUNCE_V;
  } else if (th0 <= -ARM_SWING_LIMIT_RAD && u < 0.0f) {
    u = SWING_BOUNCE_V;
  }

  return clampf(u, -MOTOR_SUPPLY_V, MOTOR_SUPPLY_V);
}

// ============================================================================
// 9. HARDWARE INITIALIZATION
// ============================================================================
static void init_uart(void) {
  uart_config_t uart_cfg = {
      .baud_rate = 115200,
      .data_bits = UART_DATA_8_BITS,
      .parity = UART_PARITY_DISABLE,
      .stop_bits = UART_STOP_BITS_1,
      .flow_ctrl = UART_HW_FLOWCTRL_DISABLE,
      .source_clk = UART_SCLK_DEFAULT,
  };
  uart_driver_install(UART_NUM_0, 256, 0, 0, NULL, 0);
  uart_param_config(UART_NUM_0, &uart_cfg);
}

static void init_pwm(void) {
  ledc_timer_config_t timer_cfg = {
      .speed_mode = PWM_MODE,
      .duty_resolution = PWM_DUTY_RES,
      .timer_num = PWM_TIMER,
      .freq_hz = PWM_FREQ,
      .clk_cfg = LEDC_AUTO_CLK,
  };
  ledc_timer_config(&timer_cfg);

  ledc_channel_config_t ch_cfg = {
      .gpio_num = PIN_ENA,
      .speed_mode = PWM_MODE,
      .channel = PWM_CHANNEL,
      .intr_type = LEDC_INTR_DISABLE,
      .timer_sel = PWM_TIMER,
      .duty = 0,
      .hpoint = 0,
  };
  ledc_channel_config(&ch_cfg);
}

static void init_gpio_and_encoders(void) {
  gpio_config_t out_cfg = {
      .pin_bit_mask = (1ULL << PIN_IN1) | (1ULL << PIN_IN2),
      .mode = GPIO_MODE_OUTPUT,
      .pull_up_en = GPIO_PULLUP_DISABLE,
      .pull_down_en = GPIO_PULLDOWN_DISABLE,
      .intr_type = GPIO_INTR_DISABLE,
  };
  gpio_config(&out_cfg);
  stopMotor();

  gpio_config_t enc_cfg = {
      .pin_bit_mask =
          (1ULL << ARM_A) | (1ULL << ARM_B) | (1ULL << PEN_A) | (1ULL << PEN_B),
      .mode = GPIO_MODE_INPUT,
      .pull_up_en = GPIO_PULLUP_ENABLE,
      .pull_down_en = GPIO_PULLDOWN_DISABLE,
      .intr_type = GPIO_INTR_ANYEDGE,
  };
  gpio_config(&enc_cfg);

  gpio_config_t estop_cfg = {
      .pin_bit_mask = (1ULL << PIN_ESTOP),
      .mode = GPIO_MODE_INPUT,
      .pull_up_en = GPIO_PULLUP_ENABLE,
      .pull_down_en = GPIO_PULLDOWN_DISABLE,
      .intr_type = GPIO_INTR_DISABLE,
  };
  gpio_config(&estop_cfg);

  armPrev =
      ((uint8_t)gpio_get_level(ARM_A) << 1) | (uint8_t)gpio_get_level(ARM_B);
  penPrev =
      ((uint8_t)gpio_get_level(PEN_A) << 1) | (uint8_t)gpio_get_level(PEN_B);

  gpio_install_isr_service(0);
  gpio_isr_handler_add(ARM_A, armISR, NULL);
  gpio_isr_handler_add(ARM_B, armISR, NULL);
  gpio_isr_handler_add(PEN_A, penISR, NULL);
  gpio_isr_handler_add(PEN_B, penISR, NULL);
}

// ============================================================================
// 10. MAIN HYBRID CONTROL LOOP (200 Hz)
// ============================================================================
void app_main(void) {
  init_uart();
  init_pwm();
  init_gpio_and_encoders();
  zeroEncoders(false);

  ctrlTaskHandle = xTaskGetCurrentTaskHandle();
  const esp_timer_create_args_t timer_args = {.callback = &ctrl_timer_cb,
                                              .name = "ctrl_200hz"};
  esp_timer_handle_t ctrl_timer = NULL;
  esp_timer_create(&timer_args, &ctrl_timer);
  esp_timer_start_periodic(ctrl_timer, CTRL_PERIOD_MS * 1000ULL);

  printf("\n=== Furuta Pendulum Hybrid Controller ===\n");
  printf("Params: m1=%.3f kg, L1=%.3f m, L0=%.3f m, ArmLimit=+/-%.0f deg\n",
         PENDULUM_MASS_KG, PENDULUM_LENGTH_M, ARM_LENGTH_M,
         ARM_SWING_LIMIT_DEG);
  printf(
      "Zeroing: [z] zero hanging DOWN (-180 deg) | [u] zero UPRIGHT (0 deg)\n");
  printf("Commands: [w] Swing-up only | [g] Go (Hybrid) | [b] Balance-only | "
         "[s] Stop | [i] Measure pendulum\n");
  printf("          [1] LQR | [2] Pole-Placement | [3] PID | [p] Print | [m] "
         "CSV\n");
  printf("          [e] encoder pin diagnostic\n");
  printf("          [t]/[T] motor test pulse +/-%.1fV %d ms | [+]/[-] volts "
         "| []]/[[] length\n\n",
         PULSE_V, PULSE_MS);

  int64_t prevTimeUs = esp_timer_get_time();
  uint32_t printCounter = 0;

  while (1) {
    ulTaskNotifyTake(pdTRUE, portMAX_DELAY);

    int64_t nowUs = esp_timer_get_time();
    float dt = (float)(nowUs - prevTimeUs) * 1e-6f;
    prevTimeUs = nowUs;
    if (dt < 0.001f || dt > 0.05f)
      dt = CTRL_DT;

    // 1. Read encoders atomically
    portENTER_CRITICAL(&enc_mux);
    int32_t aCnt = armCount * ARM_ENC_SIGN;
    int32_t pCnt = penCount * PEN_ENC_SIGN;
    portEXIT_CRITICAL(&enc_mux);

    // theta0: arm angle (rad), 0 at center
    // theta1: pendulum angle (rad), 0 = UPRIGHT, +/-pi = HANGING DOWN
    float theta0 = ((float)aCnt / ARM_CPR) * (2.0f * (float)M_PI);
    float theta1Raw = ((float)pCnt / PEN_CPR) * (2.0f * (float)M_PI);
    float theta1 = zeroAtUpright ? wrap_to_pi(theta1Raw)
                                 : wrap_to_pi(theta1Raw - (float)M_PI);

    // Filtered angular velocities (rad/s)
    float dth0_raw = (theta0 - prevTheta0) / dt;
    float dth1_raw = (theta1Raw - prevTheta1Raw) / dt;
    dTheta0 = VEL_LPF_ALPHA * dth0_raw + (1.0f - VEL_LPF_ALPHA) * dTheta0;
    dTheta1 = VEL_LPF_ALPHA * dth1_raw + (1.0f - VEL_LPF_ALPHA) * dTheta1;
    prevTheta0 = theta0;
    prevTheta1Raw = theta1Raw;
    th0Hist[armHistIdx] = theta0;
    w0Hist[armHistIdx] = dTheta0;
    armHistIdx = (armHistIdx + 1) % ARM_HIST_N;

    // Debounced E-STOP
    if (gpio_get_level(PIN_ESTOP) == 1) {
      if (estopHighCount < 1000)
        estopHighCount++;
    } else {
      estopHighCount = 0;
    }
    estopActive = (estopHighCount >= ESTOP_DEBOUNCE_TICKS);

    // 2. Process UART commands
    uint8_t c = 0;
    while (uart_read_bytes(UART_NUM_0, &c, 1, 0) > 0) {
      pulseStartUs = -1; // any key cancels a running sign-test pulse
      brakeUntilUs = 0;  // ...and the end-of-run brake
      if ((c == 't' || c == 'T') && hybridState == STATE_IDLE) {
        if (estopActive) {
          printf("E-STOP held, cannot pulse\n");
        } else {
          pulseVolts = (c == 't') ? pulseSetV : -pulseSetV;
          pulseTh0Start = theta0;
          pulseTh1Start = theta1;
          pulsePeakDth0 = 0.0f;
          pulseDriveDone = false;
          pulseStartUs = nowUs;
          printf("PULSE %+.1fV for %d ms\n", pulseVolts, pulseSetMs);
        }
      } else if ((c == '+' || c == '-') && hybridState == STATE_IDLE) {
        pulseSetV = clampf(pulseSetV + (c == '+' ? 1.0f : -1.0f), 1.0f,
                           PULSE_V_MAX);
        printf("Pulse set: %.1fV %d ms\n", pulseSetV, pulseSetMs);
      } else if ((c == ']' || c == '[') && hybridState == STATE_IDLE) {
        pulseSetMs += (c == ']') ? 40 : -40;
        if (pulseSetMs < 40)
          pulseSetMs = 40;
        if (pulseSetMs > PULSE_MS_MAX)
          pulseSetMs = PULSE_MS_MAX;
        printf("Pulse set: %.1fV %d ms\n", pulseSetV, pulseSetMs);
      } else if (c == 'g') {
        if (estopActive) {
          printf("E-STOP held, cannot start\n");
        } else if (fabsf(theta0) > ARM_SWING_LIMIT_RAD) {
          printf("Arm is outside +/-%.0f deg, recenter it and press [z]/[u]\n",
                 ARM_SWING_LIMIT_DEG);
        } else {
          start_swingup(false);
          hybridState = (fabsf(theta1) < CAPTURE_ANGLE_RAD) ? STATE_STABILIZE
                                                            : STATE_SWINGUP;
          printf("Hybrid control STARTED (%s)\n", state_name(hybridState));
        }
      } else if (c == 'w') {
        if (estopActive) {
          printf("E-STOP held, cannot start\n");
        } else if (fabsf(theta0) > ARM_SWING_LIMIT_RAD) {
          printf("Arm is off center, recenter it and press [z]\n");
        } else {
          start_swingup(true);
          printf("Swing-up ONLY started\n");
        }
      } else if (c == 'i' && hybridState == STATE_IDLE) {
        idCrossings = 0;
        idStartUs = nowUs;
        idPeak = 0.0f;
        idAmpSum = 0.0f;
        printf("ID: hold the ARM still, lift the pendulum ~30 deg, let go\n");
      } else if (c == 'b') {
        if (estopActive) {
          printf("E-STOP held, cannot start\n");
        } else {
          balanceOnly = true;
          pidIntegral = 0.0f;
          hybridState = STATE_STABILIZE;
          printf("Balance-only STARTED (%s)\n", stab_name(stabMode));
        }
      } else if (c == 's') {
        stopMotor();
        hybridState = STATE_IDLE;
        printf("STOP -> IDLE\n");
      } else if (c == 'z') {
        stopMotor();
        hybridState = STATE_IDLE;
        zeroEncoders(false);
        printf("Encoders zeroed (pendulum DOWN = -180 deg, arm = 0 deg)\n");
      } else if (c == 'u') {
        stopMotor();
        hybridState = STATE_IDLE;
        zeroEncoders(true);
        printf("Encoders zeroed (pendulum UPRIGHT = 0 deg, arm = 0 deg)\n");
      } else if (c == '1') {
        stabMode = CTRL_LQR;
        pidIntegral = 0.0f;
        printf("Stabilizer: LQR\n");
      } else if (c == '2') {
        stabMode = CTRL_POLE_PLACEMENT;
        pidIntegral = 0.0f;
        printf("Stabilizer: POLE_PLACEMENT\n");
      } else if (c == '3') {
        stabMode = CTRL_PID;
        pidIntegral = 0.0f;
        printf("Stabilizer: PID (arm PID + pend PD) KP_ARM %.2f KD_ARM %.2f KI_ARM %.2f KP_PEN %.2f KD_PEN %.2f\n",
               PID_KP_ARM, PID_KD_ARM, PID_KI_ARM, PID_KP_PEN, PID_KD_PEN);
      } else if (c == 'e') {
        encDiag = !encDiag;
        printf("Encoder diagnostic %s\n", encDiag ? "ON" : "OFF");
      } else if (c == 'h') {
        hiRate = !hiRate;
        printf("100 Hz swing-up log %s (D,ms,th0,dth0,th1,dth1,ref,u,E,pumpScale,refRaw)\n",
               hiRate ? "ON" : "OFF");
      } else if (c == 'p') {
        printing = !printing;
      } else if (c == 'm') {
        csvMode = !csvMode;
        printf("Telemetry mode: %s\n", csvMode ? "CSV" : "TEXT");
      } else if (c == 'f' && hybridState == STATE_IDLE) {
        setMotorVolts(5.0f);
      } else if (c == 'r' && hybridState == STATE_IDLE) {
        setMotorVolts(-5.0f);
      }
    }

    // 3. Safety checks (debounced E-STOP & hard arm angle limit)
    if (estopActive) {
      if (hybridState != STATE_IDLE && hybridState != STATE_ESTOP) {
        stopMotor();
        hybridState = STATE_ESTOP;
        printf("E-STOP PIN triggered (held %d ticks) -> motor stopped\n",
               estopHighCount);
      }
    } else if (hybridState != STATE_IDLE && hybridState != STATE_ESTOP &&
               fabsf(theta0) > ARM_HARD_LIMIT_RAD) {
      stopMotor();
      hybridState = STATE_ESTOP;
      printf("SAFETY: Arm exceeded +/-%.0f deg (th0=%.1f deg, dth0=%.1f rad/s) "
             "-> ESTOP\n",
             ARM_HARD_LIMIT_DEG, theta0 * 180.0f / (float)M_PI, dTheta0);
    }

    // Free-swing identification: time 10 half-swings through the bottom
    if (idCrossings >= 0 && hybridState == STATE_IDLE) {
      float phi = wrap_to_pi(theta1 - (float)M_PI); // 0 = hanging
      if (fabsf(phi) > idPeak)
        idPeak = fabsf(phi);
      if (phi * idPrevPhi < 0.0f && fabsf(phi) < 0.5f && idPeak > 0.1f) {
        if (idCrossings == 0)
          idFirstUs = nowUs;
        else
          idAmpSum += idPeak;
        idPeak = 0.0f;
        if (++idCrossings == 11) {
          float amp = idAmpSum / 10.0f;
          float T = (float)(nowUs - idFirstUs) * 1e-6f / 5.0f;
          float w = 2.0f * (float)M_PI * (1.0f + amp * amp / 16.0f) / T;
          pendW0sq = w * w;
          idCrossings = -1;
          printf(">> ID period=%.3fs w0sq=%.1f (now in use until reset)\n", T,
                 pendW0sq);
        }
      }
      if (phi != 0.0f)
        idPrevPhi = phi;
      if (idCrossings >= 0 && nowUs - idStartUs > 20000000LL) {
        idCrossings = -1;
        printf(">> ID timed out, try a bigger swing\n");
      }
    }

    // 4. Hybrid state machine & control law execution
    switch (hybridState) {
    case STATE_IDLE:
      if (brakeUntilUs != 0) {
        if (estopActive || nowUs >= brakeUntilUs) {
          brakeUntilUs = 0;
          stopMotor();
          printf(">> BRAKE released th0=%.1f deg\n",
                 theta0 * 180.0f / (float)M_PI);
        } else {
          brakeMotor();
        }
        break;
      }
      if (pulseStartUs >= 0) {
        int64_t el = nowUs - pulseStartUs;
        float moved = (theta0 - pulseTh0Start) * 180.0f / (float)M_PI;
        if (estopActive) {
          stopMotor();
          pulseStartUs = -1;
          printf(">> PULSE aborted: E-STOP\n");
          break;
        }
        if (fabsf(dTheta0) > pulsePeakDth0)
          pulsePeakDth0 = fabsf(dTheta0);
        if (!pulseDriveDone &&
            (el >= (int64_t)pulseSetMs * 1000 || fabsf(moved) >= PULSE_ABORT_DEG)) {
          pulseDriveDone = true;
          pulseEndUs = nowUs;
        }
        if (!pulseDriveDone) {
          setMotorVolts(pulseVolts);
        } else {
          stopMotor();
          if (nowUs - pulseEndUs >= PULSE_SETTLE_US) {
            printf(">> PULSE %+.1fV %dms: th0 %.1f -> %.1f deg (moved %+.1f) "
                   "peak dth0 %.1f rad/s | th1 %.1f -> %.1f deg\n",
                   pulseVolts, (int)((pulseEndUs - pulseStartUs) / 1000),
                   pulseTh0Start * 180.0f / (float)M_PI,
                   theta0 * 180.0f / (float)M_PI, moved, pulsePeakDth0,
                   pulseTh1Start * 180.0f / (float)M_PI,
                   theta1 * 180.0f / (float)M_PI);
            pulseStartUs = -1;
          }
        }
      } else {
        stopMotor();
      }
      break;
    case STATE_ESTOP:
      stopMotor();
      break;

    case STATE_SWINGUP: {
      float th0_now = fabsf(theta0) * 180.0f / (float)M_PI;
      float th1_now = fabsf(theta1) * 180.0f / (float)M_PI;
      if (th1_now < peakDeg)
        peakDeg = th1_now;
      if (th0_now > armMaxDeg)
        armMaxDeg = th0_now;
      bool ready = capture_ready(theta0, dTheta0, theta1, dTheta1);
      if (ready) {
        printf(">> CAPTURE t=%.2fs th1=%.1f dth1=%.2f th0=%.1f dth0=%.2f "
               "armMax=%.0f\n",
               (float)(nowUs - swingStartUs) * 1e-6f,
               theta1 * 180.0f / (float)M_PI, dTheta1,
               theta0 * 180.0f / (float)M_PI, dTheta0, armMaxDeg);
      }
      if (swingOnly &&
          (ready || nowUs - swingStartUs > SWING_ONLY_TIMEOUT_US)) {
        brakeMotor();
        brakeUntilUs = nowUs + END_BRAKE_US;
        hybridState = STATE_IDLE;
        if (!ready)
          printf(">> TIMEOUT closest=%.1f deg from upright armMax=%.0f\n",
                 peakDeg, armMaxDeg);
      } else if (ready) {
        pidIntegral = 0.0f;
        hybridState = STATE_STABILIZE;
        printf(">> Transition: SWINGUP -> STABILIZE (%s)\n",
               stab_name(stabMode));
        setMotorVolts(
            compute_stabilize_volts(theta0, dTheta0, theta1, dTheta1, dt));
      } else {
        setMotorVolts(compute_swingup_volts(theta0, dTheta0, theta1, dTheta1));
      }
      break;
    }

    case STATE_STABILIZE: {
      if (fabsf(theta1) > FALLBACK_ANGLE_RAD ||
          fabsf(theta0) > STAB_ARM_FALLBACK_RAD) {
        const char *why =
            (fabsf(theta1) > FALLBACK_ANGLE_RAD) ? "pendulum" : "arm";
        if (balanceOnly) {
          stopMotor();
          hybridState = STATE_IDLE;
          printf(">> Fell out of capture region (%s) -> IDLE\n", why);
        } else {
          hybridState = STATE_SWINGUP;
          printf(">> Transition: STABILIZE -> SWINGUP (%s th0=%.1f th1=%.1f)\n",
                 why, theta0 * 57.2958f, theta1 * 57.2958f);
          setMotorVolts(
              compute_swingup_volts(theta0, dTheta0, theta1, dTheta1));
        }
      } else {
        setMotorVolts(
            compute_stabilize_volts(theta0, dTheta0, theta1, dTheta1, dt));
      }
      break;
    }
    }

    // 5a. [h] diagnostic: 100 Hz during swing-up (replaces the 20 Hz line)
    bool diagNow = hiRate && (hybridState == STATE_SWINGUP ||
                               hybridState == STATE_STABILIZE);
    if (diagNow && ++diagCounter >= 2) {
      diagCounter = 0;
      printf("D,%lu,%.1f,%.2f,%.1f,%.2f,%.1f,%.1f,%.2f,%.2f,%.1f\n",
             (unsigned long)(nowUs / 1000), theta0 * 180.0f / (float)M_PI,
             dTheta0, theta1 * 180.0f / (float)M_PI, dTheta1,
             diagRef * 180.0f / (float)M_PI, lastCmdVolts,
             pendulum_energy(theta1, dTheta1), pumpScale,
             diagRefRaw * 180.0f / (float)M_PI);
    }

    // 5. Telemetry output at 20 Hz (every 10 control ticks = 50 ms)
    if (printing && !diagNow && (++printCounter >= 10)) {
      printCounter = 0;
      float th0_deg = theta0 * 180.0f / (float)M_PI;
      float th1_deg = theta1 * 180.0f / (float)M_PI;
      if (encDiag) {
        printf("ENC pen A32=%d B33=%d edgesA=%lu edgesB=%lu cnt=%ld | arm "
               "A25=%d B26=%d edgesA=%lu edgesB=%lu cnt=%ld\n",
               gpio_get_level(PEN_A), gpio_get_level(PEN_B),
               (unsigned long)penEdgeA, (unsigned long)penEdgeB, (long)pCnt,
               gpio_get_level(ARM_A), gpio_get_level(ARM_B),
               (unsigned long)armEdgeA, (unsigned long)armEdgeB, (long)aCnt);
      }
      if (csvMode) {
        // Format: ms,state_id,ctrl_id,th0_deg,dth0,th1_deg,dth1,u_volts,pwm
        printf("%llu,%d,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%d\n",
               (unsigned long long)millis_now(), (int)hybridState,
               (int)stabMode, th0_deg, dTheta0, th1_deg, dTheta1, lastCmdVolts,
               lastPwm);
      } else {
        printf("[%s|%s] th0:%6.1f deg | th1:%6.1f deg | dth1:%5.1f | E:%4.0f%% "
               "| u:%5.2fV (PWM %4d)\n",
               state_name(hybridState), stab_name(stabMode), th0_deg, th1_deg,
               dTheta1, 100.0f + 50.0f * pendulum_energy(theta1, dTheta1), lastCmdVolts,
               lastPwm);
      }
    }
  }
}