# PID package review + grading-rubric checklist

Date: 16 Dec 2026. Checked in MATLAB **R2026a**. Sources: `Grading Rubrick.pdf`, `Project Description F26.pdf`,
`FURUTA_FINAL_CLEAN_with_PID.zip`, this project (including the new `Rig/` folder) and today's rig runs.
**SIMULATION** and **RIG** results are kept apart everywhere below.

---

## Part 1 — The PID package (`FURUTA_FINAL_CLEAN_with_PID.zip`)

### What I ran (R2026a, a clean copy of the zip)

```matlab
setup_project
design_pid_controller      % systune
build_pid_model            % rebuilds the PID .slx from the base model
validate_pid_comparison    % PID, PP and LQR from 170 deg and 190 deg
```

All four ran. Results (SIMULATION, torque-input Simscape model, start 10° from upright):

| Start θ1 = 170° | Parallel PID | Pole placement | LQR |
|---|---|---|---|
| Settling time θ1 (±0.5°) | 0.226 s | 0.605 s | 0.225 s |
| Overshoot | 24.0 % | 29.5 % | 26.3 % |
| Largest arm swing | 12.0° | 13.9° | 11.8° |
| IAE | 0.0097 | 0.0155 | 0.0102 |
| Peak torque / PWM | 0.229 N·m / 106 | 0.104 N·m / 27 | 0.388 N·m / 180 (saturates) |
| End θ1 / θ0 | 180.000° / −0.007° | 180.000° / 0.000° | 180.000° / 0.000° |

The output ends with `PID_PP_LQR_10DEG_VALIDATION_PASS`, and the numbers match the zip's own note to 3 digits.
Tuned gains: pendulum Kp 1.3102, Ki 0, Kd 0.07388; arm Kp −0.1176, Ki −0.0554, Kd −0.0906 (N = 100).
Closed-loop poles: −119.8 ± 0.1i, −100, −80.1, −9.3, −1.0, −1.0. All are stable.
Plot: `Rig/results/pid_zip_check_pid_pp_lqr_170start.png`.

**Verdict: the PID design is correct and usable.** These things must be fixed or explained:

| # | Problem | What to do |
|---|---|---|
| 1 | `torque_pid_parallel_electromechanical.slx` was saved in **R2026b**, so R2026a cannot open it. | In R2026a run `build_pid_model`. It rebuilds the model in about a minute (checked). Then save it. |
| 2 | The zip contains a **second, older copy** of the whole project (`FURUTA_FINAL_CLEAN_with_PID/FURUTA_FINAL_CLEAN/`) and `ESP32_HIL.zip` twice. If both copies are on the path, MATLAB warns that the models are **shadowed** and may load the old one. | Delete the inner `FURUTA_FINAL_CLEAN` folder and the duplicate `ESP32_HIL.zip` before adding the PID files to the project. |
| 3 | The note says "gain margin 11.6 dB". The loop is open-loop unstable, so `allmargin` reports **−11.5 dB**: the gain can be **lowered** by 11.5 dB (×0.27) before the loop goes unstable. That is the useful margin here. | Write it in the report as a downward gain margin of 11.5 dB (with the phase margin of 63.6°), not as an upward one. |
| 4 | Settling 0.23 s is for θ1 only. The two slowest poles sit at exactly −1.0 rad/s, the limit set in the tuning (`minDecayRate = 1`), so the **arm** returns to 0 only after about 4–5 s. | Report the arm settling time too. If the spec needs a faster arm, raise `minDecayRate`. |
| 5 | The PID was tuned on the **torque-input** model, where the motor never turns (the zip note says so in section 6.3). Its gains are in N·m and **cannot be flashed as they are**. The rig PID is in **volts** (main.c: KP_PEN 28, KD_PEN 2.2, KP_ARM −1.2, KD_ARM −1.2, KI_ARM −0.6), tuned on the hardware. | In the report, show both: the **design** (systune, margins, poles) and the **implemented** volt-PID. `Rig/` has a plant where the motor turns (fitted to the rig logs), and it runs the volt-PID (see Part 3). |
| 6 | The integral is on the arm, not on the pendulum. | That is correct and standard: the arm integral removes the arm offset. The design script explains why. No TA question needed, but justify it in the report. |
| 7 | CAD paths still point to `C:\Users\lenovo\...`. | The zip's `point_cad_to_this_folder` fixes this in memory. Run it before saving a model. |
| 8 | The team's hybrid Stateflow model has no PID choice, and its LQR/PP selector is hard-coded to 1, so it always uses PP (zip note §7; `configure_hybrid_model.m`). | `Rig/` already has a Stateflow supervisor with LQR / PP / PID as a tunable choice, used both in simulation and on the ESP32. Use that one for the final submission, or fix the selector. |

---

## Part 2 — The GUI (dashboard + digital twin) — **NEW: `Rig/dashboard/furuta_dashboard.m`**

Nothing for this existed in the project, so I wrote it. One window, as §4.5 and §4.6 of the project description require:

- **Live θ1, θ0 and u** strip charts (last 10 s, with the 50° and 85° arm limits drawn).
- **Active hybrid state** as a coloured banner: IDLE (grey), SWING-UP (orange), STABILIZE (green), E-STOP (red). It also shows the selected controller and the values of θ1, θ0, their rates, u and the energy E.
- **3-D digital twin** inside the same window: arm 57.3 mm, pendulum 135 mm, Figure 1 notation, with a trail of the pendulum tip. The 85° soft-limit sector is drawn, and the arm colour follows |u|. It is driven by the **same measured θ0, θ1** that the controller on the ESP32 uses in the same tick, so it is not a separate simulation.
- **Buttons** Connect / Zero / Go / Stop and the controller choice (LQR / PP / PID). These change only `hwZero`, `hwRun` and `hwMode`. All safety limits stay in the Stateflow chart on the ESP32, and the hardware E-stop stays active.

```matlab
cd('C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\Rig'); rig_startup
furuta_dashboard                                              % LIVE on the rig (COM5)
furuta_dashboard('results\hw_session\sl_pid_r2.mat')          % REPLAY of today's PID rig run
```

**Checked:**
- **Replay mode:** with the PID rig run (`Rig/results/dashboard_replay_sl_pid_r2.png`) and the LQR v2 best run (`Rig/releases/LQR_v2_20261217/runs/dashboard_lqr_v2_best_run.png`).
- **LIVE mode (17 Dec):** the user ran the rig from the dashboard and reported "it worked". The banner, twin and charts followed the rig, and the hardware E-stop stopped it.

**Changed after the live use (17 Dec):**
- Go and Stop are now solid green and red, with bold white text.
- Go after an E-stop release now restarts the run, like `g` in main.c. The banner shows "E-STOP (pressed)" or "E-STOP: press Go".
- Only one command runs at a time, and the buttons are greyed out meanwhile. Fast clicks had dropped the link.
- The dashboard tells the user when the link to the board is lost.
- The controller list opens on LQR and shows each controller's gains.

These changes are not yet tested live.

**Known problem:** the external-mode link dropped by itself 3 times on 17 Dec (twice during a run). The board then keeps its last command until the E-stop, motor power or a reset stops it. A board-side "no host → motor off" watchdog is the next fix (Part 4).

Close the background `hw_session` before using the dashboard live, because only one program can hold COM5.

Possible improvement for the twin mark ("correct geometry"): the twin is a 3-D line model with the real lengths. The
team's STEP files do not match the rig (the CAD pendulum is 80 mm, the rig's 135 mm; see `MATLAB_LOG.md` M1.2), so the
CAD would show the wrong geometry.

---

## Part 3 — Rubric checklist (status 17 Dec 2026)

✅ done and shown · 🟡 partly / needs a run or a write-up · ❌ missing

### Progress submission (3)
| Item | Marks | Status | Evidence / what is missing |
|---|---|---|---|
| Pendulum model (θ0, θ1, τ input) | 1 | ✅ | `Base_Model` (Simscape Multibody, torque input). `Rig/plant` (Multibody + DC motor that really turns, voltage input, fitted to the rig) |
| Open-loop validation | 0.5 | ✅ | `Rig/validation/crosscheck_plant.m`: Simscape vs equations agree within 0.08° over 3 s. Plant vs 4804 rig-log windows: `Rig/results/plant_validation_*`. Also show one plot of hanging = stable oscillation and upright = unstable. |
| Stability analysis | 0.5 | ✅ | `linearize_torque_plant.m`: eig(A) gives one unstable pole at +13.55 rad/s; ctrb rank 4 (reduced), obsv checked. Explain why the 5-state model has ctrb rank 2 (`VALIDATION_SUMMARY.md` line 15). |
| Three designs + pole justification | 1 | ✅ | PP and LQR (`design_torque_controllers.m`), PID (zip, Part 1). **Rig (volt) designs, 17 Dec:** `Rig/controller/design_lqr.m` (dlqr, Q = diag(2.887, 0.8, 0, 0, 0.5), R = 1) and `design_pp.m` (poles −25.2 ± 12.2i, −7.99, −2.10, −0.5), both with an arm-integral state. |

### 1. Hardware prototype & dashboard (4)
| Item | Marks | Status | Evidence / what is missing |
|---|---|---|---|
| Build quality & safety | 0.5 | 🟡 | Pendulum encoder 600 PPR (≥ 360 ✓); E-stop on GPIO 23 ✓; soft limits 85° cutoff, 75° brake, 50° fallback ✓. **Your part:** rigid mounting (bolts were loose today, LQR r1) and hidden wiring. |
| Real-time HIL stabilisation (≥ 2 of 3 controllers, Stateflow on the hardware) | 1 | ✅ | RIG, Simulink build `furuta_esp32` (Stateflow and controller generated from Simulink, running on the ESP32). **v1 gains:** PID r2 held 49.7 s, PP r1 42.5 s, LQR r2 24.3 s. **v2 gains (17 Dec):** LQR v2 r1 held 25.4 s, r2 57.9 s to the stop (pendulum rms 0.89°, arm mean +0.6°, arm rms 4.4°). PP v2 r1 held ≥ 15.1 s when the data ended (pendulum rms 0.87°, arm rms 3.8°). Releases: `Rig/releases/LQR_v2_20261217`, `PP_v2_20261217`. Still needed: a 2nd full PP v2 run and a 2nd PID run on this build (§4.7). |
| Swing-up on hardware | 1 | ✅ | Energy-based swing-up inside the SWINGUP state; it caught in every Simulink-build run (8 runs, first catch 1.8–35.8 s). Catch time varies a lot. |
| Dashboard | 1 | ✅ | Used LIVE on the rig on 17 Dec, and checked in replay (Part 2). Later fixes (colours, E-stop restart, one command at a time) still need one live check. |
| Robustness to push | 0.5 | ❌ (Simulink build) | Push tests exist for the ESP-IDF firmware (`releases/.../push_tests`) but not yet for the Simulink build. **Next:** 2–3 repeatable pushes per controller. |

### 2. Digital twin (2)
| Item | Marks | Status | |
|---|---|---|---|
| Animated model | 0.5 | ✅/🟡 | 3-D line model with the real lengths (Part 2). The STEP files do not match the rig, so no CAD. |
| Synchronised with the real system | 1 | ✅ | Driven by the ESP32's own measured θ0, θ1 and u. Used live on 17 Dec. Show it in the video. |
| In the same dashboard | 0.5 | ✅ | Same window. |

### 3. Technical report (4) — ❌ not written yet; the material exists
| Item | Where the material is |
|---|---|
| Notation (Figure 1), references, **contribution log** | Contribution log: team. References: cite the 9.x videos and anything used. |
| Euler–Lagrange, assumptions, parameter identification, linearisation, eig, ctrb/obsv | `Linearization_Stability/`, `Parameter-Estimation/`, rig fit (`Rig/params/furuta_rig_params.m` with sources, `MATLAB_LOG.md` M1.3–M1.6) |
| PID / PP / LQR: spec, method (Figure 2), gains, Q, R and pole justification | `design_torque_controllers.m`, Part 1. Rig gains and the reasons for them: `Rig/releases/LQR_v2_20261217/README.md` and `PP_v2_20261217/README.md`. They cover the arm-offset reason for the integral, the Q found behind the main.c LQR, and the "damped" PP that failed on the rig (a good "simulation vs experiment" story). |
| Hybrid (Stateflow): states, guards, capture region, safety transitions | `Rig/controller/build_ctrl_lib.m` (chart IDLE / ACTIVE{SWINGUP, STABILIZE} / ESTOP). Capture guard on θ1 **and its rate**: `furuta_capture_ready.m` (\|θ1\| < 12°, \|θ1 + θ̇1/ω0\| < 0.25, \|θ0\| < 25°, \|θ̇0\| < 8, 0.01 < E < 0.045). Safety: E-stop and \|θ0\| > 85° → ESTOP, \|θ1\| > 35° or \|θ0\| > 50° → back to SWINGUP |
| Metrics table (rise, peak, overshoot, settling, ss error, IAE/ISE/ITAE, effort, **disturbance recovery**) | Everything except disturbance recovery is in `pid_pp_lqr_10deg_metrics.csv`. **Missing:** push-recovery metrics (simulation: `Rig/sim/sim_campaign.m` with pushes, still needs push-size tuning). |
| Simulation vs experiment, **overlaid and analysed** | ❌ **Missing.** The tools exist (`run_rig_sim`, rig logs, `rig_run_stats`). Next: overlay sim vs rig for each controller, catch and hold. Differences already known: 20 ms delay, dead band, motor stall at break-away. |

### 5. Simulation & implementation (4)
| Item | Marks | Status | Evidence |
|---|---|---|---|
| Plant validated against the state-space model | 0.5 | ✅ | `crosscheck_plant.m`, `validate_plant_vs_rig.m` |
| Three controllers in Simulink, each meeting its spec | 1.5 | ✅ | Torque models (PP, LQR, PID: Part 1) and `Rig/` volt controllers in one shared library. Write each spec down explicitly. |
| Stateflow supervisor (swing-up + stabilise states, capture guard on θ1 and rate, safety fallback, swing-up law inside the state) | 1.5 | ✅ | `furuta_ctrl_lib.slx` / Supervisor chart, same block in simulation and on the ESP32 |
| Model organisation (subsystems, comments, **version backups**) | 0.5 | 🟡 | Dated releases now exist (`Rig/releases/LQR_v2_20261217`, `PP_v2_20261217`, each with build, sources, runs and README), plus `*.bak_*` copies and `MATLAB_LOG.md`. Still no git. Clean the loose files (`scriptfortransfertimeseries.m`, build outputs `*_ert_rtw`, `*.slxc`, `.bin` in the root). |

### 6. Demo video (3) — ❌ not made
≤ 5 min: swing-up, balance, a push, dashboard and twin on the rig, then a short design and simulation explanation.

### Deductions — none apply
PID, PP and LQR are all there; the Stateflow switching logic exists; HIL is real (the Simulink build runs on the ESP32).

---

## Estimated score today (my reading of the rubric, not an official grade)

| Section | Marks | Estimate | Why marks are missing |
|---|---|---|---|
| Progress submission | 3 | 3 | – |
| 1. Hardware & dashboard | 4 | 3.0–3.5 | No push tests on the Simulink build (0.5); mounting and wiring (part of 0.5) |
| 2. Digital twin | 2 | 1.75–2 | Line model, not CAD |
| 3. Technical report | 4 | 0 | Not written yet. The material exists, including the sim-vs-rig story; the overlay plots are still missing |
| 5. Simulation & implementation | 4 | 3.75–4 | No git (version backups only partly) |
| 6. Demo video | 3 | 0 | Not made |
| **Total** | **20** | **≈ 11.5–12.5** | The report and the video are 7 of the 8 missing marks |

## Part 4 — Next steps, in order (updated 17 Dec)
1. **Rig safety:** a board-side watchdog that turns the motor off when the host link is lost, and find the cause of the link drops (try 115200 baud).
2. **Rig:** a 2nd full run of PP v2, a 2nd PID run on this build, then 2–3 pushes per controller (robustness, §4.7).
3. **Rig:** one live check of the updated dashboard. Record it for the video.
4. **Simulation:** push-recovery metrics, and sim-vs-rig overlay plots with the analysis (report §3).
5. Put the PID into the project (fix items 1–2 of Part 1), back up, and clean the root folder.
6. **Report and video (team):** 7 of the 20 marks.

Everything changed or run in the MATLAB phase is logged in `MATLAB_LOG.md`.
