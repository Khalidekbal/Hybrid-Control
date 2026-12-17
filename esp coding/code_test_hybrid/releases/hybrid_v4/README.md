# hybrid_v4 — saved 16 Dec 2026, 01:51 (user: "save this one, this is the best one")

Hybrid v3 plus three changes, made after the coupler re-tightening changed the motor response
(break-away voltage 5.76 V -> 5.43 V, arm moves ~3.5x more per volt near the dead band).

| Change | Setting | Why (rig logs) |
|---|---|---|
| 16 | `CAPTURE_E_MAX` 10 -> 0.045 | Every catch arriving with E >= 0.050 (|dth1| >= 3.9 rad/s at 11-12 deg) was lost within 2 s, 7 of 7. Fast passes are now skipped. |
| 17 | `STAB_DEADBAND_V` 5.5 -> 5.2 | Keeps the compensation ~0.25 V under the new break-away voltage. Wobble 3.5 -> 2.0 deg rms (g37 -> g38). 5.0 lost catches (g31, g39). |
| 19 | `SWING_STROKE_MIN` 0.08 -> 0.35 | Arm strokes under ~13 deg lose energy per half swing, so swings stalled 20-40 deg short. 0.50 whirled over the top (g42). |

Unchanged: LQR K = {-1.5, -1.2, 22, 2.2}, 20 ms predictor, capture 12 deg / arm 25 deg / E > 0.01,
fallback 35 deg / 50 deg, and all safety: 75 deg brake, 85 deg cutoff, E-stop.

## Rig results with this firmware
| Run | Log | Caught at | Held |
|---|---|---|---|
| g41 | run_20261216_014602_g.log | 5.2 s | 22.8 s (then 2 more catches, last held to stop) |
| **g43** | test_g43_best_run.log | **7.6 s, first try** | **52.6 s until stopped, no E-stop** |

g43 after the catch: pendulum rms per 5 s 2.1, 0.7, 0.4, then 0.0 for ~17 s (11.7-28.6 s: pendulum reading
frozen at 0.0-0.1 deg, arm still at 12.5 deg, u a steady 5.5 V), then 1.4, 1.0, 0.7, 0.5.
During the quiet stretch the motor held a steady 5.5 V without moving (stalled just at break-away).
Only 2 runs so far: the rig varies a lot from run to run tonight.

## Flash
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
