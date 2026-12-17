# Hybrid v3: fast swing-up + clean LQR balance (best run so far)

Saved 16 Dec 2026. The firmware of rig test g25 (`test_g25_best_run.log` in this folder,
original `tools/logs/run_20261216_005617_g.log`):

```
00:56:19.442 >> CAPTURE t=1.79s th1=-11.7 dth1=3.53 th0=1.0 dth0=0.10
  stretch 1: balanced 58.4 s | after 1 s: pend rms 0.61 max 2.1 deg, arm rms 3.9 max 9.9 deg | ended: s (still balancing)
```
From hanging still: caught on the first try after 1.8 s, balanced 58.4 s until stopped with `s`, no E-stop.
One run so far; more runs are listed in TUNING_LOG.md as they are done.

Start: pendulum hanging still, arm centered, motor power on, `z`, then `g`. Stop: `s`.

## Changes from hybrid v2
| # | Change | Why (rig logs) |
|---|---|---|
| 7 | CAPTURE_ARM_DEG 40 -> 25 | re-catches with the arm at 37-39 deg always failed |
| 8 | capture needs energy E > +0.01 (CAPTURE_E_MIN) | slow arrivals (< 3.5 rad/s at 17 deg) held only 2 of 8 |
| 10 | swing-up energy uses SWING_W0SQ_KE 96 (not 107.6) for the speed term | driven swings behave like w0sq ~83; 107.6 overshot, 86 undershot |
| 11 | CAPTURE_ANGLE_DEG 18 -> 12 | all lost catches started at the 17-18 deg edge |
| 12 | energy-removing stroke at least 0.25 when E > target + 0.03 | smaller strokes (~5 V) were inside the 5.7 V motor dead band, so extra energy was never removed |

## Two controllers and their boundaries
| Controller | Active when | Leaves when |
|---|---|---|
| Swing-up (energy law) | outside the capture region | |th1| < 12 deg, |th1 + dth1/w0| < 0.25, |th0| < 25 deg, |dth0| < 8, E > +0.01 -> STABILIZE |
| LQR K = [-1.5, -1.2, 22, 2.2] + 5.5 V dead-band compensation + 20 ms pendulum predictor | inside | |th1| > 35 deg or |th0| > 50 deg -> back to SWINGUP |

Safety (unchanged): 75 deg arm brake, 85 deg cutoff (E-stop), E-stop pin GPIO23.

## Flash (motor power OFF), from this folder
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
