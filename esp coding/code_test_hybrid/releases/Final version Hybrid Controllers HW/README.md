# Final version Hybrid Controllers HW — saved 16 Dec 2026, 14:30

Furuta pendulum, ESP32 (COM5) + L298N, ESP-IDF v5.3.2. One binary, three stabilizers, shared swing-up,
capture, fallback and safety. This is the firmware that was on the board for runs s11, l1, pp1, pp2, l2 and s12
(`code_test_hybrid.bin` sha256 B396017D...8A87, built from `main.c` here).

## Flash
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```

## Use
After every reset or flash: arm centered by hand, pendulum hanging DOWN and still -> `z` (tools/zero_when_still.py 30)
-> `h` once (100 Hz log; it toggles, check "ON") -> controller key, check the reply -> `g` (full hybrid), `s` stop.
The board starts in LQR after every reset.

| Key | Stabilizer | Gains on [th0, dth0, th1, dth1] | Reply to check |
|---|---|---|---|
| `1` | LQR (= hybrid_v4) | K = [-1.5, -1.2, 22, 2.2] | `Stabilizer: LQR` |
| `2` | Pole placement (= hybrid_pp_v1) | K = [-1.414, -1.201, 26.334, 2.408] | `Stabilizer: POLE_PLACEMENT` |
| `3` | PID (= hybrid_pid_v4): pendulum PD + arm PID | KP_ARM -1.2, KD_ARM -1.2, KI_ARM -0.6, KP_PEN 28, KD_PEN 2.2 | `Stabilizer: PID (arm PID + pend PD) ... KP_PEN 28.00 KD_PEN 2.20` |

All three: 20 ms pendulum predictor, 5.5 V dead-band compensation. Safety unchanged: 75 deg arm brake, 85 deg cutoff, E-stop pin.
Capture: |th1| < 12 deg, |th1 + dth1/w0| < 0.25, |th0| < 25 deg, |dth0| < 8, 0.01 < E < 0.045. Fallback to swing-up: |th1| > 35 deg or |th0| > 50 deg.

## What is new vs hybrid_pid_v4: the swing-up law (session 6, TUNING_LOG.md changes 27-32)
- **Change 27, energy feedback from turning points.** The running energy estimate (filtered dth1) swung -0.6..+0.3
  inside one half swing on the rig while the true energy was -0.01..-0.2, so the stroke flipped between pumping and
  removal and the swing stalled 7-40 deg short. Now E = cos(th1) - 1 at each turning point (exact, no velocity),
  held for the next half swing; a pass over the top sets E = 0.5 dth1^2 / w0sq.
  Pumping stroke = 0.35 + pumpScale * K_TP * E_err (the old law sat on the 0.35 floor near the top: no proportional action).
- Change 28: K_TP 2.0 -> 1.0 (2.0 locked the rig into a pump / over-the-top cycle, s1: no catch in 60 s).
- Change 29: largest removal stroke SWING_STROKE_OVER 0.45 -> 0.30.
- Change 30: smallest removal stroke SWING_STROKE_OVER_MIN 0.25 -> 0.10.
- Change 31: capture cap CAPTURE_E_MAX 0.045 -> 0.07; **change 32 reverted it** (s10: the one fast catch, E 0.069,
  held but took 7.7 s to settle with the arm at +30 deg).
- `SWING_TP_E 0` at compile time restores the old v4 swing-up law (checked identical in the simulator).

Measured rig energy map of the new law (dE per half swing): pumping breaks even at a stroke of ~0.41 and adds ~2.8 E per
stroke unit above that; the scatter (sd ~0.15-0.2 in E) is much wider than the capture window (0.035 wide), so most
remaining swing-up time is the pendulum alternating between over-the-top passes and turning points 30-40 deg short.

## Rig results, 16 Dec 2026 (g 60 s, all first catches held until `s`, no E-stop)
Settle = |th1| < 3 deg and |th0| < 15 deg for 1 s. Pend rms / arm mean are after the first 2 s of the hold.

| Run | Stabilizer | Swing-up firmware | First catch | Held | Settle | Pend rms | Arm mean | Notes |
|---|---|---|---|---|---|---|---|---|
| s2 | PID | change 28 | 13.4 s | 46.8 s | 0.59 s | 0.78 | +0.02 | |
| s3 | PID | change 28 | 9.6 s | 50.7 s | 0.59 s | 0.71 | -0.10 | |
| s4 | PID | change 29 | 5.5 s | 54.6 s | 0.59 s | **0.65** | -0.01 | `PID_s4_best_rms_change29_firmware.log` |
| s5 | PID | change 29 | 23.0 s | 37.2 s | 0.60 s | 0.63 | -0.21 | |
| s6 | PID | change 30 | 17.2 s | 43.2 s | 0.81 s | 0.75 | +0.21 | |
| s7 | PID | change 30 | **1.87 s** | 58.5 s | 0.58 s | 0.70 | +0.06 | |
| s8 | PID | change 31 | 5.64 s | 54.6 s | 0.68 s | 0.64 | -0.08 | |
| s9 | PID | change 31 | 7.88 s | 52.4 s | 0.15 s | 0.68 | +0.10 | |
| s10 | PID | change 31 | 23.3 s | 36.8 s | 7.73 s | 1.04 | +0.98 | fast catch E 0.069 |
| s11 | PID | **final** | 13.45 s | 46.8 s | 2.4 s | 1.24 | +0.62 | rough first 20 s |
| l1 | LQR | **final** | 14.0 s | 46.2 s | 1.5 s | 0.95 | **+8.2** | `LQR_l1_best_final_firmware.log` |
| pp1 | PP | **final** | 2.74 s | 57.4 s | 0.24 s | **0.63** | **+4.1** | `PP_pp1_best_final_firmware.log` |
| pp2 | PP | **final** | 8.25 s | 52.1 s | 0.18 s | 0.62 | **+13.3** | motor stalled 5.6 V, last 21 s |
| l2 | LQR | **final** | 6.33 s | 54.0 s | 6.9 s* | (0.10, stall) | **+12.4** | motor stalled 5.5 V, last 44 s; arm probably not re-centered before z |
| s12 | PID | **final** | 3.70 s | 56.5 s | 1.97 s | 0.90 | -0.09 | arm to +48 deg right after the catch; arm probably not re-centered before z. `PID_s12_final_firmware.log` |

s1 (change 27, K_TP 2.0): no catch in 60 s. All logs: `run_logs/`.
\* l2 "settle" is set by its arm offset (rule |th0| < 15 deg).

## Honest summary
- **Swing-up**: new law, 10 PID runs on changes 28-32: first catch 1.87-23.3 s (median ~11.5 s). Old v4 law with PID
  the same morning: 1.9-25.1 s (median 8.2 s). **Not shown to be faster**; the gain is that it no longer stalls short of
  the top for long stretches and had no run without a catch after change 28.
- **PID** keeps the arm centered (arm mean -0.21..+0.98 deg) thanks to the arm integral; pendulum rms 0.63-0.78 in most holds.
- **PP** gave the quickest settles (0.18-0.24 s) and pendulum rms 0.62-0.63, but the arm sits +4..+13 deg off zero.
- **LQR** held both catches; arm +8..+12 deg off zero.
- LQR/PP: once the pendulum rests upright on bearing friction, the 5.5 V dead-band compensation can hold a stalled
  motor at break-away for tens of seconds (pp2, l2). Harmless so far; it warms the motor.
- Not a fair same-day 3x3 comparison yet: LQR and PP have 2 runs each and PID 2 runs (s11, s12) on the exact final binary,
  and two runs (l2, s12) probably started with the arm not re-centered.
- Open: arm integral for LQR/PP (5-state designs), the motor stall at break-away, swing-up scatter near the top.
