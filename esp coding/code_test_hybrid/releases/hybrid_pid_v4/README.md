# hybrid_pid_v4 — saved 16 Dec 2026, 11:27 (PID, changes 22-26; user: "save this one")

**Best run: h2** (`test_h2_best_run.log`): caught at 8.2 s on the first try, held 52.0 s until stopped,
pendulum rms 0.76 deg, arm mean +0.15 deg (rms 3.9), settle 0.90 s, no growing wobble.

= hybrid_pid_v3 with **KP_PEN 26 -> 28** (change 26). Press `3` after every reset (after `z`) and check
`Stabilizer: PID (arm PID + pend PD) KP_ARM -1.20 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 28.00 KD_PEN 2.20`.
Linear firmware loop: wobble-mode zeta 0.64 -> 0.72 (1.09 Hz), unstable corners 33/243, all at 25 ms lag; motor gain
+/-25% stable. Rig simulator (simulation only): 20/22/23 rigs holding at 15/20/25 ms (v3 22/21/23).

## Rig results, this firmware (g 60 s, 16 Dec 2026)
| Run | Log | First catch | Held | After 2 s |
|---|---|---|---|---|
| h1 | test_h1_run.log | 22.2 s | 37.9 s until stopped | pend rms 0.79, arm mean +0.28 rms 3.35, wobble 1.73 Hz, no growth |
| **h2 (best)** | test_h2_best_run.log | 8.2 s | 52.0 s until stopped | pend rms 0.76, arm mean +0.15 rms 3.88, no growth |
| h3 | test_h3_run.log | 8.1 s | 52.0 s until stopped | pend rms 0.74, arm mean +0.13 rms 3.74, no growth |

3/3 first catches held to the stop, no growing wobble. About equal to v3 (f1-f3: pend rms 0.71 / 0.85 / 0.85, arm rms 2.8 / 3.5 / 3.5): v4 slightly more consistent pendulum rms, v3 slightly lower arm rms.

---
Notes below are from hybrid_pid_v3.

# hybrid_pid_v3 — saved 16 Dec 2026, 11:16 (PID, changes 22 + 23 + 24 + 25; user: "save this one too")

**Best run: f1** (`test_f1_best_run.log`): caught at 1.9 s on the first try, held 58.7 s until stopped,
pendulum rms 0.71 deg, arm mean +0.18 deg (rms 2.8), settle 0.73 s, no growing wobble; from ~44 s the arm stayed
at ~0 deg with the pendulum resting upright (motor at break-away).

= hybrid_pid_v2 with **KP_PEN 24 -> 26** (change 25). Press `3` after every reset (after `z`) and check
`Stabilizer: PID (arm PID + pend PD) KP_ARM -1.20 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 26.00 KD_PEN 2.20`.
Linear firmware loop: wobble-mode zeta 0.56 -> 0.64 (1.24 Hz), unstable corners 31/243, all at 25 ms lag; motor gain
+/-25% stable. Rig simulator (simulation only): 22/21/23 rigs holding at 15/20/25 ms (v2 22/21/23).
## Rig results, this firmware (g 60 s, 16 Dec 2026, 11:14-11:19)
| Run | Log | First catch | Held | After 2 s |
|---|---|---|---|---|
| **f1 (best)** | test_f1_best_run.log | 1.9 s | 58.7 s until stopped | pend rms 0.71, arm mean +0.18 rms 2.8, no growth |
| f2 | test_f2_run.log | 25.1 s (slow swing-up) | 35.0 s until stopped | pend rms 0.85, arm mean +0.39 rms 3.5, no growth |
| f3 | test_f3_run.log | 8.2 s | 52.0 s until stopped | pend rms 0.85, arm mean +0.26 rms 3.5, no growth |

3/3 first catches held to the stop, no growing wobble. Same morning: v2 (KP_PEN 24) pend rms 1.56 / 0.98 / 0.80,
D (KP_PEN 22) 1.91 / 1.18 / 3.84 (d3 lost after 35 s).

---
Notes below are from hybrid_pid_v2.

# hybrid_pid_v2 — saved 16 Dec 2026, 11:12 (PID, changes 22 + 23 + 24)

**Best run: e3** (`test_e3_best_run.log`): caught at 3.2 s on the first try, held 57.2 s until stopped,
pendulum rms 0.80 deg, arm mean -0.03 deg (rms 3.4), settle 0.76 s, no growing wobble.

= hybrid_pid_v1 (setting D) with **KP_PEN 22 -> 24** (change 24). Press `3` after every reset (after `z`) and check
`Stabilizer: PID (arm PID + pend PD) KP_ARM -1.20 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 24.00 KD_PEN 2.20`.

Why change 24: the remaining 1.2-1.5 Hz wobble of D grew slowly in every hold. Single-gain steps from D on the
linear firmware loop: KP_PEN 24 gave the most damping of that mode (zeta 0.48 -> 0.56 at 1.38 Hz; cost: unstable
corners 24 -> 30/243, all at 25 ms lag). Rig simulator (simulation only): 22/21/23 rigs holding at 15/20/25 ms (D 21/21/22).

## Rig results, this firmware (g 60 s, 16 Dec 2026, 11:07-11:11)
| Run | Log | First catch | Held | After 2 s |
|---|---|---|---|---|
| e1 | test_e1_run.log | 9.1 s | 51.5 s until stopped | pend rms 1.56, arm mean +0.32 rms 6.4, slow growth then levelled |
| e2 | test_e2_run.log | 13.3 s | 47.0 s until stopped | pend rms 0.98, arm mean +0.11 rms 3.8, no growth |
| **e3 (best)** | test_e3_best_run.log | 3.2 s | 57.2 s until stopped | pend rms 0.80, arm mean -0.03 rms 3.4, no growth; motor stalled at break-away the last ~8 s (arm -0.7 deg, u 5.3-5.6 V, pendulum resting upright) |

Same morning, setting D (hybrid_pid_v1): d1 50.5 s, d2 51.0 s (to stop), d3 lost after 35.4 s; pend rms 1.91 / 1.18 / 3.84.

---
Notes below are from hybrid_pid_v1 (setting D); the control law and design reasoning are unchanged except KP_PEN.

# hybrid_pid_v1 — saved 16 Dec 2026, 11:04 (PID setting D, changes 22 + 23)

**Best run: d2** (`test_d2_best_run.log`): caught at 9.2 s on the first try, held 51.0 s until stopped,
pendulum rms 1.18 deg, arm mean +0.32 deg (rms 5.6), settle 0.87 s.

Same binary as hybrid_pp_v1 for keys 1 (LQR = hybrid_v4) and 2 (pole placement PP v1), plus a working
PID on key 3. **The board starts in LQR: press `3` after every reset (after `z`)** and check the reply
`Stabilizer: PID (arm PID + pend PD) KP_ARM -1.20 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 22.00 KD_PEN 2.20`;
the capture line then says "(PID)".

## Control law (key 3)
After the 20 ms pendulum predictor (same as LQR/PP):
```
xi += th0*dt               (clamped to +/-1.0 rad*s; not updated while saturated or in the arm soft-limit zone;
                            reset at capture, on b, and on a mode change)
u  = -(KP_ARM*th0 + KD_ARM*dth0 + KP_PEN*th1 + KD_PEN*dth1 + KI_ARM*xi)
   KP_PEN 22, KD_PEN 2.2 (pendulum PD)   KP_ARM -1.2, KD_ARM -1.2, KI_ARM -0.6 (arm PID)
```
then the 5.2 V dead-band compensation, the arm soft limit, and the safety layer (75 deg brake,
85 deg cutoff, E-stop), all unchanged.

## Design notes (for the report)
- **Sign fix.** The old PID code was the LQR law with every sign reversed: on the linear model, a 4-state pole at
  +60 rad/s. The law now has the same sign convention as the LQR and pole placement.
- **Why the integral is on the arm, not the pendulum.** On a Furuta pendulum the quantity
  dth1 + bp*th1 - w0^2*int(th1) - Kp*dth0 is constant for any motor input, so the 5-state model with
  int(th1) has controllability rank 4: that integral cannot be moved by the controller. Its only steady
  effect is an arm offset (KI 10: about +10 deg after a typical catch), and with a pendulum zero error it ramps
  to its clamp. The integral of the arm angle is controllable (rank 5). It removes the arm offset that a
  pendulum zero error b causes through the P gains (KP_PEN*b/|KP_ARM|, e.g. 0.3 deg -> +4..5 deg of arm).
  Rig: arm mean -0.05 / +0.32 / +0.68 deg in d1-d3 (PP v1 p1-p3: +3.1..+8.3 deg).
- **Gains.** Successive loop closure: the pendulum PD alone leaves an unstable real pole (+1.6 rad/s) and
  a pole at 0, the arm walking away, so an arm loop with negative gains is required. P/D gains start from
  the rig-tuned LQR v4 values; KI_ARM -0.6 moves the slowest pole from 0 to -0.65 rad/s (real, ~1.5 s) without
  changing the 1.5 Hz loop mode; KP_ARM was then lowered -1.5 -> -1.2 because the integral now centers the arm
  (linear full-loop damping of the 1.5 Hz mode 0.45 -> 0.48). Linear check of the full firmware loop
  (15/20/25 ms lag, filter, predictor, integrator; Bu/a +/-25%, coupling +/-15%, w0sq +/-5%): stable for
  motor gain +/-25%; unstable only at 25 ms lag corners (24/243, the same as the LQR). `pid_design.py`,
  `pid_scan.py`, `pid_arm_scan.py` (need `pp_design.py` beside them). These are model results, not hardware.
- Rig simulator (simulation only, 30 rigs, holding >= 10 s at 15/20/25 ms): this setting 21/21/22, LQR v4 21/21/24.

## Rig results (all g 60 s, 16 Dec 2026)
| Run | Log | First catch | Holds | After 2 s |
|---|---|---|---|---|
| d1 | test_d1_run.log | 9.7 s, held | 50.5 s until stopped | pend rms 1.91, arm mean -0.05 rms 7.4, wobble 1.44 Hz, slow growth |
| **d2 (best)** | test_d2_best_run.log | 9.2 s, held | 51.0 s until stopped | pend rms 1.18, arm mean +0.32 rms 5.6, 1.22 Hz, slow growth after 40 s |
| d3 | test_d3_run.log | 3.2 s, held | 35.4 s (lost at arm 50 deg), re-caught at 49.5 s, held 10.9 s until stopped | stretch 1 pend rms 3.84, growing |

Earlier PID setting A (KP_ARM -1.5), same session: holds 3.0, 1.4, 25.5, 23.9 s (q2-q4); q1 (02:20) 35.5 s.
Open issue: a 1.2-1.5 Hz arm+pendulum wobble that grows slowly in every hold (also seen with LQR/PP on some days).
LQR/PP were not run on the same day as d1-d3 (user: PID only), so cross-controller comparisons are across days.

## Flash
```
python -m esptool --chip esp32 -p COM5 -b 460800 --before default_reset --after hard_reset write_flash --flash_mode dio --flash_size 2MB --flash_freq 40m 0x1000 bootloader.bin 0x8000 partition-table.bin 0x10000 code_test_hybrid.bin
```
Or copy `main.c` to `main/main.c` and `idf.py build` / `idf.py -p COM5 flash`.
