# MATLAB_LOG — Furuta pendulum, MATLAB / Simulink / Simscape phase

Every change and every run of the MATLAB phase. Labels: **SIMULATION** (model only), **RIG** (hardware data),
**LINEAR** (analysis). Reference for all controller numbers: ESP-IDF
`esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW/main.c` (change 32). The ESP-IDF project is not
changed by this work. MATLAB R2026a (Simscape Multibody/Electrical, Stateflow, Simulink Coder, Arduino support package).

New work lives in `Rig/` (old folders are kept; see section "Review fixes").

| Folder | Content |
|---|---|
| `Rig/params/furuta_rig_params.m` | the one parameter file (plant fit + every main.c number with line refs) |
| `Rig/plant/` | `build_rig_plant.m` -> `furuta_rig_plant_lib.slx` ("Rig Plant"), `rig_plant_setup.m`, `rig_ref_sim.m` (sim_rig.c equations), probes |
| `Rig/validation/` | log reader, plant cross-check, plant-vs-rig validation, pendulum delay check |
| `Rig/results/` | CSV / console outputs of every run below |

---

## 16 Dec 2026 — session M1

### M1.1 Environment (checked)
MATLAB R2026a runs from the assistant's shell (`matlab -batch`). Licensed: Simulink, Simscape, Simscape Multibody,
Simscape Electrical, Stateflow, Simulink Coder, Embedded Coder, MATLAB Coder, Control System, SL Control Design, SL Design Opt.
Installed support packages: Simulink Support Package for Arduino Hardware, MinGW-w64.

### M1.2 CAD check (finding)
`CAD/STEPFILES/Pendulum.STEP` spans ~80 mm along the rod (rig rod: 135 mm); `Arm.STEP` puts the pendulum pivot 37.5 mm from
the arm axis (main.c: 57.3 mm). The old base model computed the pendulum inertia from this geometry at 7850 kg/m^3 (steel),
which is where w0sq ~177 came from (review item A1). **Decision:** STEP files kept for the visuals only; pendulum mass/COM/
inertia are rig-equivalent values (`furuta_rig_params`): 40 g uniform 135 mm rod with J1 = m g l / 107.6 (w0sq exact) and the
COM placed 63.8 mm from the arm axis so that the Multibody coupling equals the fitted 0.70 (main.c geometry gives 0.628).

### M1.3 Plant model built (`build_rig_plant.m`)  — SIMULATION
- Drive: main.c PWM quantisation (round(255 u/12), |u| < 0.25 V -> 0, duty/256 as ESP32 LEDC and sim_rig.c) then the fitted
  5.7 V dead band -> Controlled Voltage Source.
- Simscape Electrical DC Motor (output-referred): Kt = Ke = 0.1668, Ra 4.2 ohm, La 0.1 mH, J = Kt/(Ra Bu) = 5.07e-4,
  b = a J - Kt^2/Ra = 3.47e-3 -> exactly Bu 78.3, a 19.9. Rotor moves: inertia, friction, back-EMF act (fixes A3 locked rotor).
- Motor shaft angle/velocity/acceleration -> Transport Delay (P.delay, default 20 ms) -> Multibody arm joint (input motion).
- Pendulum joint free; viscous 0.2 /s and dry 1.5 rad/s^2 friction as joint torque. Gravity 9.81.
- Probe (`probe_rig_plant.m`): pendulum hangs at joint q = 0 -> q1up = pi; coupling sign -> s1 = +1; +12 V step: speed
  24.79 rad/s (= Bu*(12-5.7)/a), positive direction.

### M1.4 Cross-check Simscape vs sim_rig.c equations — SIMULATION
`crosscheck_plant.m`, logged u of s4 replayed open loop from t = 0.5 s: arm th0 identical within 1.4e-3 rad over 3 s.
Pendulum: 1.7e-2 rad (1 s) / 0.46 rad (3 s, chaotic swing) vs sim_rig.c equations; with the centrifugal term sin*cos*dth0^2
taken from the **delayed** arm speed (what Multibody does: the arm carrying the pendulum is the delayed one) the difference is
6e-4 rad (1 s) and 1.2e-3 rad (3 s). => the Simscape plant implements the fitted model; the only difference to sim_rig.c is
that one term (sim_rig.c uses the current arm speed).

### M1.5 Plant vs rig logs, open-loop windows — RIG logs vs SIMULATION
`validate_plant_vs_rig.m`: 16 logs of the final firmware, 4804 windows of 0.3 s, start from the logged state, logged u replayed
(results/plant_validation_windows.csv, plant_validation_console.txt). Median rms error:

| windows | n | full model th0 / th1 (deg) | no 20 ms delay | no dead band |
|---|---|---|---|---|
| swing-up | 1076 | 3.25 / 5.56 | 3.25 / 4.66 | 49.3 / 31.9 |
| near upright (\|th1\| < 40 deg) | 3728 | 1.27 / 1.41 | 1.27 / 1.39 | 54.4 / 76.3 |

24 of the windows on the Simscape plant itself: median rms th0 1.11, th1 0.86 deg; max |Simscape - equations| 0.06 / 0.10 deg.
Caveat: the log has u for every 2nd 5 ms tick only (the other tick is assumed equal).
Reading: dead band essential (errors x15-50 without it); the open-loop 0.3 s windows do **not** separate 0 vs 20 ms delay.

### M1.6 Coupling-delay check, pendulum only — RIG logs (finding for the report)
`validate_pendulum_delay.m` = sim_test/fit_lag.py in MATLAB (near-upright runs, 0.12 s windows driven by the LOGGED arm
acceleration). rms th1 error (deg) for delay 0/10/20/30/40 ms:

| data | window start velocity | 0 | 10 | 20 | 30 | 40 | best |
|---|---|---|---|---|---|---|---|
| 15 Dec b1,b2,b3,g1 (session-2 fit set) | logged filtered dth1 (= fit_lag.py) | 1.91 | 1.07 | **0.58** | 1.27 | 2.09 | 20 ms |
| same | central difference (no lag) | **0.91** | 1.09 | 2.10 | 3.10 | 3.80 | 0 ms |
| 16 Dec final firmware, 16 logs | logged filtered dth1 | 1.86 | **1.31** | 1.44 | 1.82 | 1.81 | 10 ms |
| same | central difference | **1.93** | 2.19 | 2.75 | 2.81 | 2.36 | 0 ms |

The original fit_lag.py on the 15 Dec logs gives the same 20 ms (0.65 deg). The 20 ms appears only when each window starts
from the firmware's low-passed velocity (alpha 0.18, ~23 ms lag); with an unlagged start velocity the open-loop data fit best
with **no** delay. So the "20 ms gearbox delay" is at least partly the velocity-filter lag, which would also explain why the
20 ms predictor made balancing possible. Not settled: session 2 also had closed-loop evidence (sim_rig.c failed like the rig
only with CPLD 20). **Decision:** keep 20 ms as the default (user's spec, same as sim_rig CPLD=20), make the delay a parameter
(`RigP.delay`), and judge 0 vs 20 ms later by how well the closed-loop simulation reproduces the rig statistics.

### M1.7 Controller port (Rig/controller) — SIMULATION check against main.c
Pure MATLAB functions, one per main.c routine: `furuta_sense_step` (encoders, velocity LPF 0.18, arm history, E-stop
debounce, main.c:744-775), `furuta_swingup_volts` + `furuta_swingup_start` (486-559, 300-316), `furuta_stabilize_volts`
(predictor -> law -> dead-band 5.2 V -> soft boundary -> clamp, 562-619), `furuta_capture_ready` (355-362), guards
(`furuta_go_ok`, `furuta_stab_fallback`, `furuta_arm_hard_limit`). Constants come from `furuta_rig_params` through
`furuta_ctrl_const` (coder.const: folded in at build time, no second copy of any number).
Check: sim_rig.c compiled with the final main.c (copy built in the scratch folder, ESP-IDF tree untouched), seed 0, CPLD=20,
vs `furuta_loop_sim.m` (same plant equations + the MATLAB functions + a main.c-style supervisor):
first STABILIZE 5.095 s (MATLAB) vs 5.10 s (C, 10 ms log) for LQR, PP and PID; th0/th1 within ~1 deg up to 20 s
(float vs double; the held pendulum then dithers chaotically, compare holds by statistics).

### M1.8 Shared Simulink library `Rig/controller/furuta_ctrl_lib.slx` (build_ctrl_lib.m)
"Furuta Controller" (atomic, 5 ms): Sense (MATLAB Function: furuta_sense_step + key edges) -> Stateflow "Supervisor"
IDLE / ACTIVE{SWINGUP, STABILIZE} / ESTOP (MATLAB action language calling the functions above) -> u, 11-column log
(D-line columns + state + mode). ACTIVE outer transitions in main.c order: s/z -> IDLE, E-stop -> ESTOP, |th0| > 85 deg ->
ESTOP; inner: capture (xi = 0) and fallback (35 deg / 50 deg). Inputs runCmd (0->1 = g, 1->0 = s), stabMode 1/2/3 (tunable),
zeroCmd (change = z). "Motor Map": u -> duty/IN1/IN2 exactly as setMotorVolts/setMotorPwm.
Closed loop `Rig/sim/furuta_rig_sim.slx` (build_rig_sim.m): Rig Plant -> ZOH 5 ms -> counts (floor(x+0.5), raw ESP-IDF
direction, as sim_rig.c) -> Furuta Controller -> u. Check vs furuta_loop_sim: identical u for the first ticks after g
(3.64, 6.67, 9.19 V), th0 12.75 vs 12.75 deg at 1.05 s, ~0.2 deg apart at 2 s, then the chaotic swing separates.

### M1.9 Statistics code checked on the rig logs
`Rig/analysis/rig_run_stats.m` (README definitions) on the 16 release logs reproduces the README table
(e.g. s4 catch 5.47 s, held 54.6 s, settle 0.60 s, pend rms 0.65, arm mean -0.01; pp1 2.74 / 57.4 / 0.25 / 0.63 / +4.10).
One difference: l2 pend rms 0.33 here vs "(0.10, stall)" in the README. `export_dlog.m` writes simulated runs in the same
D-line format (first line "# SIMULATION ..."), so the same code and sim_test/push_stats.py read both.

### M1.10 First controller campaign on the Simscape plant — SIMULATION (nominal rig, one run each, 60 s after g)
`sim_campaign([20 0])`, logs in `Rig/results/sim_runs/`, table `Rig/results/sim_runs.csv`.

| run | delay | catch s | held s | pend rms deg | arm mean deg | arm rms deg | falls |
|---|---|---|---|---|---|---|---|
| LQR | 20 ms | 3.53 | 56.5 (to end) | 1.91 | -0.05 | 11.9 | 0 |
| PP  | 20 ms | 3.53 | 56.5 | 1.54 | -0.12 | 13.0 | 0 |
| PID | 20 ms | 3.53 | 56.5 | 1.26 | +0.02 | 13.3 | 0 |
| LQR | 0 ms | 22.0 | 38.0 | 3.56 | +0.02 | 17.8 | 0 |
| PP  | 0 ms | 22.0 | 38.0 | 2.21 | 0.00 | 16.1 | 0 |
| PID | 0 ms | 22.0 | 38.0 | 1.69 | -0.10 | 15.0 | 0 |

Same catch time for the three laws is expected (shared swing-up, deterministic plant). Settle never met (arm oscillates
> 15 deg). Compared with the RIG (pend rms 0.6-0.9 deg in most holds): the simulated holds are rougher; sim_rig.c shows
the same (arm rms 12-13 deg), so this is the fitted model, not the port. 0 ms delay is further from the rig than 20 ms
(pend rms 1.7-3.6 vs 1.3-1.9), a closed-loop point in favour of keeping 20 ms (see M1.6). No E-stop in any run.
Push runs (20 ms pulses of 50/100/150 rad/s^2 at capture + 15/30/45 s): LQR 1 fall, PP 2 falls, PID 1 fall (d20);
push sizes still to be matched to push_stats.py's detector (several pushes were "not found"). One nominal plant only: a
randomised-rig batch is next.

### M1.11 ESP32 model `Rig/hardware/furuta_esp32.slx` (build_hw_model.m) — built and compiled, NOT loaded
Board ESP32-WROOM (Arduino Compatible), DevKitC 38 pin, COM5, external mode XCP on serial 115200 (settings taken from the
old Hardware.slx). Encoder (25/26, 32/33), PWM (5) and Digital Output (19, 21) blocks are copies of the old Hardware.slx
blocks (fresh Encoder blocks added by script reject pins 25/26/32/33: "valid interrupt pin 2-3 or 18-21"). PWM set to
5 kHz. E-stop Digital Input 23 with pull-up. Same "Furuta Controller" library block as the simulation; "Motor Map" ->
PWM/IN1/IN2. Logs hwLog (11 cols) and hwRaw (counts, E-stop pin, duty, IN1, IN2) at 100 Hz in single precision.
hwArmCal / hwPenCal (+/-1) = Arduino block count direction vs main.c's decoder: **unknown until the motor-OFF check**.
`slbuild` with BuildAction "Build": compiled and linked (first try failed only on the overrun-detection option, now off).
Note: the default board pin maps of the unused SPI (19/23), I2C (21) and Serial1 (32/33) peripherals overlap rig pins;
harmless only while no SPI/I2C/Serial1 block is in the model — keep it that way.

## M1.12 Simulink build on the ESP32, live session, motor-off checks (16 Dec, 17:40-18:00) — RIG
- build_hw_model.m: external-mode link 460800 baud (115200 too slow for the 100 Hz logs); hwLog/hwRaw now go
  through 100 Hz Rate Transitions and are streamed to the SDI (hwLogSig, hwRawSig).
- New Rig/hardware/hw_session.m: one long-lived Monitor & Tune session driven by results/hw_session/cmd.txt
  (statements, mark, save NAME, quit), live status in status.txt, saves *.mat.
- Old ESP-IDF serial session (furuta_serial.py, PID 49480) held COM5; stopped on the user's request.
- Flashed furuta_esp32 (17:47, "Deployed code to target successfully"). ESP-IDF binaries kept in
  releases/Final version Hybrid Controllers HW for restoring (esptool command in its README).
- Encoders count on both channels; arm scale OK (-269 cnt = -64.7 deg, 1496 CPR). E-stop pin reads 1 when
  pressed (5.4 s), IDLE stays IDLE. Outputs 0 in IDLE.
- Hand-direction tests were inconclusive (ESP-IDF reference uncertain; Simulink: arm CCW -> negative).
- 'g' sent believing the motor was off: the motor WAS powered. SWINGUP commanded -11.4 V (IN2 high, duty 242)
  and th0 went -0.7 -> -42 deg in 0.1 s, then held near the -45 deg reference at -4.4 V (inside the dead band);
  stopped after 11 s with hwRun = 0. Result: -volts -> -th0, the main.c convention => hwArmCal = +1 CONFIRMED.
- Pendulum: after fast hand spins the hanging pendulum reads th1 = +44.5 deg (903-count offset, not a whole
  turn) -> counts lost (or gained) during fast spins, or the pendulum was not hanging. It did not move when the
  arm was driven 40 deg in 0.1 s (held by hand?). hwPenCal still unconfirmed. Logs: results/hw_session/*.mat.

## M1.13 First closed loop on the Simulink build (sl_pid_r1, 18:04) — RIG — FAILED (pendulum encoder)
- PID, 60 s. SWINGUP only: the pendulum count was frozen (90270 since ~17:57, th1 = -180.00 the whole run),
  so the controller was blind to the pendulum and rocked the arm between -28 and +29 deg at +-12 V without
  pumping energy. No capture. No safety trip (arm stayed inside +-29 deg). Stopped by 's'.
- Cause: the Arduino Encoder block (MW_ArduinoEncoder.cpp) uses pinMode(INPUT) (no pull-ups) and decodes
  each edge from the other pin's level, with no invalid-transition check. main.c enables the internal pull-ups
  and uses the QTAB state table. The 600-PPR pendulum encoder (open collector) floats without pull-ups:
  phantom counts in one direction, non-integer turn offset (903 counts), then a dead line.
- Fix (main.c wins): Rig/hardware/src/furuta_enc.cpp/.h = main.c's decoder (INPUT_PULLUP, interrupts on any
  edge, IRAM ISRs, QTAB, critical section), called from a MATLAB Function block "Encoders (main.c QTAB)"
  (coder.ceval) in place of both Encoder blocks. Same table and bit order as main.c -> hwArmCal = hwPenCal = +1.
  Rebuilt and flashed 18:10 ("Deployed code to target successfully"), live session connected.
- hw_go.py (replaces hw_go.sh, no bc on this PC): watchdogs on top of the controller's limits: arm not moving
  1 deg while |u| >= 6 V after 1.5 s, or th1 unchanged while the arm moved >= 15 deg after 3 s -> s.

## M1.14 sl_pid_r2 (18:17) — RIG, Simulink build with main.c encoder decoder — FIRST CATCH
- PID, 60 s, zero + g by hw_go.py. SWINGUP -> STABILIZE at 10.95 s, held until 's' at 60.65 s (49.7 s), no fall,
  no safety trip. In STABILIZE: pendulum rms 0.95 deg (includes the capture transient, max 10.9 deg),
  arm mean 0.5 deg, arm rms 5.2 deg, u rms 5.5 V. Watchdogs did not trigger. One run only.
  Log: Rig/results/hw_session/sl_pid_r2.mat.

## M1.15 sl_lqr_r1 (18:19) — RIG, Simulink build — LQR caught twice, did not hold
- LQR, 60 s. Catch at 6.43 s, fallback at 7.17 s; catch at 35.82 s, fallback at 37.46 s. Both fallbacks by the
  50 deg arm limit (stabArmFallback): the arm swung -44 -> +50 deg (and +45 -> -50) in ~0.3 s at 7-9 V while the
  pendulum stayed within 15 deg. 2.4 s in STABILIZE in total. No safety trip.
  (ESP-IDF LQR l1/l2 held both catches, arm mean +8..+12 deg.) One run only. The operator then tightened the
  rig bolts before the repeat. hw_stats.py added (summary of the last run in a hw_session .mat).

## M1.16 sl_lqr_r2 (after tightening the rig bolts) — RIG, Simulink build
- LQR, 60 s. First catch 35.83 s (slow swing-up), held to the end (24.3 s), no fallback. After the first 1 s of
  the hold: pendulum rms 1.40 deg, arm mean +6.3 deg, arm rms 8.5 deg, u rms 5.5 V.

## M1.17 sl_pp_r1 — RIG, Simulink build
- PP, 60 s. First catch 18.06 s, held to the end (42.5 s), no fallback. After the first 1 s of the hold:
  pendulum rms 0.66 deg, arm mean +1.0 deg, arm rms 5.7 deg, u rms 5.6 V.

## M1.18 PID package review, dashboard + digital twin, rubric check (16 Dec, evening)
- PID zip (FURUTA_FINAL_CLEAN_with_PID.zip) checked in a scratch copy in R2026a: design_pid_controller,
  build_pid_model, validate_pid_comparison all pass (SIMULATION; PID settle 0.226 s, PP 0.605 s, LQR 0.225 s from
  170 deg), same numbers as the zip's note. Issues listed in README_PID_AND_RUBRIC_CHECK.md part 1 (R2026b .slx,
  nested duplicate project copy -> shadowing, GM is -11.5 dB downward, arm poles at -1 rad/s, torque-model gains
  are not the rig's volt gains). The zip was NOT merged into this project.
- New Rig/dashboard/furuta_dashboard.m (programmatic uifigure): live theta1/theta0/u charts, hybrid-state banner,
  controller, 3-D twin driven by the ESP32's measured angles, buttons Connect/Zero/Go/Stop/mode (only hwZero/hwRun/
  hwMode). REPLAY mode checked on sl_pid_r2.mat (screenshot Rig/results/dashboard_replay_sl_pid_r2.png).
  LIVE mode not yet run on the board. rig_startup adds Rig/dashboard.
- README_PID_AND_RUBRIC_CHECK.md: rubric item by item, with evidence and what is still missing.

## M1.19 End of 16 Dec
- Live dashboard opened at 18:38 (hw_session closed first) and closed at 18:40:56; no error logged, no run saved,
  outcome not confirmed. Board left with the Simulink build (furuta_esp32) flashed, idle.
  ESP-IDF can be restored with the esptool command in releases/Final version Hybrid Controllers HW/README.md.
- Next: live dashboard check, repeat runs + pushes per controller, sim push metrics, sim-vs-rig overlays
  (README_PID_AND_RUBRIC_CHECK.md part 4).

## M1.20 Dashboard live use (17 Dec) and E-stop restart fix — RIG
- User ran the rig live from furuta_dashboard: it worked; the hardware E-stop stopped the motor (-> ESTOP).
  After releasing the button the state stayed ESTOP and Go did nothing.
- ESTOP latching is intended (main.c too: release alone does not restart). But main.c's 'g' restarts from ESTOP
  once the button is released; the dashboard's Go only set hwRun = 1, which was already 1 -> no 0->1 edge.
- Fix (dashboard only, no reflash): Go sends hwRun = 0, waits 0.15 s, then hwRun = 1 (stop edge leaves ESTOP,
  go edge starts as 'g'); Go is refused while the E-stop pin is still high (main.c "E-STOP held, cannot start").
  Banner shows "E-STOP (pressed)" or "E-STOP: press Go" from the pin (hwRawSig column 3). Console logging added
  (connect, every tune, errors, close). Not yet tested live.

## M1.21 Second live dashboard session (17 Dec 21:24-21:34) — RIG, no run saved
- Console log: 1st Connect failed (Simulink licence check, error 5006, transient); 2nd Connect OK 21:26:17.
  Go 21:26:38 and 21:27:24 (PID), Stop 21:28:08. At 21:30:10-12 Go was pressed several times in 2 s:
  "Model is in the compile process" -> link dropped 21:30:13. Reconnected 21:30:40, Go 21:31:42 (PID).
  Stop at 21:33:09 failed: "XCP timeout ... SYNCH" -> link lost; later Connect clicks failed with
  "Invalid or deleted object"; window closed 21:34:31. Board reset to IDLE afterwards by opening COM5.
  Whether Go restarted after an E-stop release is not shown by the log (no data saved).
- Cause of the dropped Stop at 21:33:09 is not known (XCP timeout); motor power / E-stop stayed the cut-off.
- Dashboard fixes (not yet tested live): one command at a time (buttons greyed while a command runs, no
  double Go); Go sends mode + hwRun=0 in one update, then hwRun=1; on an XCP/link error the dashboard marks
  itself disconnected and tells the user to use the E-stop/motor power; Connect clears a half-dead link and
  retries once; plots skip malformed data instead of erroring.

## M1.22 Dashboard colours + LQR -> LQI (17 Dec) — SIMULATION, not yet on the rig
- Dashboard: Go solid green / Stop solid red, bold white 16 pt text (user: old pastel buttons hard to read).
- LQR analysis (design_lqr.m, linear rig model): main.c K = [-1.5 -1.2 22 2.2] gives poles -15.8+/-15.4i,
  -13.5, -2.05 (zeta 0.72) -> the rig's 1.2-1.6 Hz wobble is not a linear-design problem; it fits the dead band
  (5.2 V compensation, bang-bang u) + gearbox backlash. The rig LQR arm offset (+6..+30 deg) fits K3/|K1| = 15 deg
  of arm per 1 deg pendulum zero error, which LQR (no integral) cannot remove.
- main.c gains = discrete LQR with Q ~ diag(2.9, 0.2, 0, 0), R = 1 (fit, K within 8%).
- New key 1 = LQI: Q = diag(2.887, 0.8, 0, 0, 0.5) (arm angle, arm speed, -, -, arm integral), R = 1 ->
  K = [-1.823 -1.396 33.038 3.154], Ki = -0.586 (PID's rig KI_ARM is -0.6). Integral uses the PID's limit and
  conditional integration (furuta_stabilize_volts). Backups: *.bak_lqi of stabilize/params/params_host.
- SIMULATION (furuta_rig_sim, 61 s, 1 rad/s kicks at 30/45 s; imbalance 1.88 rad/s^2 = 1 deg zero error):
  | controller | imbalance | held | pend rms | arm mean | arm rms | falls |
  | LQR main.c | 0    | 56.5 | 1.98 | -0.05  | 12.23 | 0 |
  | LQR main.c | 1 deg| 55.0 | 2.22 | -17.58 | 21.39 | 0 |
  | LQI qi0.5 (K3 24.3) | 0 / 1 deg | 56.5 / 55.0 | 2.40 / 2.63 | -0.18 / -0.56 | 16.71 / 17.07 | 0 |
  | LQI damped (chosen) | 0 / 1 deg | 56.5 / 55.0 | 1.52 / 1.81 | -0.26 / -4.45 | 12.78 / 13.49 | 0 |
  With 3 rad/s kicks all three fell twice (kick too large to compare). Needs a reflash + rig runs.

## M1.23 First rig run of the LQI build (17 Dec 21:53) — RIG
- Flashed 21:51 (K = [-1.823 -1.396 33.038 3.154], Ki = -0.586), connected 21:52.
- sl_lqi_r1 (key 1, 60 s): catch at 30.62 s lost after 0.4 s at the 50 deg arm fallback (u -12 V);
  re-caught at 34.96 s and held 25.4 s to the stop. After its first 1 s: pend rms 0.62 deg, arm mean +0.7 deg,
  arm rms 5.1 deg, u rms 5.52 V. Old-gain LQR on this build: sl_lqr_r2 pend rms 1.40, arm mean +6.3, arm rms 8.5.
  One run only; the rig varies run to run.
- User asked why "LQI": they want it called / kept as LQR. LQI = LQR (dlqr) with the arm-angle integral as a
  5th state; plain-LQR option = same K with KI_LQR = 0 (needs a reflash).
- sl_lqi_r2 (key 1, 60 s): caught at 1.84 s on the first arrival, held 57.9 s to the stop (no loss).
  After its first 1 s: pend rms 0.89 deg, arm mean +0.6 deg, arm rms 4.4 deg, u rms 5.51 V.

## M1.24 LQR v2 saved and named LQR (17 Dec)
- User: sl_lqi_r2 is "perfect", save it and use it as the LQR in the GUI. Key 1 is called "LQR" (v2, LQR with an
  arm-integral state) everywhere; "LQI" wording removed from code comments.
- Saved Rig/releases/LQR_v2_20261217/: build/ (flashed binaries, furuta_esp32.bin sha256 6218dd17d5bb40c2...),
  source/ (params, stabilize, design_lqr, sim study, furuta_esp32.slx), runs/ (r1, best r2, sim csv, dashboard
  replay screenshot), README.md. design_lqr() default weights = LQR v2.
- Dashboard: controller list opens on "1 LQR"; choosing a controller shows its gains from furuta_rig_params.
  Replay of the best run checked (STABILIZE, controller LQR, twin + strips OK). Live use of the new dashboard
  (colours, one-command-at-a-time) not yet tested on the rig.

## M1.25 PP v2 = pole placement with arm integral (17 Dec) — SIMULATION, flashed 22:12
- design_pp.m: main.c PP K = [-1.414 -1.201 26.334 2.408] -> poles -25.2+/-12.21i, -7.99, -2.10 (zeta 0.9).
- Key 2 now has an arm integral (C.KI_PP, same limit/conditional integration as PID/LQR). Backups *.bak_pp2.
- SIMULATION (same study as M1.22, 1 rad/s kicks, 1 deg imbalance):
  | PP main.c | 0 / 1 deg | held 56.5 / 24.1 | pend rms 1.56 / 1.81 | arm mean -0.20 / -22.42 | arm rms 13.12 / 25.94 | falls 0 / 1 |
  | PP int (poles .. -7.99 -2.10 -0.5; K [-1.887 -1.278 27.524 2.527] Ki -0.706) | 56.5 / 55.0 | 1.84 / 2.12 | -0.10 / -0.52 | 13.11 / 13.38 | 0 / 0 |
  | PP v2 chosen (poles -25.2+/-12.21i -12 -2.102 -0.5; K [-2.761 -1.666 32.284 3.144] Ki -1.050) | 56.5 / 55.0 | 1.82 / 2.06 | -0.06 / -0.43 | 9.59 / 9.78 | 0 / 0 |
- Flashed 22:12 (key 1 = LQR v2 unchanged, key 2 = PP v2), connected 22:13. Rig runs next.
- 22:14:19 the external-mode link stopped by itself 33 s after start (board idle, no run; like the dashboard XCP timeout at 21:33). Reconnected without reflash 22:15:36 (board clock 147 s: the board kept running, no reset). Cause unknown.
- sl_pp2_r1 (key 2 PP v2, 60 s) — RIG: catches at 3.49 s and 16.69 s, both lost within 0.4-0.5 s at the 50 deg
  arm fallback; 0.8 s in STABILIZE, no hold. Detail: right after each catch u flips -12/+12 V every 10 ms
  sample (saturated chatter) and the arm runs to +50 deg. Same pattern as the lost first catch of LQR v2 r1
  (30.62 s). Good catches (LQR v2 r2, PP v1 r1) stay at about +/-5..8 V after the catch.
  Likely cause: the larger pendulum gains (PP v2 K3 32.3 / K4 3.14, LQR v2 33.0 / 3.15 vs PP v1 26.3 / 2.41) amplify
  the noisy dth1 at the catch into saturated bang-bang. The simulation did not show this.
  Candidate: the milder PP with integral (poles .. -7.99 -2.10 -0.5; K [-1.887 -1.278 27.524 2.527], Ki -0.706),
  whose K3/K4 are near PP v1. One run only so far.
- Switched key 2 to the milder PP with integral (K [-1.887 -1.278 27.524 2.527], Ki -0.706; user choice). Flashed 22:21, connected 22:22:39.
- sl_pp2b_r1 (milder PP v2, key 2) — RIG: caught at 17.71 s on the first try and was still holding when the
  logged data ends (32.8 s; held >= 15.1 s). After its first 1 s: pend rms 0.87 deg, arm mean +1.5 deg,
  arm rms 3.8 deg, u rms 5.40 V. At 22:27:02 (43 s into the run, state STABILIZE) the external-mode link
  stopped by itself; the board kept balancing with no host link until I reset it by opening COM5 at 22:27:32.
  hw_go saved nothing; data from the session's auto-save last.mat (copied to sl_pp2b_r1.mat).
- Link drops today: 21:33 (dashboard, during a run), 22:14 (idle), 22:27 (during a run). Cause unknown.
  Risk: with the link gone the host cannot stop the board; only the E-stop / motor power / a COM5 reset can.

## M1.26 PP v2 saved, dashboard label, rubric re-check (17 Dec)
- User: sl_pp2b_r1 is the best PP; save it and use it in the GUI. Saved Rig/releases/PP_v2_20261217 (build
  sha256 9e5224cac003cca5..., contains LQR v2 + PP v2; sources; runs incl. the failed damped run; README).
- Dashboard: the PP line shows "Pole placement (v2, with arm integral)" with K, Ki and poles from the params.
- README_PID_AND_RUBRIC_CHECK.md re-checked (backup .bak_20261217): dashboard and twin sync now done (live use),
  HIL with v2 gains, releases as version backups, estimated score ~11.5-12.5 / 20 (report and video = 7 marks).

## M1.27 Manual-use guide and run_all (17 Dec)
- HOW_TO_RUN_MANUALLY.md (project root): set-up, models, simulation, designs, flashing (slbuild / Monitor & Tune),
  dashboard live + replay, running from the model with hwRun/hwMode/hwZero, safety.
- run_all.m (project root): paths + hw_params + R = furuta_rig_params, prints the gains, menu 1-7
  (sim one + dashboard, sim all, designs, live dashboard, flash, replay best runs, open models). run_all(3) tested.
- furuta_dashboard(S) now accepts the run_rig_sim struct directly (tested). design_lqr compares with the fixed
  main.c K (it had compared C.K_LQR with itself after v2).

## M1.28 GitHub submission (17 Dec)
- The original team run_all.m had been overwritten by the new menu run_all.m (M1.27). Restored from
  "FURUTA_FINAL_CLEAN (2).zip" (14 Dec) as run_all_torque_models.m; run_all option 8 runs it;
  README_START_HERE.md updated.
- Repository github.com/Khalidekbal/Hybrid-Control (main): root README.md, whitelist .gitignore
  (final MATLAB project + ESP-IDF firmware; no lectures/course PDFs, old copies, zips, build outputs,
  raw serial logs). First commit cf70b26.
