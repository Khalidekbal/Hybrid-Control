function R = furuta_rig_params
%FURUTA_RIG_PARAMS  Numbers of the rig model and the controller, for calculations (design_lqr, design_pp,
% plant simulation, report). The ESP32 uses the values stored inside hardware/furuta_esp32.slx (Model
% Workspace); run_all warns if the two differ.
%
% Every controller number comes from the ESP-IDF reference firmware
%   esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW/main.c
% (change 32, the binary proven on the rig, 16 Dec 2026). "main.c:NNN" = line in that file.
% Plant numbers come from the rig-log fits in esp coding/code_test_hybrid/sim_test
% (fit_motor.py, fit_pendulum.py, fit_lag.py; sim_rig.c lines 13-14).
%
% Conventions (main.c:750-755):
%   th0 = arm angle (rad), 0 = arm center at the moment of zeroing ('z')
%   th1 = pendulum angle (rad), 0 = UPRIGHT, +/-pi = hanging, wrapped to [-pi, pi]
%   u   = motor command in volts, +u = IN1 (GPIO19) high, IN2 (GPIO21) low
% The old MATLAB convention (theta1 = 0 down, pi up, "alpha" from upright) is NOT used here.

%% ---------------- Timing ----------------
R.Ts       = 0.005;          % s, 200 Hz control loop (main.c:85)
R.TsLog    = 0.010;          % s, 100 Hz D-line log (main.c:1049, every 2nd tick)

%% ---------------- Hardware / pins (main.c:37-65) ----------------
R.hw.pinENA   = 5;           % PWM, 5 kHz, 8 bit (main.c:37,46,50)
R.hw.pinIN1   = 19;          % high for +volts (main.c:434)
R.hw.pinIN2   = 21;
R.hw.pinArmA  = 25;  R.hw.pinArmB = 26;
R.hw.pinPenA  = 32;  R.hw.pinPenB = 33;
R.hw.pinEstop = 23;          % input with pull-up, HIGH = stop (main.c:63,769)
R.hw.pwmFreq  = 5000;
R.hw.pwmMax   = 255;
R.hw.supplyV  = 12.0;        % MOTOR_SUPPLY_V (main.c:75)
R.hw.minV     = 0.25;        % |u| < 0.25 V -> PWM 0 (main.c:444)
R.hw.armCPR   = 1496;        % ARM_CPR, x4 quadrature (main.c:55)
R.hw.penCPR   = 2400;        % PEN_CPR (main.c:54)
R.hw.armSign  = +1;          % ARM_ENC_SIGN (main.c:60)
R.hw.penSign  = -1;          % PEN_ENC_SIGN (main.c:61)
R.hw.motorSign = +1;         % MOTOR_SIGN (main.c:59)
R.hw.estopTicks = 4;         % ESTOP_DEBOUNCE_TICKS, 4 x 5 ms = 20 ms (main.c:65)
R.hw.comPort  = 'COM5';

%% ---------------- Rig plant model (fitted from rig logs, sim_test) ----------------
% Arm (motor-shaft side, what the encoder sees):
%   ddth0 = Bu*dz(u) - a*dth0,  dz(u) = sign(u)*max(|u| - Vd, 0)
% Pendulum:
%   ddth1 = w0sq*sin(th1) + sin(th1)cos(th1)*dth0^2 - bp*dth1 - Tp*tanh(dth1/0.05)
%           + Kp*cos(th1)*ddth0(t - 20 ms)
P.Bu      = 78.3;            % rad/s^2 per V above the dead band (fit_motor.py)
P.a       = 19.9;            % 1/s, arm damping (fit_motor.py)
P.Vd      = 5.7;             % V, drive dead band (fit; break-away later measured 5.43 V)
P.w0sq    = 107.6;           % 1/s^2, measured free swing T = 0.610 s (main.c:80)
P.Kp      = 0.70;            % pendulum accel per arm accel (fit_pendulum.py; geometry 0.0573*107.6/9.81 = 0.628)
P.delay   = 0.020;           % s, arm -> pendulum coupling delay, gearbox backlash (fit_lag.py)
P.bp      = 0.2;             % 1/s, pendulum viscous (sim_rig.c rbp)
P.Tp      = 1.5;             % rad/s^2, pendulum dry friction (sim_rig.c rTp)
P.TpVel   = 0.05;            % rad/s, tanh smoothing of the dry friction (sim_rig.c)
P.g       = 9.81;            % GRAVITY_MPS2 (main.c:74)

% Physical equivalent of the arm model for the Simscape Electrical DC motor
% (all reflected to the gearbox output, which is where th0 is measured):
%   Bu = Kt/(Ra*J),  a = (Kt*Ke/Ra + b)/J,  Ke = Kt
P.motor.Kt = 0.1668;         % N*m/A at the output (Parameter-Estimation, sim_rig.c K)
P.motor.Ra = 4.2;            % ohm (Parameter-Estimation, sim_rig.c R)
P.motor.La = 1e-4;           % H, kept small: the fit has no electrical lag
P.motor.J  = P.motor.Kt/(P.motor.Ra*P.Bu);              % 5.07e-4 kg*m^2
P.motor.b  = P.a*P.motor.J - P.motor.Kt^2/P.motor.Ra;    % 3.47e-3 N*m*s/rad
assert(P.motor.b > 0, 'motor damping must be positive');

% Pendulum rigid body that reproduces w0sq and Kp exactly (uniform 135 mm, 40 g rod; main.c:70-72).
% The CAD (Pendulum.STEP ~80 mm, pivot 37.5 mm from the arm axis) is used for the visual only.
P.pend.m    = 0.040;                         % kg
P.pend.L    = 0.135;                         % m, rod
P.pend.l    = P.pend.L/2;                    % m, pivot -> COM
P.pend.J1   = P.pend.m*P.g*P.pend.l/P.w0sq;  % kg*m^2 about the pivot -> w0sq = 107.6
P.pend.Icom = P.pend.J1 - P.pend.m*P.pend.l^2;  % about the COM, transverse
P.pend.Iax  = 1e-8;                          % about the rod axis (slender)
P.pend.rEff = P.Kp*P.g/P.w0sq;               % m, radial COM distance that gives Kp = 0.70 (0.0638)
P.pend.rCAD = 0.037486925233454;             % m, CAD pivot radius (pendulum_joint_OriginTransform)
P.pend.cadRoll = 0.326166593;                % rad, CAD rod tilt in the pendulum CAD frame (URDF)
R.plant = P;

%% ---------------- Velocity estimate (main.c:87, 758-761) ----------------
R.velAlpha = 0.18;           % VEL_LPF_ALPHA: d = 0.18*raw + 0.82*d

%% ---------------- Safety and hybrid guards (main.c:91-114) ----------------
d2r = pi/180;
C.armSwingLimit  = 70*d2r;   % ARM_SWING_LIMIT_DEG: 'g' refused, PID integral frozen, soft boundary
C.armBrakeLimit  = 75*d2r;   % ARM_BRAKE_LIMIT_DEG: swing-up full reverse brake (never loosen)
C.armHardLimit   = 85*d2r;   % ARM_HARD_LIMIT_DEG: motor cutoff -> ESTOP (never loosen)
C.captureAngle   = 12*d2r;   % CAPTURE_ANGLE_DEG
C.captureZ       = 0.25;     % CAPTURE_Z_RAD, |th1 + dth1/w0|
C.captureArm     = 25*d2r;   % CAPTURE_ARM_DEG
C.captureArmVel  = 8.0;      % CAPTURE_ARM_VEL rad/s
C.captureEmin    = 0.01;     % CAPTURE_E_MIN
C.captureEmax    = 0.045;    % CAPTURE_E_MAX (change 32)
C.fallbackAngle  = 35*d2r;   % FALLBACK_ANGLE_DEG
C.stabArmFallback = 50*d2r;  % STAB_ARM_FALLBACK_DEG (never loosen)
C.w0sq           = 107.6;    % PEND_W0SQ_DEFAULT, used by E, capture and predictor

%% ---------------- Swing-up (main.c:120-160, 486-559) ----------------
C.swArmRad     = 45*d2r;     % SWING_ARM_DEG
C.swKE         = 0.9;        % SWING_K_E (only for SWING_TP_E 0, not used)
C.swKEover     = 1.0;        % SWING_K_E_OVER
C.swStrokeMin  = 0.35;       % SWING_STROKE_MIN
C.swStrokeOver = 0.30;       % SWING_STROKE_OVER (change 29)
C.swStrokeOverMin = 0.10;    % SWING_STROKE_OVER_MIN (change 30)
C.swOverMinE   = 0.03;       % SWING_OVER_MIN_E
C.swEtarget    = 0.015;      % SWING_E_TARGET
C.swKTP        = 1.0;        % SWING_K_TP (change 28)
C.swPumpMin    = 0.8;        % SWING_PUMP_MIN
C.swPumpGain   = 0.8;        % SWING_PUMP_GAIN
C.swLead       = 0.045;      % SWING_LEAD_S
C.swKP         = 50.0;       % SWING_KP V/rad
C.swRefTau     = 0.025;      % SWING_REF_TAU s
C.swKD         = 0.95;       % SWING_KD V/(rad/s)
C.swWhirlE     = 0.25;       % SWING_WHIRL_E
C.swStallTicks = 350;        % SWING_STALL_TICKS
C.swKickRad    = 25*d2r;     % SWING_KICK_DEG
C.swKickAng    = 10*d2r;     % SWING_KICK_ANG_RAD
C.swKickVel    = 1.0;        % SWING_KICK_VEL_RADPS
C.swKickFlip   = 8*d2r;      % flip when within 8 deg (main.c:504)
C.swMaxV       = 12.0;       % SWING_MAX_V
C.bounceV      = 4.5;        % SWING_BOUNCE_V (soft boundary in STABILIZE)

%% ---------------- Stabilizers (main.c:173-211, 562-619) ----------------
% key 1: LQR v2 (LQR with arm integral), design_lqr([2.887 0.8 0 0 0.5], 1); 17 Dec, rig-tested
% (releases/LQR_v2_20261217; sim study analysis/lqi_sim_study.m).
% main.c LQR was K = [-1.5 -1.2 22.0 2.2], no integral (= design_lqr Q ~ diag(2.9,0.2,0,0), R 1).
C.K_LQR  = [-1.823 -1.396 33.038 3.154];       % key 1
C.KI_LQR = -0.586;                             % arm integral for key 1 (0 = plain LQR as in main.c)
% key 2: PP v2 (pole placement with arm integral), design_pp([-25.2+/-12.21i -7.991 -2.102 -0.5]); 17 Dec.
% = main.c poles + an integral pole at -0.5. (The damped version with -12 instead of -7.991,
% K [-2.761 -1.666 32.284 3.144] Ki -1.050, lost both catches on the rig: sl_pp2_r1.)
% main.c PP was K = [-1.414 -1.201 26.334 2.408], no integral (poles -25.2+/-12.21i, -7.99, -2.10).
C.K_PP  = [-1.887 -1.278 27.524 2.527];        % key 2
C.KI_PP = -0.706;                              % arm integral for key 2 (0 = plain PP as in main.c)
C.pid.KP_ARM = -1.2;  C.pid.KD_ARM = -1.2;  C.pid.KI_ARM = -0.6;   % key 3
C.pid.KP_PEN = 28.0;  C.pid.KD_PEN = 2.2;
C.pid.intLimit = 1.0;        % PID_INT_LIMIT rad*s
C.predSteps = 4;             % STAB_PRED_STEPS -> T = 20 ms
C.predKp    = 0.70;          % STAB_PRED_KP
C.histN     = 8;             % ARM_HIST_N
C.dbV       = 5.2;           % STAB_DEADBAND_V
C.dbMinV    = 0.05;          % STAB_DZ_MIN_V
C.supplyV   = 12.0;
C.Ts        = R.Ts;
R.ctrl = C;

%% ---------------- Defaults for runs ----------------
R.run.stabMode = 3;          % 1 LQR, 2 PP, 3 PID (board boots in LQR; set explicitly per run)
end
