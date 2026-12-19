# PP v2 (pole placement with arm integral) — Simulink build for the ESP32, 17 Dec 2026

This is the current build on the board.
- **Key 2 "PP"**: PP v2 (this release).
- **Key 1 "LQR"**: LQR v2, see `../LQR_v2_20261217`.
- **Key 3 "PID"**: unchanged.

Swing-up and all safety limits are unchanged: 85° cutoff, 75° brake, 50° fallback, E-stop.

## Design (`source/design_pp.m`)

Discrete pole placement (`place`, Ts = 5 ms, z = exp(s·Ts)). The model is the same as for the LQR, with state [th0, dth0, th1, dth1, ∫th0].

The poles of the main.c PP are −25.2 ± 12.21i, −7.991 and −2.102 (damping ratio 0.9). This release keeps them and adds an integral pole at −0.5:

| Version | Poles (1/s) | K | Ki |
|---|---|---|---|
| **v2 (this release)** | −25.2 ± 12.21i, −7.991, −2.102, **−0.5** | [−1.887 −1.278 27.524 2.527] | −0.706 |
| main.c PP (v1) | −25.2 ± 12.21i, −7.991, −2.102 | [−1.414 −1.201 26.334 2.408] | none |
| Rejected "damped" version | −7.991 moved to −12 | [−2.761 −1.666 32.284 3.144] | −1.050 |

The control law is u = −(K·x + Ki·∫th0). The integral uses the PID's limit and conditional integration.

On the rig, the damped version lost both catches within 0.5 s. Its voltage flipped between ±12 V after each catch (`runs/pp_v2_damped_failed_run.mat`). The higher pendulum gains turn the noisy pendulum-speed reading at the catch into full-voltage switching.

## Results

| Run | Type | Catch | Hold | Pendulum rms | Arm mean | Arm rms |
|---|---|---|---|---|---|---|
| sl_pp_r1, main.c gains | RIG | 18.06 s | 42.5 s | 0.66° | +1.0° | 5.7° |
| damped version | RIG | 3.49 s, 16.69 s | both lost < 0.5 s | – | – | – |
| **v2 (`runs/pp_v2_best_run_r1.mat`)** | **RIG** | **17.71 s, first try** | **≥ 15.1 s\*** | **0.87°** | **+1.5°** | **3.8°** |

The first 1 s of each hold is excluded.

\* The logged data ends at 32.8 s. The external-mode link dropped at 43 s while the board was still balancing.

The simulation study (`runs/pp_v2_sim_study.csv`) is SIMULATION only. With a 1° imbalance, v2 holds the arm mean at −0.5°; the main.c PP sits at −22.4° and falls once.

**Open items:**
- This is one partial rig run.
- The link drops are not yet fixed (see MATLAB_LOG M1.25).

## Restore

- The binaries are in `build/` (`furuta_esp32.bin` sha256 starts with 9e5224cac003cca5). This build contains LQR v2 and PP v2.
- Or rebuild from `source/` with `rig_startup` and then `hw_session`.
