# Hybrid v1: automatic swing-up + LQR balance (first hardware success)

Saved 15 Dec 2026 from the firmware that, on the rig with no hand on the pendulum, swung up
(`>> CAPTURE t=6.97s th1=17.4 dth1=-4.00 th0=2.2`) and balanced in STABILIZE for 35.4 s until stopped
with `s` (log `tools/logs/run_20261215_211509_g.log`). After the first second: pendulum rms 1.5 deg
(max 4.2), arm rms 11.4 deg (max 23.1).

Start: pendulum hanging still, arm centered, motor power on, `z`, then `g`. Stop: `s`.

## Two controllers and their boundaries
| Controller | Active when | Leaves when |
|---|---|---|
| Swing-up (energy law, as swing-up v2) | outside the capture region | |th1| < 18 deg, |th1 + dth1/w0| < 0.25, |th0| < 40 deg, |dth0| < 8 -> STABILIZE |
| LQR K = [-1.5, -0.8, 22, 2.2] + 5.5 V dead-band compensation + 20 ms pendulum predictor | inside | |th1| > 35 deg or |th0| > 50 deg -> back to SWINGUP |
Safety (unchanged): 75 deg arm brake, 85 deg cutoff (E-stop), E-stop pin GPIO23.

The predictor compensates the ~20 ms by which the pendulum lags the motor-shaft encoder (gearbox backlash, 2-3 deg).

## Flash (motor power OFF), from this folder
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
