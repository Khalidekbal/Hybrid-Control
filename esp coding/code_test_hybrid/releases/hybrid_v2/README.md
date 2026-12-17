# Hybrid v2: automatic swing-up + LQR balance (first catch holds)

Saved 15 Dec 2026. Same as hybrid v1 except one gain: the arm-velocity gain K1 is -1.2 (was -0.8),
which damps the arm during the catch.

Rig results (no hand on the pendulum, each run stopped with `s` while still balancing):

| Run | Log (tools/logs/) | First catch | Held | Pendulum rms (max) | Arm rms (max) | E-stop |
|---|---|---|---|---|---|---|
| g9  | run_20261215_234424_g.log | 16.1 s, held | 24.2 s | 0.70 (3.6) | 4.2 (14.4) | no |
| g10 | run_20261215_234549_g.log | 4.1 s, held  | 36.1 s | 0.96 (5.0) | 5.8 (13.7) | no |
| g11 | run_20261215_234708_g.log | 13.5 s, held | 26.6 s | 1.04 (4.6) | 6.1 (17.8) | no |

Hybrid v1 for comparison: first catch held in 1 of 5 runs, pendulum rms ~1.5 deg, arm rms 11-12 deg (max 22-27).

Start: pendulum hanging still, arm centered, motor power on, `z`, then `g`. Stop: `s`.

## Two controllers and their boundaries
| Controller | Active when | Leaves when |
|---|---|---|
| Swing-up (energy law, as swing-up v2) | outside the capture region | |th1| < 18 deg, |th1 + dth1/w0| < 0.25, |th0| < 40 deg, |dth0| < 8 -> STABILIZE |
| LQR K = [-1.5, -1.2, 22, 2.2] + 5.5 V dead-band compensation + 20 ms pendulum predictor | inside | |th1| > 35 deg or |th0| > 50 deg -> back to SWINGUP |

Safety (unchanged): 75 deg arm brake, 85 deg cutoff (E-stop), E-stop pin GPIO23.

The predictor compensates the ~20 ms by which the pendulum lags the motor-shaft encoder (gearbox backlash, 2-3 deg).

## Flash (motor power OFF), from this folder
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
