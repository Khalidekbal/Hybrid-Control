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

## Start here

**The final project is [`Furuta_Clean/2_MATLAB_Final`](Furuta_Clean/2_MATLAB_Final).** Open that folder in MATLAB and run `run_all.m`. It is the only file you need to start.

```matlab
cd('<repo>/Furuta_Clean/2_MATLAB_Final')
run_all            % set-up, prints the gains, then a menu
```

| Menu | What it does |
|---|---|
| 1 | Simulate one controller and watch it in the dashboard (SIMULATION) |
| 2 | Simulate all three controllers, table (SIMULATION) |
| 3 | Show the LQR and PP designs (gains, poles) |
| 4 | **Live dashboard on the rig** |
| 5 | Load the program onto the ESP32 |
| 6 | Replay the best rig runs |
| 7 | Open the two main Simulink models (simulation and ESP32) |
| 8 | Settling time and specs, simulation against hardware |

Every step is also explained in **[HOW_TO_RUN_MANUALLY.md](Furuta_Clean/2_MATLAB_Final/HOW_TO_RUN_MANUALLY.md)**.

Requirements: MATLAB **R2026a** with Simulink, Stateflow, Simscape, Simscape Multibody, Simscape Electrical, Control System Toolbox and Embedded Coder. For the hardware also the **Simulink Support Package for Arduino Hardware** (ESP32).

## Repository layout

```
Furuta_Clean/2_MATLAB_Final/                FINAL PROJECT (start here)
│  run_all.m                    the one file to run: set-up + menu
│  HOW_TO_RUN_MANUALLY.md, HARDWARE_COMMANDS.md   step-by-step guides
│  MATLAB_LOG.md                log of every change and every rig / simulation run
├─ Simple_Simulation/           furuta_simple_sim_hbridge.slx: the complete simulation in one file
├─ Rig/
│  ├─ hardware/                 furuta_esp32.slx (complete ESP32 program), furuta_dashboard.m,
│  │                            design_lqr.m, design_pp.m
│  ├─ params/furuta_rig_params.m    all numbers: plant fit, gains, swing-up, safety limits
│  ├─ plant/, validation/       plant model and its checks against equations and rig logs
│  ├─ results/hw_session/       recorded rig runs
│  └─ releases/                 dated builds
├─ Controller_Specs_Simulation_vs_Hardware/   settling times and specs (Excel, data, figures)
├─ Modeling_and_Linearization/  CAD model, linearization, parameter estimation, first designs
└─ Report/                      scripts, data and figures of the report

FURUTA_FINAL_CLEAN/                         earlier version of the MATLAB project (kept for reference)

esp coding/code_test_hybrid/                ESP-IDF firmware (C), the reference implementation
│  main/main.c                  controllers, swing-up, safety (proven on the rig first)
│  TUNING_LOG.md                every firmware change and rig run
│  releases/                    versioned firmware binaries + README with the flash command
│  sim_test/                    host-side simulation of main.c
└─ tools/                       serial console and run tools (Python)
```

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

The encoders are read by the same quadrature decoder as the ESP-IDF firmware (inside `furuta_esp32.slx`: pull-ups, interrupts on both edges, transition table). The stock Arduino encoder block has no pull-ups and froze the open-collector pendulum encoder.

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
- dead-band compensation: 5.2 V on the ESP32; 5.8 V (LQR, PID) or 5.9 V (PP) in the simulation;
- the safety limits below.

The gains are in `Rig/params/furuta_rig_params.m`. The design scripts are in `Rig/hardware/`.

| Key | Controller | Design | Gains (u = −(K·x + Ki·∫θ0), x = [θ0 θ̇0 θ1 θ̇1]) |
|---|---|---|---|
| 1 | **LQR v2** | `dlqr`, Q = diag(2.887, 0.8, 0, 0, 0.5), R = 1, arm-integral state | K = [−1.823 −1.396 33.038 3.154], Ki = −0.586 |
| 2 | **Pole placement v2** | `place`, poles −25.2 ± 12.21i, −7.99, −2.10, −0.5 (integral) | K = [−1.887 −1.278 27.524 2.527], Ki = −0.706 |
| 3 | **PID** | arm PID + pendulum PD | arm Kp −1.2, Kd −1.2, Ki −0.6; pendulum Kp 28, Kd 2.2 |

**Why the arm integral (v2):** without it, a 1° error in the pendulum zero left the arm about 15° off centre (K3/|K1|). On the rig that was +6° to +30°, which pushed the arm into the 50° fallback. The v1 gains (from the ESP-IDF firmware) are listed in the release READMEs.

### Hybrid supervisor (Stateflow, inside both models)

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

Median of all runs with the final gains. SIMULATION: 5 runs per controller. RIG: 3 LQR, 2 PP and 2 PID runs.

| After the swing-up | LQR SIM | LQR RIG | PP SIM | PP RIG | PID SIM | PID RIG |
|---|---|---|---|---|---|---|
| Settling time to ±3° | 0.44 s | 0.44 s | 0.24 s | 0.35 s | 0.19 s | 0.37 s |
| Overshoot | 3.0° | 3.8° | 3.0° | 3.6° | 1.8° | 2.2° |
| Pendulum rms while holding | 0.14° | 0.76° | 0.15° | 0.95° | 0.16° | 0.74° |
| Arm swing rms while holding | 0.8° | 4.9° | 0.7° | 4.6° | 0.8° | 4.9° |
| Voltage rms while holding | 5.3 V | 5.5 V | 5.2 V | 5.5 V | 5.0 V | 5.5 V |
| Longest hold | 34.5 s | 52.1 s | 34.5 s | 34.7 s | 34.5 s | 40.2 s |

- The simulation holds calmer than the rig. Its dead band is fixed and fully cancelled; the real one changes with friction and gear play.
- One of the three LQR rig runs lost its first catch and caught again. No other run fell.
- All specs: [Controller_Specs_Simulation_vs_Hardware](Furuta_Clean/2_MATLAB_Final/Controller_Specs_Simulation_vs_Hardware/README.md).

---

## Firmware (ESP-IDF, reference)

`esp coding/code_test_hybrid` is the hand-written C firmware that was tuned on the rig before the MATLAB phase. It is the reference whenever the two implementations disagree. The release binaries and the flash command are in `esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW/README.md`. Flashing the Simulink build replaces this firmware, and the command there restores it.

## Known limitations

- The external-mode serial link sometimes drops (three times on 17 Dec). The board then keeps its last command until the E-stop, motor power or a reset stops it. A board-side watchdog is planned.
- Push-recovery tests have been done on the ESP-IDF firmware but not yet on the Simulink build.
- The digital twin is a 3-D line model with the real lengths. The CAD files do not match the rig's pendulum length.

## Documentation

- [HOW_TO_RUN_MANUALLY.md](Furuta_Clean/2_MATLAB_Final/HOW_TO_RUN_MANUALLY.md): how to run everything.
- [HARDWARE_COMMANDS.md](Furuta_Clean/2_MATLAB_Final/HARDWARE_COMMANDS.md): rig commands.
- [MATLAB_LOG.md](Furuta_Clean/2_MATLAB_Final/MATLAB_LOG.md): log of every change and run.
- [TUNING_LOG.md](esp%20coding/code_test_hybrid/TUNING_LOG.md): firmware tuning log.
