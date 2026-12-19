# LQR v2 (LQR with arm integral) — Simulink build for the ESP32, 17 Dec 2026

Controller key 1 ("LQR") in the Simulink/Arduino build `furuta_esp32`.
Swing-up, PP (key 2) and PID (key 3) are unchanged.
All safety limits are unchanged: 85° cutoff, 75° brake, 50° fallback, E-stop.

## Design (`source/design_lqr.m`)

Discrete LQR (`dlqr`, Ts = 5 ms) on the fitted rig model:
- ddth0 = −19.9·dth0 + 78.3·u
- ddth1 = 107.6·th1 − 0.2·dth1 + 0.70·ddth0

State: [th0, dth0, th1, dth1, ∫th0].
Weights: Q = diag(2.887, 0.8, 0, 0, 0.5), R = 1.

The result, u = −(K·x + Ki·∫th0):

| Version | K | Ki |
|---|---|---|
| v2 (this release) | [−1.823 −1.396 33.038 3.154] | −0.586 |
| main.c LQR (v1) | [−1.5 −1.2 22.0 2.2] | none (≈ Q diag(2.9, 0.2, 0, 0), R 1) |

The integral uses the PID's limit and conditional integration.

**Why the change:** with no integral, a 1° pendulum zero error left the arm about 15° off centre. On the rig that was +6° to +30°, which pushed the arm into the 50° fallback. More weight on arm speed adds damping.

## Results

The first 1 s of each hold is excluded.

| Run | Type | Catch | Hold | Pendulum rms | Arm mean | Arm rms |
|---|---|---|---|---|---|---|
| sl_lqr_r2, old gains | RIG | 35.8 s | 24.3 s | 1.40° | +6.3° | 8.5° |
| run 1 (`runs/lqr_v2_run_r1.mat`) | RIG | 35.0 s* | 25.4 s to stop | 0.62° | +0.7° | 5.1° |
| **run 2 (`runs/lqr_v2_best_run_r2.mat`)** | **RIG** | **1.84 s** | **57.9 s to stop** | **0.89°** | **+0.6°** | **4.4°** |

\* In run 1 an earlier catch at 30.6 s was lost after 0.4 s at the 50° fallback.

The simulation study (`runs/lqr_v2_sim_study.csv`) is SIMULATION only. With a 1° imbalance, the arm mean is −4.5° for v2 against −17.6° for v1.

## Restore this build

- Normal way: open the Rig folder in MATLAB, run `rig_startup` and then `hw_session` (or the dashboard's Connect after a build). `source/` holds the params and controller files of this build.
- The binaries are in `build/` (`furuta_esp32.bin` sha256 starts with 6218dd17d5bb40c2).
- The ESP-IDF firmware can still be restored from `esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW`.
