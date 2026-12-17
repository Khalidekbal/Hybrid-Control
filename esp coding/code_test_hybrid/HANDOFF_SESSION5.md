# Furuta pendulum: handoff after session 5 (16 Dec 2026). Next phase: improve all three controllers

Project: `C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid` (MCT411 Hybrid Control, Ain Shams).
ESP32 on COM5, L298N, ESP-IDF v5.3.2 at `C:\esp\v5.3.2\esp-idf`.
Earlier handoffs: `HANDOFF_SESSION1.md` (session 1), `HANDOFF_SESSION2.md` (hardware, commands, model, sim;
sections 2-5 still valid), `HANDOFF_SESSION3.md` (LQR hybrid), `HANDOFF_SESSION4.md` (pole placement).
Every run and change: `TUNING_LOG.md` (LQR g1-g46, changes 1-26, PP p1-p4, PID q1-q4, c1, d1-d3, e1-e3, f1-f3, h1-h3).

---

## 1. Prompt to start the next chat (copy everything in the box)

```
Continue my Furuta pendulum project (ESP32 on COM5, ESP-IDF v5.3.2). Working folder:
C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid
First read HANDOFF_SESSION5.md fully, then sections 2-5 of HANDOFF_SESSION2.md (hardware,
commands, firmware, rig model), then the end of TUNING_LOG.md (session 5).

Current state: releases/hybrid_pid_v4 is flashed (one binary, three stabilizers, same swing-up,
capture, fallback and safety): key '1' LQR (= hybrid_v4), key '2' pole placement (= hybrid_pp_v1),
key '3' PID (pendulum PD + arm PID, KP_PEN 28). The board starts in LQR after every reset.
Best runs so far: PID v3 f1 (caught 1.9 s, held 58.7 s, pend rms 0.71, arm centered),
PID v4 h2 (0.76), PP p3 (caught 3.2 s, held 57 s, pend rms 0.68 but arm +8 deg off center),
LQR g43 / g33. LQR and PP were not run on the same day as the PID runs.

NEXT PHASE: improve ALL THREE controllers and compare them fairly.
1. Same-day baseline: 3 g runs each of LQR (1), PP (2) and PID v4 (3), interleaved, same procedure.
   Metrics: time to the held catch, hold time, pendulum/arm rms after 2 s, arm mean, wobble growth.
2. Add the arm-angle integral (the thing that fixed the PID arm offset) to LQR and PP as a 5-state
   design (LQR with integral action; pole placement with an extra integrator pole), checked on the
   linear firmware loop (sim_test/pp_design.py + pid_design.py loop_matrix_pid(on="th0")) and
   +/-25% motor gain, sim_rig.c as a rough filter only.
3. Revisit LQR / PP pendulum gains in the direction that helped PID (more pendulum P: 22 -> 26-28 cut
   the 1.2-1.5 Hz wobble on the rig), one parameter at a time.
4. Swing-up (shared by all three): the time to a catch varies 2-40 s and one run had no catch in 60 s
   (c1: passes over the top too fast, refused by the capture energy cap 0.045). Look at it last,
   only after the stabilizers are compared.
5. Save each improved controller as a new release with a README; write the comparison table for the report.

Rules:
- I am at the rig with my hand on the motor power switch. Before a run I say "ready"
  (arm centered, pendulum hanging DOWN and still, motor on); then zero with
  `python zero_when_still.py 30` (from tools/), send h after a reset/flash, select the controller key
  and check the reply, and run g directly without asking again. Flash without asking (my instruction).
  End every turn that waits for a run with a "Ready" button.
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake or the E-stop.
- Change one parameter at a time, back up main.c to backup/ before editing,
  log every run and change in TUNING_LOG.md.
- Report only what the logs show. Never call simulation results hardware results.
- The rig varies a lot from run to run: judge a change on 2-3 runs, not one.
```

---

## 2. Where things stand
- **On the board: releases/hybrid_pid_v4** (main/main.c = hybrid_pid_v4, sha256 5A515857...3016).
  Keys: `1` LQR K = [-1.5, -1.2, 22, 2.2]; `2` PP K = [-1.414, -1.201, 26.334, 2.408]; `3` PID (below).
- **The board starts in LQR after every reset or flash.** After `z`: send `h` once (toggle, check ON), then the
  controller key and check the reply. Key 3 prints its gains:
  `Stabilizer: PID (arm PID + pend PD) KP_ARM -1.20 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 28.00 KD_PEN 2.20`.
- `tools/furuta_serial.py` no longer blocks key 3 (`BLOCKED = set()`).
- The serial session runs in a terminal tab (`python tools\furuta_serial.py run --port COM5`); stop it before
  flashing, restart after. Restarting the session resets the board (back to LQR, h OFF).

## 3. Releases
| Release | Stabilizer | Best rig result |
|---|---|---|
| hybrid_v4 | LQR K = [-1.5, -1.2, 22, 2.2] | g43: caught 7.6 s, held 52.6 s; g45, g46 bad (all catches lost < 5.2 s) |
| hybrid_pp_v1 | PP K = [-1.414, -1.201, 26.334, 2.408] | p3: caught 3.2 s, held 57.0 s, pend rms 0.68, arm mean +8.3 |
| hybrid_pid_v1 | PID D: KP_PEN 22, KD_PEN 2.2, KP_ARM -1.2, KD_ARM -1.2, KI_ARM -0.6 | d2: caught 9.2 s, held 51.0 s, pend rms 1.18; d3 lost after 35 s |
| hybrid_pid_v2 | PID, KP_PEN 24 | e3: caught 3.2 s, held 57.2 s, pend rms 0.80, arm mean -0.03 |
| hybrid_pid_v3 | PID, KP_PEN 26 | **f1: caught 1.9 s, held 58.7 s, pend rms 0.71, arm mean +0.18, arm rms 2.8**; f2 0.85, f3 0.85, 3/3 held |
| **hybrid_pid_v4** (on board) | PID, KP_PEN 28 | h2: caught 8.2 s, held 52.0 s, pend rms 0.76; h1 0.79; h3 caught 8.1 s, held 52.0 s, 0.74; 3/3 held |
Each folder: main.c, sdkconfig, 3 binaries, design scripts, test logs, README with the esptool command.

## 4. Session 5: PID stabilizer (details: TUNING_LOG.md changes 22-26)
**Sign bug fixed.** The old PID law was the LQR law with every sign reversed: on the linear model a pole at +60 rad/s.
New law (same convention as LQR/PP, after the 20 ms predictor, with the 5.2 V dead-band compensation):
```
xi += th0*dt   (clamp +/-1.0 rad*s; not updated while saturated or in the arm soft-limit zone; reset at capture, b, mode change)
u = -(KP_ARM*th0 + KD_ARM*dth0 + KP_PEN*th1 + KD_PEN*dth1 + KI_ARM*xi)
```
**Key finding for the report: the integral of the pendulum angle is uncontrollable on a Furuta pendulum.**
The plant gives dth1 + bp*th1 - w0sq*int(th1) - Kp*dth0 = const for any input, so the 5-state model with int(th1)
has controllability rank 4 (mode stuck at s = 0, z = 1.000000 in the firmware loop). Its only steady effect is an
arm offset (KI 10: ~+10 deg after a typical catch). The arm-angle integral is controllable (rank 5); the user chose it.
Side result: a pendulum zero error b gives an arm offset KP_PEN*b/|KP_ARM| (0.3 deg -> ~+4 deg): the likely cause of
the +3..+8 deg arm offset with LQR/PP. The arm integral removed it on the rig (PID arm mean -0.05..+0.68 deg).

**Design path** (linear full firmware loop: 15/20/25 ms lag, 0.18 velocity filter, predictor, integrator; grid
Bu/a +/-25%, coupling +/-15%, w0sq +/-5%; then sim_rig.c 30 rigs as a rough filter; then the rig):
- Successive loop closure: pendulum PD alone leaves an unstable real pole (+1.6 rad/s) and one at 0 (arm walks
  away), so the arm loop is needed and its gains are negative.
- KI_ARM -0.6: slowest pole 0 -> -0.65 rad/s (real), 1.5 Hz loop mode unchanged.
- Rig sequence (3 runs each unless noted; first catches held to the stop, pend rms after 2 s):
  | Setting | Change | Held | Pend rms | Notes |
  |---|---|---|---|---|
  | A (P/D = LQR v4) | 22 | q1 35.5 s (02:20); q2-q4 today 0/3 | 1.67 (q1) | growing 1.2-1.5 Hz wobble, losses |
  | D: KP_ARM -1.2 | 23 | 2/3 | 1.91 / 1.18 / 3.84 | slow growth in every hold |
  | v2: KP_PEN 24 | 24 | 3/3 | 1.56 / 0.98 / 0.80 | growth only in e1 |
  | v3: KP_PEN 26 | 25 | 3/3 | 0.71 / 0.85 / 0.85 | no growth |
  | v4: KP_PEN 28 | 26 | 3/3 | 0.79 / 0.76 / 0.74 | no growth, wobble 1.0-1.7 Hz |
  Linear model: raising KP_PEN raised the damping of the wobble mode (zeta 0.48 / 0.56 / 0.64 / 0.72 at
  22 / 24 / 26 / 28); the rig agreed up to 26; 28 is about equal to 26 (slightly more consistent pendulum rms, slightly higher arm rms).
- c1 (PP control run, 10:49): no catch in 60 s, swing-up passed upright too fast every time. Says nothing about PP.
  After that the user chose PID-only runs, so there is no same-day LQR/PP comparison.

## 5. Open issues (for the next phase)
- **No same-day comparison** of LQR, PP and PID. All cross-controller numbers above are from different days.
- LQR and PP still have the arm offset (+3..+8 deg); the arm integral fixed it for PID only.
- LQR/PP pendulum P gain: PID showed that more pendulum P (26-28) removed the growing wobble; LQR has 22, PP 26.3.
- Motor stall at break-away while the pendulum rests upright (u ~5.3-5.6 V, no motion): g43, p3, e3, f1. Harmless so
  far, warms the motor.
- Swing-up time 2-40 s, and c1 had no catch in 60 s (fast passes refused by the E cap 0.045).
- Rig varies by day/hour (motor temperature, coupler). q1 (02:20) vs q2-q4 (10:43) with the same firmware differ a lot.
- Some unstable linear corners at 25 ms lag for every controller (LQR 24/243, PID v4 33/243).

## 6. Procedure lessons (do not repeat)
- `z` defines the current pendulum angle as -180 deg: zero only with the pendulum hanging DOWN and still, arm centered.
  zero_when_still.py checks stillness only.
- `h` toggles: send it once after each reset/flash only, check ON.
- If the serial session dies (app restart), restarting it resets the board: z, h, controller key again.
- Shell loops: write `"eval_${b}_${c}.txt"`, not `eval_$b_$c.txt` (bash reads `$b_` as a variable).
- Scripts: `sim_test/hold_stats.py LOG` (per-5 s stats per STABILIZE stretch), `tools/g_run.py 60`,
  `sim_test/pid_design.py` (5-state analysis, firmware loop with integrator), `pid_arm_scan.py` (`line(K, Ki)`: unstable
  corners, loop damping, motor gain check), `g_eval3.sh` with `SEEDS="$(seq -s ' ' 401 430)"`.
- PID sim builds: `gcc -O3 -w -Imock -DSRC='"../main/main.c"' '-DSIMINIT={stabMode=CTRL_PID;}' -DPID_KP_PEN=26.0f sim_rig.c -o sim_x.exe -lm`
  (every PID gain is `#ifndef`-overridable).
