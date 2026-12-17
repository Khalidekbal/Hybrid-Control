# hybrid_pp_v1 — saved 16 Dec 2026, 02:05 (user: "save this one because it was good")

**Best run: p3** (`test_p3_best_run.log`, user 02:08: "save the p3 as its best"): caught at 3.2 s on the first try, held 57.0 s until stopped, pendulum rms 0.68 deg.

hybrid_v4 with designed pole-placement gains (change 21). **Press `2` after every reset (after `z`)**:
the board starts in LQR (key `1`, = hybrid_v4 unchanged). Check the reply "Stabilizer: POLE_PLACEMENT".

`K_PP = {-1.414, -1.201, 26.334, 2.408}` on [th0, dth0, th1, dth1] (V/rad), by Ackermann on the
rig-fit model at 5 ms (`pp_design.py`, copy of sim_test/pp_design.py). Closed-loop poles (4-state model):
- pendulum pair wn 28 rad/s, zeta 0.9 (s = -25.2 +/- 12.2j): 2.7x the unstable open-loop pole (+10.3 rad/s), well damped;
- real pole -8 rad/s;
- arm pole -2.1 rad/s, the same slow arm return as the LQR.
Linear check of the full firmware loop (20 ms lag, velocity filter, predictor): dominant mode 1.20 Hz, zeta 0.56
(LQR: 1.53 Hz, zeta 0.45); stable for motor gain +/-25%. These are model results, not hardware results.

Everything else = hybrid_v4: 20 ms predictor, dead-band compensation 5.2 V, capture 12 deg / arm 25 deg /
0.01 < E < 0.045, fallback 35 deg / 50 deg, safety 75 deg brake, 85 deg cutoff, E-stop.

## Rig results with this firmware (pole placement)
| Run | Log | Caught at | Held | After 2 s |
|---|---|---|---|---|
| p1 | test_p1_run.log (run_20261216_020229_g.log) | 20.7 s, first try (dth1 -2.78) | 39.5 s until stopped | pend rms 0.75, arm rms 7.05 (mean +4.7), wobble 0.83 Hz, no growth, settle 0.45 s |
| p2 | tools/logs/run_20261216_020428_g.log | 20.65 s, first try (dth1 -3.45) | 39.5 s until stopped | pend rms 1.00, arm rms 6.08 (mean +3.1), wobble 1.01 Hz, no growth, settle 5.3 s |
| **p3 (best)** | test_p3_best_run.log (run_20261216_020553_g.log) | 3.2 s, first try (dth1 -3.06) | 57.0 s until stopped | pend rms 0.68, arm rms 9.06 (mean +8.3), wobble 1.51 Hz, no growth, settle 0.79 s; motor stalled at break-away for the last 7.6 s (arm fixed at 13.2 deg, pendulum resting upright), as in g43 |

3/3 first catches held to the stop. Same binary for p1-p3 (saved after p1).

## Flash
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
