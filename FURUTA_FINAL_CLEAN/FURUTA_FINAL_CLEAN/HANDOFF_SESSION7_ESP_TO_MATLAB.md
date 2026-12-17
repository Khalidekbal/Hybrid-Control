# Furuta pendulum: handoff after session 7 (16 Dec 2026). Next phase: MATLAB / Simscape / Arduino support package

Project (ESP-IDF): `C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid`.
MATLAB project to revise: `C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN`
(an earlier, never-run balance-only redesign "Hardware_v2" is in
`C:\Senior 2\Hybrid-Control\Hybrid matlab\Hybrid matlab\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN`).
Reference firmware: `releases/Final version Hybrid Controllers HW/main.c` (change 32, sha256 B396017D...8A87, on the board).

---

## 1. Prompt to start the next chat (copy everything in the box)

```
Continue my Furuta pendulum project. NEW PHASE: MATLAB / Simulink / Simscape, and running the
controller on the real rig from Simulink with the "Simulink Support Package for Arduino Hardware"
(ESP32 target, the same board, COM5). MATLAB R2026a.

Read first, fully:
1. C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid\HANDOFF_SESSION7.md
   (sections 2-6: what the ESP-IDF work produced, the exact controller to reproduce, the rig model,
   the review of my MATLAB files, and the plan).
2. C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid\releases\Final version Hybrid Controllers HW\README.md
   and main.c in the same folder (the reference implementation; every number below comes from it).
3. Sections 2-5 of HANDOFF_SESSION2.md (hardware, rig model fitted from logs).
4. My MATLAB project: C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN
   (README_START_HERE.md, VALIDATION_SUMMARY.md, setup_project.m, run_all.m, Base_Model,
   Linearization_Stability, Torque_Input_Controllers, Energy_Swing_Up, Hybrid_Stateflow,
   Parameter-Estimation/Model/Hardware.slx). Also look at the never-run Hardware_v2 files in
   C:\Senior 2\Hybrid-Control\Hybrid matlab\Hybrid matlab\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN
   (Docs/HARDWARE_FIX_NOTES.md, Parameter-Estimation/scripts/*.m): reuse what is correct, but where they
   disagree with main.c, main.c wins (it is the version proven on the rig).

GOAL: reproduce in MATLAB what works on the rig with ESP-IDF, with the SAME parameters:
A. Simulation: a Simscape Multibody plant (keep my CAD STEP files) + a motor/drive model that matches
   the rig (voltage input, 5.4-5.7 V dead band, Bu 78.3 rad/s^2/V, arm damping 19.9 1/s, 20 ms
   arm->pendulum coupling delay, w0^2 107.6), validated against the rig logs in
   releases/Final version Hybrid Controllers HW/run_logs (100 Hz D-lines) before any controller work.
B. Controllers exactly as in main.c, in VOLTS, at 200 Hz (Ts = 5 ms), same state convention
   (th1 = 0 upright, +/-pi hanging; th0 = 0 arm center): LQR K=[-1.5 -1.2 22 2.2],
   PP K=[-1.414 -1.201 26.334 2.408], PID (KP_ARM -1.2, KD_ARM -1.2, KI_ARM -0.6, KP_PEN 28,
   KD_PEN 2.2, integral clamp 1 rad*s with conditional integration), all with the 20 ms pendulum
   predictor, velocity LPF alpha 0.18, 5.2 V dead-band compensation, the turning-point energy
   swing-up (changes 27-32), capture/fallback logic and all safety limits, as a Stateflow chart with
   IDLE / SWINGUP / STABILIZE / ESTOP. Keys/selection 1 LQR, 2 PP, 3 PID as a tunable parameter.
C. Hardware: a Simulink model for the ESP32 (Arduino package, external mode / Monitor & Tune) with the
   same pins (ENA 5 PWM 5 kHz 8 bit, IN1 19, IN2 21, +volts = IN1 high; arm encoder 25/26 1496 CPR;
   pendulum encoder 32/33 2400 CPR, sign -1; E-stop 23, active, debounced 20 ms), the same controller
   blocks as the simulation (one shared library / MATLAB Function, no copy), and the same 100 Hz log
   (th0, dth0, th1, dth1, ref, u, E) so sim_test/push_stats.py-style analysis works on both.
D. Fix the problems listed in section 5 of HANDOFF_SESSION7.md (MATLAB review) in my project.
E. For the report: simulation vs rig comparison of the three controllers (time to catch, hold, pendulum
   rms, arm mean, push recovery), clearly labelled SIMULATION or RIG.

Rules:
- Work in order: model -> validate against rig logs -> controllers in sim -> hardware model checked with
  the motor OFF (signs, encoders, E-stop) -> closed loop on the rig.
- I am at the rig with my hand on the motor power switch. Before any closed-loop hardware run I say
  "ready" (arm centered BY HAND on its mark, pendulum hanging DOWN and still, motor on). Ask before the
  first hardware run of each new model; after that, start runs directly on "ready".
  End every turn that waits for a run with a "Ready" button.
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake, the 50 deg stabilize fallback or the E-stop,
  in simulation or hardware.
- Flashing a Simulink build replaces the ESP-IDF firmware. Keep the ESP-IDF binaries
  (releases/Final version Hybrid Controllers HW) so the board can always be restored with the esptool
  command in that README.
- Do not change the ESP-IDF project. Keep a MATLAB_LOG.md (like TUNING_LOG.md) of every change and run.
- Report only what the runs show. Never call simulation results hardware results.
  The rig varies a lot from run to run: judge on several runs, not one.
- I can't run MATLAB from here unless you check: if there is no MATLAB on this PC, write the scripts and
  tell me exactly what to run and what to send back.
```

---

## 2. Summary of all ESP-IDF work (sessions 1-7)

Rig: ESP32 + L298N, JGA25-370 12 V gear motor (34:1, 11 PPR), arm encoder on the motor shaft (1496 CPR),
pendulum encoder 2400 CPR, 12 V supply. Firmware: ESP-IDF v5.3.2, 200 Hz loop, 115200 serial, keys z/h/g/s/w/b/1/2/3/e.

- **Session 1-2:** encoder signs (PEN_ENC_SIGN -1 made swing-up work), energy swing-up (arm-angle target + PD),
  rig model fitted from logs (dead band 5.7 V, Bu 78.3, arm damping 19.9, w0^2 107.6, coupling 0.70,
  **20 ms arm->pendulum delay from gearbox backlash**). Balancing only became possible with the
  **20 ms pendulum predictor**. LQR K1 -0.8 -> -1.2 (hybrid_v2). Fitted dlqr gains failed on the rig (20 Hz chatter).
- **Session 3:** hybrid_v3/v4 (capture window, dead-band comp 5.2 V, stroke minimum 0.35, capture arm limit 25 deg).
  g43: caught 7.6 s, held 52.6 s.
- **Session 4:** pole placement K = [-1.414 -1.201 26.334 2.408] (hybrid_pp_v1). p3: held 57 s, arm +8 deg.
- **Session 5:** PID stabilizer (sign bug fixed: the old law was the LQR law with signs reversed). Arm-angle
  integral fixes the arm offset; the pendulum-angle integral is uncontrollable on a Furuta pendulum
  (rank 4, report finding). KP_PEN 22 -> 28 removed the 1.2-1.5 Hz wobble. hybrid_pid_v4 3/3 held.
- **Session 6:** swing-up law changes 27-32: energy from turning points (cos(th1)-1 held per half swing, exact,
  no velocity), pumping stroke = 0.35 + pumpScale*K_TP*E_err (K_TP 1.0), removal stroke max 0.30 / min 0.10,
  capture E cap 0.045. 15/15 first catches held 37-58 s (s2-s12 PID, l1/l2 LQR, pp1/pp2 PP; s1 with K_TP 2.0 had no catch). Saved as
  **releases/Final version Hybrid Controllers HW** (one binary, keys 1/2/3). Not faster than the old law
  (median first catch ~11.5 s vs 8.2 s) but no long stalls.
- **Session 7 (this chat): push tests, measurement only, firmware unchanged.**
  - New tools: `tools/push_run.py` (beep cues, push at +15/+30/+45 s after the capture, do-not-push beeps,
    arm-encoder guard, cue file) and `sim_test/push_stats.py` (push detection and recovery metrics).
    Both checked dry and on old logs.
  - 5 runs (P1, P1b PID; L1 LQR; PP1, PP1b PP), 15:23-16:03. **Only 1 push was found in the data** (P1b push 1:
    kick 5.4 deg, fell 3.3 s later). The 9-run comparison was not completed.
  - The rig behaved worse than in session 6: PID had unprovoked falls and in P1 a 20.5 Hz +/-12 V chatter for 45 s;
    LQR/PP sat **+22..+30 deg off the arm zero** (pendulum mean +0.7..+1.25 deg after `z`) and fell at the
    50 deg arm fallback without any push (5 of 7 holds).
  - Finding for the report: without an arm integral, LQR/PP turn a pendulum zero error b into an arm offset
    K_th1*b/|K_th0| (LQR 14.7, PP 18.6 deg per deg); the hanging rest position has bearing friction, so `z` can be
    ~1 deg off. PID (arm integral) is immune to this.
  - The arm was not always back at its mechanical center before `z` (readings -5.1, +4.6, +9.4, +22.9 deg).
    The encoder was checked and works.
  - Everything: `TUNING_LOG.md` section "Session 7", `releases/Final version Hybrid Controllers HW/push_tests/`
    (README with the run table, logs, both tools).

## 3. The controller to reproduce in MATLAB (all from main.c)

**Conventions:** th0 arm angle (rad, 0 = center at `z`), th1 pendulum (rad, 0 = upright, +/-pi = hanging,
wrapped), u in volts (+u: IN1 = GPIO19 high, IN2 = GPIO21 low, PWM on ENA GPIO5, 5 kHz, 8 bit,
PWM = round(255*u/12), |u| < 0.25 V -> 0). Encoders: arm A25/B26 1496 CPR sign +1, pendulum A32/B33 2400 CPR sign -1,
x4 quadrature by interrupts. Loop 200 Hz. Velocities: backward difference then LPF
d = 0.18*raw + 0.82*d (~8 Hz). E-stop pin GPIO23 (pull-up), debounced 4 ticks (20 ms) -> motor off, ESTOP.

**States:** IDLE -> (g) SWINGUP -> CAPTURE -> STABILIZE; STABILIZE -> SWINGUP on |th1| > 35 deg or |th0| > 50 deg;
any state -> ESTOP on |th0| > 85 deg (motor cutoff) or E-stop pin. Swing-up: |th0| > 75 deg -> full reverse 12 V brake.

**Capture (SWINGUP -> STABILIZE)**, all of: |th1| < 12 deg; |th1 + dth1/w0| < 0.25 (w0 = sqrt(107.6));
|th0| < 25 deg; |dth0| < 8 rad/s; 0.01 < E < 0.045 with E = 0.5*dth1^2/w0^2 + cos(th1) - 1 (0 = upright at rest).
At capture: PID integral reset.

**Stabilizers** (x = [th0 dth0 th1 dth1], u = -K*x, volts):
| Key | Law | Gains |
|---|---|---|
| 1 LQR | u = -K x | K = [-1.5, -1.2, 22, 2.2] |
| 2 PP | u = -K x | K = [-1.414, -1.201, 26.334, 2.408] |
| 3 PID | u = -(KP_ARM th0 + KD_ARM dth0 + KP_PEN th1 + KD_PEN dth1 + KI_ARM xi), xi = clamp(xi + th0*dt, +/-1.0); xi kept only if |u|+5.2 < 12 and |th0| < 70 deg | KP_ARM -1.2, KD_ARM -1.2, KI_ARM -0.6, KP_PEN 28, KD_PEN 2.2 |

Applied in this order every 5 ms in STABILIZE:
1. **20 ms predictor** (4 steps, T = 0.02 s): from the arm history 4 ticks ago (j): dv = dth0 - w0Hist[j];
   dx = th0 - th0Hist[j] - w0Hist[j]*T; g = 107.6*sin(th1); c = cos(th1);
   th1 <- th1 + dth1*T + 0.5*g*T^2 + 0.70*c*dx;  dth1 <- dth1 + g*T + 0.70*c*dv.
2. Control law above.
3. Dead-band compensation: if |u| > 0.05 V, u += 5.2*sign(u).
4. Soft boundary: th0 >= 70 deg and u > 0 -> u = -4.5 V (mirror for negative).
5. Clamp +/-12 V.

**Swing-up** (compute_swingup_volts): energy held from the last turning point (dth1 sign change: E = cos(th1)-1;
pass over the top with |th1| < 90 deg: E = 0.5*dth1^2/107.6). Hanging still (within 10 deg of pi, |dth1| < 1):
arm kick to +/-25 deg, flip when within 8 deg. Else: pump_amp = sqrt(2*107.6*max(E+2,0)); pendulum predicted
45 ms ahead (th1_p, dth1_p); pump = clamp(0.8*dth1_p*cos(th1_p)/max(pump_amp,0.8), +/-1); E_err = 0.015 - E;
pumpScale self-adjusts (x0.85 down to 0.4 after an over-the-top pass at E > 0.25; x1.2 up to 2.5 after 350 ticks
without one); stroke = E_err > 0 ? clamp(0.35 + pumpScale*1.0*E_err, 0.35, 1) : max(1.0*E_err, -0.30);
if E_err < -0.03: stroke = min(stroke, -0.10); ref = -stroke*pump*45 deg; ref low-pass tau 25 ms;
u = 50*(ref - th0) - 0.95*dth0; |th0| > 75 deg -> u = -12*sign(th0); clamp +/-12 V.
No dead-band compensation in swing-up.

## 4. Rig model for Simscape (fitted from logs, sim_test/)
Voltage in; arm: ddth0 = Bu*(u - 5.7*sign(u))_(|u|>5.7, else 0) - 19.9*dth0, Bu = 78.3 rad/s^2/V
(break-away measured later 5.43 V; firmware compensation 5.2 V). Pendulum: ddth1 = 107.6*sin(th1)
+ 0.70*cos(th1)*ddth0(t - 20 ms) - ~1.5 rad/s^2 * sign(dth1) dry friction (coupling sign as used by the firmware
predictor, th1 += 0.70*cos(th1)*dx; confirm with sim_test/sim_rig.c and the logs).
Gearbox backlash 2-3 deg. Pendulum can rest upright within ~0.8 deg on bearing friction.
C simulator that runs the real main.c on this model: `sim_test/sim_rig.c` (env CPLD=20 reproduces the rig).
Use it as the reference for the Simscape model: same inputs -> same outputs.
Geometry in main.c (approximate): pendulum 40 g, rod 135 mm, COM 67.5 mm; arm 57.3 mm.

## 5. Review of the MATLAB project FURUTA_FINAL_CLEAN (16 Dec, read-only, nothing changed)
Folder reviewed: `C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN` (latest: Hardware.slx 14 Dec 20:40,
built 21:37). MATLAB was not run; findings come from the scripts, CSV/MAT results and the .slx XML.

**A. Plant model does not match the rig**
1. Pendulum: `energy_swingup_parameters.m` m = 0.0484 kg, COM 0.017 m, J_pivot 4.57e-5 -> w0^2 = mgl/J ~ 177
   (w0 13.3 rad/s); upright linearization pole +13.55. Rig: w0^2 = 107.6 (10.4 rad/s); main.c geometry 40 g, COM 67.5 mm.
   The COM of 17 mm looks wrong (rod is 135 mm). Re-take mass/COM/inertia from the CAD or a swing test (period).
2. Motor: `plant_parameters.m` derives Ke = Kt = 12/(250 rpm) = 0.458, R = 10 ohm (from a 1.2 A stall), J 0.0024,
   no friction, **no dead band**. The rig needs >= 5.4 V before the arm moves (45 % of the supply) and has
   Bu 78.3 / damping 19.9; Parameter-Estimation found R 4.2, Kt 0.167, b 0.0082. These do not agree with
   plant_parameters.m; one parameter source is needed.
3. Locked-rotor wiring (already found in Hardware_v2 notes, finding 6): the motor shaft drives an Ideal Torque Sensor
   to ground and only the sensed torque reaches the arm joint, so motor inertia, friction and back-EMF never act
   on the arm. Visible in upright_A_full.csv (no damping term in the arm row).
4. No 20 ms backlash/coupling delay, no encoder quantization, no 200 Hz sampling of the controller in the
   validated models. The ESP-IDF work showed that the delay is THE key rig fact (no balance without the predictor).
5. Convention differs from main.c: MATLAB theta1 = 0 downward / pi upright and "alpha" from upright; main.c th1 = 0
   upright. Pick main.c's convention for everything that touches hardware.

**B. Controllers are not the rig controllers**
6. Gains are torque-domain (N*m/rad) designed on the wrong plant: K_PP = [-0.0507 -0.0357 0.332 0.0212],
   K_LQR = [-0.890 -0.292 5.82 0.282]. The rig gains are volts per rad: LQR [-1.5 -1.2 22 2.2],
   PP [-1.414 -1.201 26.334 2.408], PID (section 3). Hardware_v2 notes: the saved K_PP falls in every test and
   K_LQR chatters at the PWM limit on the identified motor.
7. Torque->PWM: V = R*tau/Kt + Ke*(-theta0dot) adds drag instead of cancelling back-EMF (sign only "works" because
   of the locked rotor). PWM capped at 180/255 = 8.47 V; the rig uses the full 12 V and needs > 5.4 V just to move.
8. No dead-band compensation, no predictor, no PID at all ("PID intentionally excluded"); the rig's best
   controller is the PID (arm integral).
9. Swing-up: torque energy law (kEnergy 50, 0.01 N*m start pulse), capture 15 deg / 7 rad/s, loss 25 deg,
   timeout 10 s. Rig: arm-angle-target turning-point law and the capture/fallback rules in section 3.
   Catch at 0.47 s in simulation vs 2-23 s on the rig shows how far the sim plant is from the rig.

**C. Results and documentation inconsistencies**
10. `Hybrid_Stateflow/results/hybrid_lqr_pp_metrics.csv`: the LQR and PP rows are **bit-identical** (catch 0.5 s,
    tail rms 1.161e-5, peak torque 0.388, PWM 180), so the selector (`HybridStabilizerSelect` -> "Stabilizer Selector"
    switch) most likely did not change the active controller between the two sims (check: parameter inlining /
    the selector wiring in configure_hybrid_model.m line ~84). The CSV also marks LQR "Selected = 1".
11. `VALIDATION_SUMMARY.md` / `README_START_HERE.md` say capture at 0.474 s, PP selected, LQR tail rms 0.10 deg:
    they do not match the CSV above (stale). README path `C:\Users\lenovo\Desktop\...` is from another PC.
12. `Parameter-Estimation/Model/Hardware.slx` (the model built for the ESP32, 14 Dec): pins match the rig
    (PWM 5, dir 19/21, encoders 25/26 and 32/33, Ts 5 ms), but
    - the "pendulum velocity" is a 2nd-order low-pass of the pendulum ANGLE (Discrete Transfer Fcn2), not a velocity;
    - the arm velocity is derivative -> 2nd-order low-pass -> 20-sample moving average (~50+ ms lag);
    - hand-typed gain row [0.0155 -1.4191 0.0875 -0.1404] (volts) unrelated to any design;
    - engage below 0.45 rad with no hysteresis or ramp; PWM saturation 0..255 with no gating when off;
    - no dead-band compensation, no predictor, no swing-up, no arm limits, no E-stop.
    The ESP-IDF firmware replaces all of this (section 3).
13. Loose files: `untitled2.m` (CK = 0.01), `scriptfortransfertimeseries.m` at the root, build outputs
    (Hardware*.bin/.elf/.map, *_ert_rtw, slprj, .slxc) mixed with sources; four copies of the project
    (FURUTA_FINAL_CLEAN, ...555, ...ee, Hybrid matlab/...) - keep one.
14. Hardware_v2 (other folder, never run in MATLAB): good ideas (dirty derivative 6 ms, engage hysteresis + ramp,
    shared MATLAB Function for sim and HW, bench pulse model, E-stop hook) but: +PWM = pin 21 high (main.c: pin 19 high
    for +volts), dead zone assumed 50 PWM (~2.4 V; rig 5.4-5.7 V), torque gains, balance only, no delay model.

**What is usable as is:** CAD STEP files, Simscape Multibody structure (after fixing the motor wiring), the
Stateflow skeleton, the Arduino encoder/PWM/digital-output block setup in Hardware.slx, the parameter-estimation data.

## 6. Plan for the MATLAB phase (suggested order)
1. One parameter file `furuta_rig_params.m` with every number of section 3-4 (and main.c line references).
2. Plant: Simscape Multibody (CAD) + rig motor model (voltage, dead band, Bu, damping) + 20 ms coupling delay;
   validate open-loop against D-line logs (replay the logged u, compare th0/th1) and against sim_rig.c.
3. Controller library: one MATLAB Function per law (swing-up, predictor+stabilizers, dead band, safety),
   Stateflow supervisor with IDLE/SWINGUP/STABILIZE/ESTOP, fixed-step 5 ms discrete.
4. Simulation results: 3 controllers x catch/hold/rms/arm mean/push (labelled SIMULATION).
5. Hardware model (Arduino ESP32): same library, encoders/PWM/pins/E-stop, external mode, 100 Hz logging;
   motor-off checks (counts per turn, signs, E-stop), then closed loop on "ready".
6. Report table: rig ESP-IDF vs rig Simulink vs simulation, per controller.
