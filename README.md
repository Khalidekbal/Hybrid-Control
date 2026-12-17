# Furuta Pendulum: Hybrid Swing-Up and Stabilisation (MATLAB / Simulink / ESP32)

This is a rotary inverted pendulum (Furuta pendulum), modelled, controlled and run on real hardware:

- **Plant:** a Simscape Multibody model of the rig with its DC motor, fitted to measured rig data.
- **Controllers:** LQR, pole placement and PID, all in motor volts at 200 Hz.
- **Supervisor:** a Stateflow chart that runs swing-up → capture → stabilise → fallback / E-stop.
- **Hardware-in-the-loop:** the same Simulink controller block, code-generated and running on an **ESP32**.
- **Dashboard:** a live dashboard with a 3-D digital twin, driven by the board's own measurements.
- **Reference firmware:** the original hand-written **ESP-IDF** firmware (C) that was tuned on the rig first.

*Hybrid Control course project, Fall 2026.*

---

## Repository layout

```
FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN/      MATLAB / Simulink project (start here)
│  run_all.m                    one entry point: set-up + menu (simulate, design, dashboard, flash, replay)
│  HOW_TO_RUN_MANUALLY.md       step-by-step guide without any helper scripts
│  README_PID_AND_RUBRIC_CHECK.md   PID review + rubric checklist and status
│  MATLAB_LOG.md                log of every change and every rig / simulation run
│
├─ Rig/                         rig-matched work (fitted plant, volt controllers, HIL, dashboard)
│  ├─ params/furuta_rig_params.m    all numbers: plant fit, gains, swing-up, safety limits
│  ├─ plant/                    Simscape plant (DC motor + arm + pendulum)
│  ├─ controller/               furuta_ctrl_lib.slx (Stateflow supervisor + LQR/PP/PID + swing-up),
│  │                            design_lqr.m, design_pp.m
│  ├─ sim/                      closed-loop simulation furuta_rig_sim.slx, run_rig_sim.m
│  ├─ validation/               plant vs equations, plant vs rig logs
│  ├─ hardware/                 furuta_esp32.slx (ESP32 target, external mode), encoder driver src/
│  ├─ dashboard/                furuta_dashboard.m (live + replay, digital twin)
│  ├─ analysis/                 run statistics, controller studies
│  ├─ releases/                 saved builds: LQR_v2_20261217, PP_v2_20261217 (build, sources, runs, README)
│  └─ results/                  rig runs (hw_session/*.mat), simulation logs, plots
│
├─ Base_Model/, Linearization_Stability/, Torque_Input_Controllers/,
│  Energy_Swing_Up/, Hybrid_Stateflow/, Parameter-Estimation/
│                               first design phase: torque-input models, linearisation,
│                               PP/LQR design, energy swing-up (run_all_torque_models.m)
└─ CAD/                         STEP files

esp coding/code_test_hybrid/                ESP-IDF firmware (C) — the reference implementation
│  main/main.c                  controllers, swing-up, safety (proven on the rig first)
│  TUNING_LOG.md                every firmware change and rig run
│  releases/                    versioned firmware binaries + README with the flash command
│  sim_test/                    host-side simulation of main.c
└─ tools/                       serial console and run tools (Python)
```

---

## Quick start

Requirements:
- MATLAB **R2026a** with Simulink, Simscape, Simscape Multibody, Stateflow, the Control System Toolbox and Embedded Coder.
- For the hardware: the **Simulink Support Package for Arduino Hardware** (ESP32).

```matlab
cd('<repo>/FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN')
run_all            % set-up, prints the gains, then a menu
```

| Menu | What it does |
|---|---|
| 1 | Simulate one controller and watch it in the dashboard |
| 2 | Simulate all three controllers (table) |
| 3 | Show the LQR and PP designs (gains, poles) |
| 4 | **Live dashboard on the rig** |
| 5 | Flash the controller to the ESP32 |
| 6 | Replay the best rig runs |
| 7 | Open the Simulink models |
| 8 | Rebuild and validate the first-phase torque models |

Every step is also explained in **[HOW_TO_RUN_MANUALLY.md](FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN/HOW_TO_RUN_MANUALLY.md)**, including how to run them by hand.

---

## Hardware

| Item | Value |
|---|---|
| Controller board | ESP32 (Arduino support package build, external mode over USB serial) |
| Motor drive | H-bridge: PWM on GPIO 5 (5 kHz), direction on GPIO 19 / 21; 12 V supply |
| Arm encoder | GPIO 25 / 26, 1496 counts/rev (×4 quadrature) |
| Pendulum encoder | GPIO 32 / 33, 600 PPR → 2400 counts/rev |
| Emergency stop | GPIO 23, input with pull-up, HIGH = stop |
| Control rate | 200 Hz (5 ms) |

The encoders are read by the same quadrature decoder as the ESP-IDF firmware (`Rig/hardware/src/furuta_enc.cpp`: pull-ups, interrupts on both edges, transition table). The stock Arduino encoder block has no pull-ups and froze the open-collector pendulum encoder.

---

## Plant model (fitted to the rig)

The motor and arm, above the motor dead band (`Rig/params/furuta_rig_params.m`):

```
θ̈0 = 78.3·dz(u) − 19.9·θ̇0                    dz: 5.7 V dead band
θ̈1 = 107.6·sin θ1 − 0.2·θ̇1 − dry friction + 0.70·cos θ1·θ̈0(t − 20 ms)
```

- θ0 is the arm angle; θ1 is the pendulum angle, with 0 = upright.
- The Simscape model uses an equivalent DC motor (Kt = Ke = 0.1668, R = 4.2 Ω).
- It was checked against the equations and against 4804 windows of rig logs (`Rig/validation/`).

---

## Controllers

All controllers output motor volts at 200 Hz. They share:
- a 20 ms pendulum predictor;
- dead-band compensation;
- the safety limits below.

The gains are in `Rig/params/furuta_rig_params.m`. The design scripts are in `Rig/controller/`.

| Key | Controller | Design | Gains (u = −(K·x + Ki·∫θ0), x = [θ0 θ̇0 θ1 θ̇1]) |
|---|---|---|---|
| 1 | **LQR v2** | `dlqr`, Q = diag(2.887, 0.8, 0, 0, 0.5), R = 1, arm-integral state | K = [−1.823 −1.396 33.038 3.154], Ki = −0.586 |
| 2 | **Pole placement v2** | `place`, poles −25.2 ± 12.21i, −7.99, −2.10, −0.5 (integral) | K = [−1.887 −1.278 27.524 2.527], Ki = −0.706 |
| 3 | **PID** | arm PID + pendulum PD | arm Kp −1.2, Kd −1.2, Ki −0.6; pendulum Kp 28, Kd 2.2 |

**Why the arm integral (v2):** without it, a 1° error in the pendulum zero left the arm about 15° off centre (K3/|K1|). On the rig that was +6° to +30°, which pushed the arm into the 50° fallback. The v1 gains (from the ESP-IDF firmware) are listed in the release READMEs.

### Hybrid supervisor (Stateflow, `furuta_ctrl_lib.slx`)

```
IDLE ──go──▶ SWINGUP ──capture──▶ STABILIZE
               ▲                     │ |θ1| > 35° or |θ0| > 50°
               └─────────────────────┘
any state ── E-stop or |θ0| > 85° ──▶ ESTOP (latched; release + go restarts)
```

- **Swing-up:** energy based, inside the SWINGUP state.
- **Capture guard:** |θ1| < 12°, |θ1 + θ̇1/ω0| < 0.25, |θ0| < 25°, |θ̇0| < 8 rad/s, 0.01 < E < 0.045.

### Safety

These limits are the same in simulation and on hardware:
- **85°** arm cutoff;
- **75°** brake;
- **50°** stabilise fallback;
- hardware **E-stop**.

---

## Results

**RIG** = measured on the real pendulum with the Simulink build on the ESP32. **SIMULATION** = the Simscape model. They are never mixed.

RIG, Simulink build. Statistics are for the hold, after its first second.

| Run | Catch | Hold | Pendulum rms | Arm mean | Arm rms |
|---|---|---|---|---|---|
| LQR v1 (sl_lqr_r2) | 35.8 s | 24.3 s | 1.40° | +6.3° | 8.5° |
| **LQR v2 (best, r2)** | **1.84 s** | **57.9 s to stop** | **0.89°** | **+0.6°** | **4.4°** |
| PP v1 (sl_pp_r1) | 18.1 s | 42.5 s | 0.66° | +1.0° | 5.7° |
| **PP v2 (best, r1)** | **17.7 s** | **≥ 15.1 s\*** | **0.87°** | **+1.5°** | **3.8°** |
| PID (sl_pid_r2) | 10.95 s | 49.7 s | 0.83° | +0.5° | 5.1° |

\* The external-mode link dropped while the pendulum was still balancing. The rig varies from run to run, so judge on several runs; see `MATLAB_LOG.md` for every run.

SIMULATION, 61 s with two 1 rad/s kicks and a 1° pendulum imbalance:

| Controller | Arm mean | Arm rms | Falls |
|---|---|---|---|
| LQR v1 / v2 | −17.6° / −4.5° | 21.4° / 13.5° | 0 / 0 |
| PP v1 / v2 | −22.4° / −0.5° | 25.9° / 13.4° | 1 / 0 |

---

## Firmware (ESP-IDF, reference)

`esp coding/code_test_hybrid` is the hand-written C firmware that was tuned on the rig before the MATLAB phase. It is the reference whenever the two implementations disagree. The release binaries and the flash command are in `esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW/README.md`. Flashing the Simulink build replaces this firmware, and the command there restores it.

## Known limitations

- The external-mode serial link sometimes drops (three times on 17 Dec). The board then keeps its last command until the E-stop, motor power or a reset stops it. A board-side watchdog is planned.
- Push-recovery tests have been done on the ESP-IDF firmware but not yet on the Simulink build.
- The digital twin is a 3-D line model with the real lengths. The CAD files do not match the rig's pendulum length.

## Documentation

- [HOW_TO_RUN_MANUALLY.md](FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN/HOW_TO_RUN_MANUALLY.md): how to run everything.
- [README_PID_AND_RUBRIC_CHECK.md](FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN/README_PID_AND_RUBRIC_CHECK.md): PID review, rubric checklist.
- [MATLAB_LOG.md](FURUTA_FINAL_CLEAN/FURUTA_FINAL_CLEAN/MATLAB_LOG.md): MATLAB-phase log.
- [TUNING_LOG.md](esp%20coding/code_test_hybrid/TUNING_LOG.md): firmware tuning log.
- `Rig/releases/*/README.md`: design and results of each saved controller version.
