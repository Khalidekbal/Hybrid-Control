# Prompt for the next chat (session 7): hand-push disturbance tests

```
Continue my Furuta pendulum project (ESP32 on COM5, ESP-IDF v5.3.2). Working folder:
C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid
First read releases/Final version Hybrid Controllers HW/README.md fully, then sections 2-5 of
HANDOFF_SESSION2.md (hardware, commands, firmware, rig model), section 6 of HANDOFF_SESSION5.md
(procedure lessons), then the end of TUNING_LOG.md (session 6).

Current state: "Final version Hybrid Controllers HW" is flashed (main.c = change 32, sha256 B396017D...8A87):
one binary, three stabilizers, same swing-up (turning-point energy law, changes 27-32), capture, fallback
and safety. Key '1' LQR, key '2' pole placement, key '3' PID (arm PID + pendulum PD, KP_PEN 28).
The board starts in LQR after every reset. Do NOT change the firmware in this session unless I ask:
this session is measurement only.

GOAL: disturbance rejection test with hand pushes, for each controller, for my report.
1. Write a tool tools/push_run.py (keep g_run.py unchanged): sends g, waits for the capture, then
   gives me audible cues (winsound.Beep on Windows) at fixed times after the capture, e.g. a short
   "get ready" beep 2 s before each push and a long beep = PUSH NOW, pushes at +15, +30, +45 s after
   the capture, sends s at +60 s. It also prints the cue times to the console. Check it once with the
   motor OFF (no g) or with a dry-run flag before using it on the rig.
2. Write sim_test/push_stats.py LOG: finds each push in the 100 Hz D-lines (sudden jump in dth1
   while in STABILIZE, near a cue time) and reports per push: direction, peak |th1| and peak |th0|
   after the push, peak |u|, recovery time (back to |th1| < 1 deg and |th0| within 5 deg of its pre-push
   mean, held 1 s), whether it fell back to SWINGUP (and the re-catch time), E-stop yes/no. Also the
   pre-push steady state (pend rms, arm mean) for context.
3. Push procedure (same every time): with one finger, a short sideways tap on the PENDULUM rod
   near the tip, about the same strength each time (aim for a pendulum kick of ~5-10 deg), alternating
   direction (push 1 one way, push 2 the other way, push 3 the first way). Later, if I ask: a tap on
   the ARM instead.
4. Test plan: interleaved, same procedure, 3 runs per controller: PID, LQR, PP, PID, LQR, PP, PID,
   LQR, PP (3 pushes per run = 9 pushes per controller). Then a table for the report: per controller
   mean/max peak th1, peak th0, recovery time, falls, plus the undisturbed balance quality.
5. Save the results in a new folder releases/Final version Hybrid Controllers HW/push_tests/ with the
   logs, the two tools and a README table.

Rules:
- I am at the rig with my hand on the motor power switch. Before a run I say "ready"
  (arm centered BY HAND, pendulum hanging DOWN and still, motor on); then zero with
  `python zero_when_still.py 30` (from tools/), send h once after a reset/flash (it toggles, check ON),
  select the controller key and check the reply, and start the run directly without asking again.
  End every turn that waits for a run with a "Ready" button.
- Before zeroing, check the last status line: if the arm reads far from 0 deg (e.g. after an LQR/PP
  hold that ended with the arm stalled at +12 deg), remind me to re-center the arm by hand.
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake or the E-stop.
- Log every run in TUNING_LOG.md (new section "Session 7: push tests").
- Report only what the logs show. Never call simulation results hardware results.
- The rig varies a lot from run to run: judge on all runs, not one.
- Known issue: with LQR/PP the motor can stay stalled at ~5.5 V when the pendulum rests upright;
  pushes will break that, note it in the results.
```
