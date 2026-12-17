# Swing-up v2 (passed acceptance: 9/9 captures, series B)

Saved 15 Dec 2026 from the firmware that captured in run 8
(`>> CAPTURE t=2.32s th1=14.1 dth1=-5.10 th0=1.4 dth0=-0.01 armMax=38`, log `tools/logs/run_20261215_201019_w.log`).
`main.c` here is byte-identical to `main/main.c` at that run; the `.bin` files are the exact build that was flashed.

## Key settings
| Setting | Value |
|---|---|
| PEN_ENC_SIGN | -1 (the fix that made pumping work) |
| MOTOR_SIGN, ARM_ENC_SIGN | +1, +1 |
| PEND_W0SQ_DEFAULT | 107.6 (measured, T = 0.610 s) |
| SWING_ARM_DEG | 45 |
| SWING_LEAD_S | 0.045 |
| SWING_KP / SWING_KD | 50 / 0.95 |
| SWING_REF_TAU | 0.025 s (low-pass on the arm target) |
| SWING_K_E_OVER | 1.0 (was 0.5 in v1) |
| End of [w] run | L298N brake 0.8 s |
| Safety | 75 deg brake, 85 deg cutoff, E-stop GPIO23 HIGH = stop (unchanged) |

Keys: z zero, w swing-up only, h 100 Hz log, t/T test pulse (+/- volts, ]/[ length), e encoder diagnostic, s stop.
Do NOT use g, b or 3 with this version (the LQR gains are not tuned and the PID signs are reversed).

## Flash these binaries directly (motor power OFF)
From this folder, in an ESP-IDF 5.3.2 shell:
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```

## Or rebuild from source
Copy `main.c` over `main/main.c` (and `sdkconfig` over the project's), then `idf.py build` and `idf.py -p COM5 flash`.
