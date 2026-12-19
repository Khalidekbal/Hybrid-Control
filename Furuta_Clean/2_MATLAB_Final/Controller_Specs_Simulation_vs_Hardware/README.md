# Settling time and specs of LQR, PP and PID

Simulation and real hardware, measured with the same code. Same numbers in Excel: `Controller_Specs_Results.xlsx`.

Cells show the **median (smallest to largest)**, or one number if there was one run.

## 1. Settling time summary

| Settling specs | LQR | PP | PID |
|---|---|---|---|
| **Controller alone**, SIMULATION, 10° start | 0.38 s | 0.34 s | 0.31 s |
| **After the swing-up**, SIMULATION | 0.44 s (0.20 to 0.46 s) | 0.24 s (0.17 to 0.45 s) | 0.19 s (0.17 to 0.24 s) |
| **After the swing-up**, HARDWARE | 0.44 s (0.19 to 0.73 s) | 0.35 s (0.22 to 0.47 s) | 0.37 s (0.24 to 0.49 s) |
| **Go to settled**, SIMULATION | 5.7 s (3.9 to 7.9 s) | 5.7 s (3.9 to 7.9 s) | 5.7 s (3.7 to 7.9 s) |
| **Go to settled**, HARDWARE | 8.8 s (2.6 to 35.2 s) | 12.2 s (6.5 to 17.9 s) | 20.8 s (11.4 to 30.1 s) |

- All three controllers settle in less than 1 second, in simulation and on the hardware.
- The swing-up takes most of the total time, and its time changes a lot from run to run. It is the same code for all three controllers, so a late catch says nothing about LQR, PP or PID.
- **There is no hardware test of a controller alone.** Every hardware run starts with the swing-up. "After the swing-up, HARDWARE" counts only from the moment the controller takes over, so it is the closest thing to it.
- There are only 2 or 3 hardware runs per controller. That is not enough to rank them.

![Settling, all runs](figures/1_settling_all_runs.png)

The grey band is ±3°. Every line is one run, turned so that it starts on the positive side.

## 2. Controller alone (SIMULATION, no swing-up)

The pendulum is released 5° or 10° from upright and the controller starts at once. One run per column, 15 s.

| Spec | LQR 5° | LQR 10° | PP 5° | PP 10° | PID 5° | PID 10° |
|---|---|---|---|---|---|---|
| Settling time to ±3° after the controller takes over | 0.05 s | 0.38 s | 0.05 s | 0.34 s | 0.05 s | 0.31 s |
| Settling time to ±2° after the controller takes over | 0.34 s | 0.76 s | 0.30 s | 0.66 s | 0.23 s | 0.35 s |
| Rise time (10 % of the takeover angle) | 0.07 s | 0.07 s | 0.07 s | 0.07 s | 0.07 s | 0.07 s |
| Overshoot | 2.6° | 5.6° | 2.9° | 6.6° | 2.3° | 5.0° |
| Overshoot in % | 52 % | 55 % | 58 % | 66 % | 45 % | 49 % |
| Peak time | 0.25 s | 0.24 s | 0.18 s | 0.20 s | 0.20 s | 0.19 s |
| Pendulum steady-state error (mean) | 0.01° | 0.00° | -0.01° | 0.01° | 0.00° | 0.00° |
| Arm steady-state error (mean) | 0.8° | 1.4° | 0.4° | 1.1° | 0.6° | 1.3° |
| Pendulum rms while holding | 0.14° | 0.14° | 0.16° | 0.18° | 0.20° | 0.16° |
| Arm swing rms while holding | 0.9° | 1.9° | 1.0° | 1.8° | 1.4° | 2.4° |
| Largest pendulum angle after settling | 2.6° | 2.9° | 2.9° | 2.7° | 2.6° | 2.9° |
| Largest arm angle during the hold | 21° | 45° | 19° | 42° | 18° | 40° |
| Peak voltage in the first 5 s | 9.6 V | 12.0 V | 9.0 V | 11.8 V | 8.9 V | 11.6 V |
| Voltage rms while holding | 5.4 V | 5.2 V | 5.0 V | 5.4 V | 5.1 V | 5.3 V |
| Falls in 15 s | 0 | 0 | 0 | 0 | 0 | 0 |

With the 5° start the pendulum enters ±3° almost at once and its overshoot stays inside, so the settling time is very short. **Use the 10° column to compare.**

## 3. With the swing-up (SIMULATION)

Five runs per controller from hanging, with the arm placed at -2°, -1°, 0°, 1° and 2°. 40 s after Go.

| Spec | LQR | PP | PID |
|---|---|---|---|
| Number of runs | 5 | 5 | 5 |
| Time from Go to the first catch | 5.5 s (3.5 to 7.6 s) | 5.5 s (3.5 to 7.6 s) | 5.5 s (3.5 to 7.6 s) |
| **Go to settled (swing-up + settling)** | 5.7 s (3.9 to 7.9 s) | 5.7 s (3.9 to 7.9 s) | 5.7 s (3.7 to 7.9 s) |
| Settling time to ±3° after the controller takes over | 0.44 s (0.20 to 0.46 s) | 0.24 s (0.17 to 0.45 s) | 0.19 s (0.17 to 0.24 s) |
| Settling time to ±2° after the controller takes over | 0.56 s (0.53 to 0.65 s) | 0.50 s (0.47 to 0.55 s) | 0.22 s (0.20 to 0.26 s) |
| Rise time (10 % of the takeover angle) | 0.22 s (0.03 to 0.23 s) | 0.22 s (0.03 to 0.23 s) | 0.24 s (0.03 to 0.25 s) |
| Overshoot | 3.0° (2.4 to 3.2°) | 3.0° (2.9 to 3.5°) | 1.8° (1.7 to 1.8°) |
| Overshoot in % | 26 % (25 to 70 %) | 27 % (24 to 83 %) | 15 % (14 to 52 %) |
| Peak time | 0.42 s (0.41 to 0.54 s) | 0.36 s (0.35 to 0.44 s) | 0.44 s (0.40 to 0.48 s) |
| Pendulum steady-state error (mean) | 0.00° (-0.01 to 0.00°) | 0.00° (0.00 to 0.01°) | 0.00° (-0.01 to 0.00°) |
| Arm steady-state error (mean) | 0.1° (-0.2 to 0.2°) | 0.1° (-0.1 to 0.2°) | 0.0° (-0.2 to 0.1°) |
| Pendulum rms while holding | 0.14° (0.13 to 0.17°) | 0.15° (0.14 to 0.17°) | 0.16° (0.14 to 0.17°) |
| Arm swing rms while holding | 0.8° (0.6 to 0.8°) | 0.7° (0.5 to 0.8°) | 0.8° (0.7 to 1.0°) |
| Largest pendulum angle after settling | 2.9° (2.9 to 3.0°) | 2.9° (2.9 to 3.0°) | 2.9° (2.7 to 2.9°) |
| Largest arm angle during the hold | 22° (19 to 28°) | 20° (16 to 30°) | 19° (12 to 30°) |
| Peak voltage in the first 5 s | 11.4 V (10.1 to 12.0 V) | 10.4 V (9.3 to 12.0 V) | 9.2 V (8.1 to 12.0 V) |
| Voltage rms while holding | 5.3 V (5.2 to 5.4 V) | 5.2 V (5.2 to 5.3 V) | 5.0 V (4.6 to 5.2 V) |
| Longest hold | 34.5 s (32.4 to 36.5 s) | 34.5 s (32.4 to 36.5 s) | 34.5 s (32.4 to 36.5 s) |
| Falls after a catch (all runs) | 0 | 0 | 0 |

## 4. With the swing-up (HARDWARE, all runs)

| Spec | LQR | PP | PID |
|---|---|---|---|
| Number of runs | 3 | 2 | 2 |
| Time from Go to the first catch | 8.3 s (1.8 to 30.6 s) | 11.9 s (6.0 to 17.7 s) | 20.4 s (11.0 to 29.9 s) |
| **Go to settled (swing-up + settling)** | 8.8 s (2.6 to 35.2 s) | 12.2 s (6.5 to 17.9 s) | 20.8 s (11.4 to 30.1 s) |
| Settling time to ±3° after the controller takes over | 0.44 s (0.19 to 0.73 s) | 0.35 s (0.22 to 0.47 s) | 0.37 s (0.24 to 0.49 s) |
| Settling time to ±2° after the controller takes over | 0.99 s (0.47 to > 4.5 s) | > 4.5 s (0.33 to > 4.5 s) | 2.43 s (0.59 to 4.27 s) |
| Rise time (10 % of the takeover angle) | 0.28 s (0.19 to 0.30 s) | 0.30 s (0.24 to 0.36 s) | 0.28 s (0.26 to 0.29 s) |
| Overshoot | 3.8° (2.0 to 5.3°) | 3.6° (1.6 to 5.6°) | 2.2° (1.2 to 3.2°) |
| Overshoot in % | 44 % (18 to 57 %) | 35 % (21 to 50 %) | 21 % (13 to 29 %) |
| Peak time | 0.40 s (0.32 to 0.53 s) | 0.47 s (0.37 to 0.56 s) | 0.41 s (0.40 to 0.41 s) |
| Pendulum steady-state error (mean) | 0.37° (0.27 to 0.70°) | 0.50° (0.48 to 0.52°) | 0.50° (0.42 to 0.58°) |
| Arm steady-state error (mean) | 0.3° (0.1 to 0.3°) | 0.7° (0.2 to 1.2°) | 0.3° |
| Pendulum rms while holding | 0.76° (0.62 to 0.88°) | 0.95° (0.88 to 1.02°) | 0.74° (0.65 to 0.84°) |
| Arm swing rms while holding | 4.9° (4.1 to 6.4°) | 4.6° (3.5 to 5.8°) | 4.9° (4.9 to 5.0°) |
| Largest pendulum angle after settling | 2.7° (2.5 to 3.0°) | 3.4° (2.4 to 4.3°) | 3.2° (2.8 to 3.6°) |
| Largest arm angle during the hold | 27° (15 to 28°) | 18° (15 to 21°) | 19° (18 to 19°) |
| Peak voltage in the first 5 s | 8.3 V (8.2 to 9.4 V) | 8.9 V (8.5 to 9.4 V) | 8.8 V (8.3 to 9.4 V) |
| Voltage rms while holding | 5.5 V (5.5 to 5.8 V) | 5.5 V (5.4 to 5.5 V) | 5.5 V (5.4 to 5.5 V) |
| Longest hold | 52.1 s (25.4 to 57.9 s) | 34.7 s (15.1 to 54.3 s) | 40.2 s (30.7 to 49.7 s) |
| Falls after a catch (all runs) | 1 | 0 | 0 |

- The fall is in the older LQR run `sl_lqi_r1`: it lost the first catch, then caught again and held. Its settling numbers are from the second, long hold.
- The older PP recording (`sl_pp2b_r1`) ended while the pendulum was still up, so its real hold was at least 15.1 s.

## 5. The three hardware runs of 19 Dec 2026

These used the new single-file program `Rig/hardware/furuta_esp32.slx`.

| Hardware, 19 Dec 2026 (one run each) | LQR | PP | PID |
|---|---|---|---|
| Time from Go to the first catch | 8.3 s | 6.0 s | 29.9 s |
| **Go to settled (swing-up + settling)** | 8.8 s | 6.5 s | 30.1 s |
| Settling time to ±3° after the controller takes over | 0.44 s | 0.47 s | 0.24 s |
| Settling time to ±2° after the controller takes over | 0.47 s | > 4.5 s | 4.27 s |
| Rise time (10 % of the takeover angle) | 0.19 s | 0.24 s | 0.29 s |
| Overshoot | 5.3° | 5.6° | 1.2° |
| Overshoot in % | 44 % | 50 % | 13 % |
| Peak time | 0.32 s | 0.37 s | 0.41 s |
| Pendulum steady-state error (mean) | 0.37° | 0.48° | 0.42° |
| Arm steady-state error (mean) | 0.1° | 0.2° | 0.3° |
| Pendulum rms while holding | 0.76° | 1.02° | 0.65° |
| Arm swing rms while holding | 6.4° | 5.8° | 4.9° |
| Largest pendulum angle after settling | 2.7° | 4.3° | 3.6° |
| Largest arm angle during the hold | 27° | 21° | 19° |
| Peak voltage in the first 5 s | 8.3 V | 8.5 V | 9.4 V |
| Voltage rms while holding | 5.8 V | 5.5 V | 5.4 V |
| Longest hold | 52.1 s | 54.3 s | 30.7 s |
| Falls | 0 | 0 | 0 |

![Hardware runs](figures/2_hardware_runs_19_Dec_2026.png)

## 6. Simulation against hardware

| Median, after the swing-up | LQR simulation | LQR hardware | PP simulation | PP hardware | PID simulation | PID hardware |
|---|---|---|---|---|---|---|
| Settling time to ±3° after the controller takes over | 0.44 s | 0.44 s | 0.24 s | 0.35 s | 0.19 s | 0.37 s |
| Overshoot | 3.0° | 3.8° | 3.0° | 3.6° | 1.8° | 2.2° |
| Pendulum rms while holding | 0.14° | 0.76° | 0.15° | 0.95° | 0.16° | 0.74° |
| Arm swing rms while holding | 0.8° | 4.9° | 0.7° | 4.6° | 0.8° | 4.9° |
| Voltage rms while holding | 5.3 V | 5.5 V | 5.2 V | 5.5 V | 5.0 V | 5.5 V |
| Time from Go to the first catch | 5.5 s | 8.3 s | 5.5 s | 11.9 s | 5.5 s | 20.4 s |

- They agree on the main result: every run caught the pendulum, and settling takes less than 1 second.
- The simulation holds more calmly. Its controllers add 5.8 V (LQR, PID) or 5.9 V (PP), which cancels the simulated dead band of 5.7 V almost exactly. The ESP32 adds 5.2 V, and the real dead band changes with friction, so the real arm rocks about 6 times more.
- These simulation runs are from 20 Dec 2026, after the simulation offset was changed from 5.2 V. The hardware runs and the ESP32 program are unchanged.
- The hardware pendulum sits about 0.3° to 0.7° to one side on average; in the simulation this is almost zero.

## 7. What the words mean

- **Settling time to ±3°:** time from takeover until the pendulum stays inside ±3° for at least 1 second. This is the main number. Later small bumps can still touch or pass 3° (see "largest pendulum angle after settling": up to 4.3° on the hardware); the pendulum did not fall there.
- **Settling time to ±2°:** time until it stays inside ±2° for the rest of the first 5 seconds. "> 4.5 s" means the normal rocking touched 2° again near the end.
- **Go to settled:** time from pressing Go until the ±3° settling is reached.
- **Rise time:** first time the pendulum reaches 10 % of its takeover angle.
- **Overshoot:** how far it passes to the other side of upright. In % it looks large when the takeover angle is small, so the degrees are easier to compare.
- **rms, mean, voltage rms:** from 2 s after takeover to the end of the hold.

## 8. Files

| File | What it is |
|---|---|
| `Controller_Specs_Results.xlsx` | All tables, and every run on its own row |
| `data/specs_1_simulation_alone.csv`, `specs_2_...`, `specs_3_...` | Every run, all specs |
| `data/runs_simulation_*.mat` | Recorded simulation signals |
| `figures/` | The two figures |
| `make_controller_specs.m` | Makes the CSV files and figures again from the recordings (under a minute) |
| `make_specs_workbook.py` | Makes this page and the Excel file from the CSV files and figures |

Hardware recordings are in `../Rig/results/hw_session/`: LQR `sl_lqi_r1`, `sl_lqi_r2`, `onefile_lqr_r1`; PP `sl_pp2b_r1`, `onefile_pp_r1`; PID `sl_pid_r2`, `onefile_pid_r1`.
The files named `lqi` are the LQR runs with the arm integral; only the old file name is different.
