# Push (disturbance) tests, session 7, 16 Dec 2026 (15:23-16:03)

Firmware: Final version Hybrid Controllers HW (main.c change 32, sha256 B396017D...8A87), unchanged.
Measurement only. **The planned 9-run interleaved test (PID, LQR, PP x 3) was not completed**: 5 runs were made and
only **1 push** out of the cued ones was found in the data. The table below is what the logs show.

## Tools (copies here; originals in tools/ and sim_test/)
- `push_run.py` (from tools/): sends `g`, waits for the first capture, beeps: short = get ready (2 s before), long = PUSH,
  at +15/+30/+45 s after the capture, `s` at +60 s. Three low beeps = do not push (not balancing at the ready beep or at
  the cue, or a fall/re-catch in between). Arm-encoder guard: sends `s` if th0 has not changed 0.5 s after `g`.
  Writes `<runlog>.cues.json`. `--dry` = no serial, cues only.
- `push_stats.py LOG` (from sim_test/): per push: direction, kick, peak |th1| / |th0| / |u|, recovery
  (|th1| < 1 deg and |th0 - pre-push arm mean| < 5 deg held 1 s), fall + re-catch (first capture held >= 3 s), E-stop,
  pre-push pend rms / arm mean / |u| / % in band / stall flag. Ignores the first 1 s after any capture.

## Runs (logs in logs/)
| Run | Ctrl | Log | First catch | Pushes found | Falls (cause) | Notes |
|---|---|---|---|---|---|---|
| P1 | PID | run_20261216_152335_g.log | 17.2 s | 0 | 1 unprovoked (+7.3 s into the hold, arm -50) | after the re-catch: 45 s of 20.5 Hz +/-12 V chatter, pend rms 1.7-2.1, arm -35..+36; a tap cannot be separated from it |
| P1b | PID | run_20261216_152632_g.log | 4.7 s | **1** (push 1: dir -, kick 5.4 deg, peak th1 5.7 deg, arm -35 then +50) | after push 1: fell 3.3 s later, re-catch 10.2 s; 1 unprovoked (+11.8 s into the 2nd hold) | holds had arm bursts to +/-25-35 deg before any push |
| L1 | LQR | run_20261216_153750_g.log | 3.0 s | 0 (2 skipped, 1 not found) | 2, both at the 50 deg arm fallback, no push | arm mean **+29.9 deg** (range +20..+47), pend mean +1.25 deg |
| PP1 | PP | run_20261216_154142_g.log | 3.0 s | 0 | 1 (+1.9 s, arm 50.3) | stopped by the user at ~33 s |
| PP1b | PP | run_20261216_160220_g.log | 4.9 s | 0 (1 skipped, 2 not found: max 30 ms dth1 change 0.8-1.1 rad/s) | 2, both at the 50 deg arm fallback, no push | 3rd hold 37 s: pend rms 1.01 (mean +0.69), **arm mean +21.7** (+10..+39), mean u 5.2 V |

## Undisturbed balance today (for context, not a push result)
| Ctrl | Holds | Unprovoked falls | Pend rms | Arm |
|---|---|---|---|---|
| PID (P1, P1b) | 5 | 2 (arm reached 50 deg; a 3rd fell 3.3 s after push 1) | 0.5-2.4 per s; 1.7-2.1 during the P1 chatter | mean +1.8..+2.0, bursts to +/-35 |
| LQR (L1) | 3 | 2 | 0.9-2.5 per s | mean +29.9 |
| PP (PP1, PP1b) | 4 | 3 | 1.01 (37 s hold) | mean +21.7 |
Session 6 on the same binary (README one folder up): all 15 first catches held 37-58 s, PID pend rms 0.63-1.24, arm mean -0.2..+1.0; LQR/PP arm +4..+13.

## What the logs show
1. **The push comparison could not be made today.** One valid push (PID, fell 3.3 s later, but the hold already had
   -30 deg arm bursts before it). No LQR or PP push was recorded.
2. **LQR/PP sit far off the arm zero and fall from the arm fallback without any push.** Pendulum mean after `z` was
   +0.69..+1.25 deg (session 6: +0.13..+0.59). With no arm integral the static arm offset is
   K_th1 x (pendulum zero error) / |K_th0| (LQR 22/1.5 = 14.7 deg per deg, PP 18.6 deg per deg); the ~1 Hz arm swing on
   top of it reaches the 50 deg fallback. The hanging rest position has bearing friction, so each `z` can be ~1 deg off.
3. **PID was rougher than in session 6** (unprovoked falls, P1 20 Hz chatter); cause not shown by the logs.
4. The known LQR/PP motor stall at ~5.5 V did not appear today (no upright rest; mean |u| ~5.2 V while actively balancing).
5. Arm readings before each `z` drifted (-5.1, +4.6, +9.4, +22.9 deg): the arm was not always back at its mechanical
   center. The encoder itself was checked: it counts (16:02 run, arm guard passed); an earlier frozen -43.1 deg reading was
   the arm not being moved.

## For a repeat
- Arm integral for LQR/PP (5-state designs) before pushing them, or accept the offset as a finding.
- Re-center the arm on a mark each time; read the status line before `z`.
- Taps must be clearly above the balancing noise (30 ms dth1 change > ~2 rad/s, i.e. a visible 5-10 deg kick).
