# Furuta pendulum: handoff after session 2 (15-16 Dec 2026)

Project: `C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid` (MCT411 Hybrid Control, Ain Shams).
ESP32 on COM5, L298N, ESP-IDF v5.3.2 at `C:\esp\v5.3.2\esp-idf`.
Earlier handoff: `HANDOFF_SESSION1.md`. Every run, change and finding: `TUNING_LOG.md`.

---

## 1. Prompt to start the next chat (copy everything in the box)

```
Continue my Furuta pendulum project (ESP32 on COM5, ESP-IDF v5.3.2). Working folder:
C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid
First read HANDOFF_SESSION2.md fully, then the end of TUNING_LOG.md.

Current state: hybrid_v3 is flashed (best run g25: caught in 1.8 s, balanced 58 s, pend rms 0.61, arm rms 3.9).
Goal: make catches more reliable (now ~7 of 12 catches from swing-up hold) and keep
improving push recovery, one change at a time, tested on the real rig.
Next planned step: see section 8 and the end of TUNING_LOG.md.

Rules (unchanged):
- I am at the rig with my hand on the motor power switch. Flash only after I confirm
  motor power is off. Before a run I say "ready" (arm centered, pendulum hanging, motor on);
  then send z (and h after a reset) and run g directly, without asking again. Do not ask
  before flashing either; just flash (my instructions 16 Dec).
- Do not use PID mode "3" (signs reversed). g (full hybrid) is allowed.
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake or the E-stop.
- Change one parameter at a time, back up main.c to backup/ before editing,
  log every run and change in TUNING_LOG.md.
- Report only what the logs show. Never call simulation results hardware results.
  The rig-fitted simulator has been wrong about 2 of 3 gain changes: use it only as
  a rough filter.
```

---

## 2. Hardware and conventions
- L298N: ENA GPIO5, IN1 19, IN2 21. E-stop pin GPIO23.
- Arm encoder GPIO25/26, ARM_CPR 1496 (11 PPR x4 x34:1, encoder on the motor shaft, before the gearbox output).
- Pendulum encoder GPIO32/33, 2400 CPR.
- Signs: PEN_ENC_SIGN = -1 (this fix made swing-up work), MOTOR_SIGN = +1, ARM_ENC_SIGN = +1.
- Angles: th0 = arm, th1 = pendulum, 0 = upright, +/-180 = hanging. 200 Hz loop (5 ms), velocity LPF alpha 0.18.
- Gearbox backlash 2-3 deg (coupler is rigid). Because of it, the pendulum responds to the motor-shaft arm motion about 20 ms late. This is the key rig fact.
- The pendulum can rest upright on its own bearing friction within ~0.8 deg (frozen-looking readings are normal).

## 3. Commands
Build / flash (PowerShell; flash only with motor power OFF and after the user's yes):
```
. C:\Espressif\tools\Microsoft.v5.3.2.PowerShell_profile.ps1 *> $null; idf.py build
. C:\Espressif\tools\Microsoft.v5.3.2.PowerShell_profile.ps1 *> $null; idf.py -p COM5 flash
```
Serial session (must be stopped before flashing, restarted after):
- Start in a terminal tab: `python tools\furuta_serial.py run --port COM5`
- Check: `python tools\furuta_serial.py status`
- Send a key: `python tools\furuta_serial.py send KEY` (from tools/). Logs go to `tools/logs/` (session_*.log and run_*_KEY.log).
- `BLOCKED = set("3")`. Keys: `z` zero encoders (pendulum hanging still, arm centered), `h` toggles the 100 Hz D-line log (check the reply says ON; it resets to OFF after a flash/reset), `g` full hybrid, `s` stop, `w` swing-up only, `b` balance only from a hand-held upright start.

Standard run: user says "ready" (arm centered, pendulum hanging still, motor on) -> `z` (+ `h` after a reset) -> ask for yes -> from tools/: `python g_run.py 40` (or 60). It sends g, waits, sends s, prints every capture/transition and per-STABILIZE stats (pendulum and arm rms/max after the first second).

D-line columns (after `D,`): ms, th0, dth0, th1, dth1, ref, u, E, pumpScale, refRaw.

## 4. Firmware (main/main.c) as in hybrid_v2
- Swing-up: energy law setting an arm-angle target (SWING_ARM_DEG 45, SWING_K_E 0.9, SWING_K_E_OVER 1.0, SWING_E_TARGET 0.015, SWING_LEAD_S 0.045, SWING_KP 50, SWING_KD 0.95, SWING_REF_TAU 0.025).
- Capture (SWINGUP -> STABILIZE): |th1| < 18 deg, |th1 + dth1/w0| < 0.25, |th0| < 40 deg (CAPTURE_ARM_DEG), |dth0| < 8.
- Fallback (STABILIZE -> SWINGUP): |th1| > 35 deg or |th0| > 50 deg (STAB_ARM_FALLBACK_DEG). In `b` mode the fallback goes to IDLE.
- LQR: `K_LQR = {-1.5f, -1.2f, 22.0f, 2.2f}` on [th0, dth0, th1, dth1].
- Dead-band compensation: +/-5.5 V added to the LQR output when |u| > 0.05 V (STAB_DEADBAND_V, rig dead band ~5.7 V).
- 20 ms pendulum predictor (STAB_PRED_STEPS 4, STAB_PRED_KP 0.70) using the arm history ring buffer (ARM_HIST_N 8), applied at the start of compute_stabilize_volts.
- Safety (never loosen): 75 deg arm brake, 85 deg cutoff (E-stop), E-stop pin.
- w0sq = 107.6 (measured).

## 5. Rig model (fitted from logs, sim_test/)
Dead band 5.7 V, Bu 78.3 rad/s^2 per V above the dead band, arm damping 19.9 /s, w0sq 107.6, coupling 0.70, pendulum dry friction ~1.5 rad/s^2, plus the 20 ms coupling delay.
Simulator `sim_test/sim_rig.c` runs the real main.c on this model:
`gcc -O3 -w -Imock -DSRC='"../main/main.c"' sim_rig.c -o sim_rig -lm`
Env: CPLD (coupling delay ms, 20 reproduces the rig), INIT, K (comma separated, needs the SIMINIT build), DZC, DELAY, VD, BUF, AF, BL, FHZ, RATIO, MFRAC.
Hybrid batch evaluation: `bash g_eval2.sh BINARY "CPLD=20 K=..." label` (10 rigs x 40 s) and `g_eval3.sh` with `SEEDS="401 ... 430"` for 30 fresh rigs (its "in 10 runs" and "median" labels are wrong for 30 seeds; read the hold count and the catch total).

## 6. Releases (each folder: main.c, sdkconfig, 3 binaries, README with the esptool command)
| Release | What | Rig result |
|---|---|---|
| swingup_v1 | First working swing-up (PEN_ENC_SIGN -1) | run 8 |
| swingup_v2 | SWING_K_E_OVER 1.0 | series B 9/9 captures |
| hybrid_v1 | + predictor, K {-1.5,-0.8,22,2.2}, dead-band comp, arm fallback | 5/5 runs ended balanced, first catch held 1/5, arm rms 11-12 |
| hybrid_v2 | hybrid_v1 with K1 -0.8 -> -1.2 | first catch held 4/4 (g9-g12), holds 24-55 s until stopped, pend rms 0.7-1.1, arm rms 4-6 |
| **hybrid_v3 (on the board)** | v2 + changes 7, 8, 10, 11, 12 (see its README) | g25: caught 1.8 s, held 58.4 s, pend rms 0.61, arm rms 3.9 |

## 7. What was learned in this session (details in TUNING_LOG.md)
Worked:
- Predictor for the 20 ms lag (sim 0/10 -> 6/10 balance; made hardware balancing possible).
- Arm fallback at 50 deg (recovers lost catches into swing-up instead of E-stop).
- K1 -0.8 -> -1.2 (hybrid_v2): biggest rig improvement.

Failed on the rig and reverted (sim said better each time):
- Change 2, fitted dlqr K {-4.509,-2.085,49.935,4.787}: +/-12 V chatter at ~20 Hz, 7 catches all lost.
- Change 3, capture energy window -0.01 < E < 0.07: catch with ideal energy still lost; no better.
- Change 5, K3 2.2 -> 2.0: sustained 1.25 Hz wobble, arm +/-40 deg, both catches lost.
- Not applied: capture arm limit 40 -> 20 deg (no sim support), smaller dead-band comp 4.5/3.5 V (sim 0/10).

Rig behaviour of hybrid_v2:
- Catches straight from swing-up: ~7 held, 5 lost (g9-g15). Lost catches: slow arrivals (|dth1| ~1.5-3 rad/s, pendulum drifts over while the arm runs to 50 deg) and some fast ones (|dth1| ~5.6, growing arm oscillation).
- Re-catches right after a fallback with the arm already at 37-39 deg always fail within 0.1-2 s (capture allows 40, fallback is 50).
- Sometimes swing-up passes upright too fast for 20-40 s before capturing.
- Push test (g14, user confirmed the taps): a medium push (pendulum ~12 deg) recovered with the arm swinging +/-45 deg; sharp taps (pendulum 13-46 deg at 6-13 rad/s) sent it to SWINGUP; no E-stop.
- The arm sits a little off center while balancing (about -5 to +15 deg).

## 8. Next steps (one at a time, on the rig)
1. ~~K1 -1.2 -> -1.4~~ tried 16 Dec (g16): persistent 1.6 Hz wobble, reverted. K1 -1.2 stays.
2. **Change 7 (in test): capture arm limit 40 -> 25 deg** (rig evidence: all 32 normal captures had |th0| < 10).
3. Then push-recovery tests again, and a long hold (e.g. 120 s) for the report.
4. Possibly reduce the slow-arrival losses (capture only when |dth1| is above some minimum), test on the rig.

## 9. Log of corrections made in this session (so they are not repeated)
- There are 15 rig capture states in sim_test/capture_states.csv (not 17).
- The coupling (pendulum accel per arm accel) is +0.70, same sign as the model (an early -0.6 estimate was a regression artifact).
- The sim INIT must also set the firmware velocity filters (fixed).
- Angle check before `b`: parse ` th1:` not `dth1:`.
- `h` toggles: check the reply says ON.
- After `s` or a cutoff the arm can coast to about +/-150 deg (noted, safety limits unchanged).


## Update 16 Dec 01:51: hybrid_v4 saved (best)
releases/hybrid_v4 = hybrid_v3 + CAPTURE_E_MAX 0.045 + STAB_DEADBAND_V 5.2 + SWING_STROKE_MIN 0.35. g43: caught 7.6 s first try, held 52.6 s to stop. The coupler re-tightening changed the motor (break-away 5.43 V). Always zero with tools/zero_when_still.py (a zero taken while the pendulum swings offsets upright; g35 was invalid). See TUNING_LOG.md changes 14-20.
