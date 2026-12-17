# Furuta pendulum: handoff after session 3 (16 Dec 2026). Next phase: pole placement

Project: `C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid` (MCT411 Hybrid Control, Ain Shams).
ESP32 on COM5, L298N, ESP-IDF v5.3.2 at `C:\esp\v5.3.2\esp-idf`.
Earlier handoffs: `HANDOFF_SESSION1.md` (session 1), `HANDOFF_SESSION2.md` (session 2: hardware,
commands, model, sim; still valid). Every run and change: `TUNING_LOG.md` (runs g1-g44, changes 1-20).

---

## 1. Prompt to start the next chat (copy everything in the box)

```
Continue my Furuta pendulum project (ESP32 on COM5, ESP-IDF v5.3.2). Working folder:
C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid
First read HANDOFF_SESSION3.md fully, then sections 2-5 of HANDOFF_SESSION2.md (hardware,
commands, firmware, rig model), then the end of TUNING_LOG.md.

Current state: releases/hybrid_v4 is flashed (swing-up + LQR hybrid; best run g43: caught at
7.6 s on the first try, held 52.6 s until stopped). Keep it as the LQR baseline.

NEXT PHASE: design and test a POLE PLACEMENT stabilizer for the same hybrid
(swing-up -> capture -> pole-placement balancing -> fallback to swing-up), and compare it
with the LQR stabilizer on the rig (time to a held catch, hold time, pendulum/arm rms).
The firmware already has a pole-placement mode: key '2' selects CTRL_POLE_PLACEMENT,
gains K_PP[4] (placeholder {-1.8,-1.0,26,2.6}, never designed or tested). Key '1' = LQR.
Plan:
1. Build the linear model from the rig fit (sim_test/lqr_rig.py: model(), c2d(), 5 ms),
   including the ~20 ms arm->pendulum lag that the firmware predictor compensates.
2. Choose closed-loop poles (explain the choice for the course report), compute K
   (Ackermann / place), check robustness to +/-25% motor gain like lqr_rig.py does, and
   run it through the rig simulator (sim_test/sim_rig.c) as a rough filter only.
3. Put K into K_PP, test balance-only and the full hybrid with pole placement on the rig.
4. Save the best result as releases/hybrid_pp_v1 with a README, log everything.

Rules:
- I am at the rig with my hand on the motor power switch. Before a run I say "ready"
  (arm centered, pendulum hanging DOWN and still, motor on); then zero with
  `python zero_when_still.py 30` (from tools/), send h after a reset, and run g directly
  without asking again. Flash without asking (my instruction).
- Do not use PID mode "3" (signs reversed).
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake or the E-stop.
- Change one parameter at a time, back up main.c to backup/ before editing,
  log every run and change in TUNING_LOG.md.
- Report only what the logs show. Never call simulation results hardware results.
  The rig-fitted simulator has been wrong about most gain changes.
- The rig varies a lot from run to run: judge a change on 2-3 runs, not one.
```

---

## 2. Where things stand
- **On the board: releases/hybrid_v4** (main/main.c = hybrid_v4).
- hybrid_v4 = hybrid_v3 + 3 changes (all on the swing-up/capture/compensation side, LQR gains unchanged):

| Change | Setting | Reason (rig logs) |
|---|---|---|
| 16 | `CAPTURE_E_MAX` 10 -> 0.045 | All 7 catches arriving with E >= 0.050 (|dth1| >= 3.9 rad/s at 11-12 deg) were lost within 2 s. Slower catches held 1-54 s. |
| 17 | `STAB_DEADBAND_V` 5.5 -> 5.2 | After the coupler re-tightening the motor break-away fell 5.76 -> 5.43 V. Wobble 3.5 -> 2.0 deg rms. 5.0 V loses catches. |
| 19 | `SWING_STROKE_MIN` 0.08 -> 0.35 | Arm strokes under ~13 deg lose energy per half swing (543 half swings measured), so swings stalled 20-40 deg short. 0.50 makes it whirl over the top. |

- Unchanged: LQR `K = {-1.5, -1.2, 22, 2.2}`, 20 ms predictor (STAB_PRED_STEPS 4, KP 0.70),
  capture |th1| < 12 deg, |th1 + dth1/w0| < 0.25, |th0| < 25 deg, |dth0| < 8, E > 0.01;
  fallback |th1| > 35 or |th0| > 50 deg; safety 75 deg brake, 85 deg cutoff, E-stop.

## 3. Releases
| Release | What | Best rig result |
|---|---|---|
| swingup_v1, swingup_v2 | swing-up only | captures 9/9 (v2) |
| hybrid_v1 | + predictor, dead-band comp, arm fallback | balanced, arm rms 11-12 |
| hybrid_v2 | K1 -0.8 -> -1.2 | holds 24-55 s, pend rms 0.7-1.1 |
| hybrid_v3 | + changes 7, 8, 10, 11, 12 | g25: caught 1.8 s, held 58.4 s, pend rms 0.61, arm 3.9 |
| **hybrid_v4** | v3 + changes 16, 17, 19 | **g43: caught 7.6 s first try, held 52.6 s to stop; g41: caught 5.2 s, held 22.8 s; g45 and g46 (last runs): all 6 catches lost within 5.2 s** |

## 4. What happened in sessions 2-3 (summary; details in TUNING_LOG.md)
1. **Swing-up + LQR hybrid made fully automatic** (g allowed), predictor for the 20 ms lag,
   arm fallback at 50 deg, K1 -1.2 (hybrid_v2).
2. **Faster stabilization (hybrid_v3):** tighter capture (12 deg, arm 25 deg), energy floor
   E > 0.01, swing-up energy w0sq 96, minimum energy-removal stroke. g25: catch at 1.8 s.
3. **Coupler bolt came loose (g27) and was re-tightened.** After that the same v3 firmware
   balanced much worse (g30, g32: pend rms 4-8 deg) and varied run to run (g33: 0.85).
   Motor refit: break-away 5.76 -> 5.43 V, arm ~3.5x more responsive near the dead band;
   arm->pendulum lag unchanged (~10 ms fit).
4. **Catch speed decides the hold** -> capture energy limit (change 16).
5. **Dead-band compensation retuned** 5.5 -> 5.2 V (5.0 rejected twice, g31, g39).
6. **Time to catch:** small swing-up strokes lose energy -> minimum stroke 0.35 (change 19).
   0.50 rejected (whirling, g42).
7. Saved hybrid_v4 (user: best).

Rejected / reverted: fitted dlqr K (chatter), K3 2.0 and K1 -1.4 (wobble), SWING_W0SQ_KE 86,
SWING_E_TARGET 0.04 (change 13, confounded by the coupler event), 5.0 V compensation,
SWING_STROKE_MIN 0.50.

## 5. Open issues (for the report and for pole placement)
- The rig varies a lot between runs with identical firmware: judge on several runs.
  hybrid_v4 itself: g41 good, g43 very good, g45 and g46 bad (6 slow catches all lost within 5.2 s,
  growing arm oscillation to the 50 deg fallback). The two bad runs came right after g43's 17 s
  motor stall at 5.5 V; motor heating is possible but not shown by the logs. Check it first:
  repeat v4 after the motor has rested (cold) before judging pole placement against it.
- Balancing still has a 1.2-1.6 Hz wobble (pend rms 1-3 deg on a typical run); it is limited
  by gearbox backlash, the motor dead band (only ~0.25 V between compensation and break-away)
  and the 20 ms lag. A pole-placement design should keep the dominant poles slow enough for
  that lag (the faster dlqr design chattered at +/-12 V).
- The swing-up energy estimate reads too low near the bottom at whirl speeds (filtered
  dth1), which limits how hard the swing-up can pump.
- During g43 the motor held a steady 5.5 V without moving for ~17 s while the pendulum reading
  was frozen at 0.0-0.1 deg (stall at break-away; warms the motor).

## 6. Procedure lessons (do not repeat)
- `z` defines the current pendulum angle as -180 deg. Zero ONLY when the pendulum hangs DOWN
  and still. `tools/zero_when_still.py` checks stillness but cannot check that it hangs down:
  g35 (zeroed while swinging, 14.4 deg offset) and g44 (pendulum not hanging down, user
  stopped it) were invalid. After a run, the IDLE reading at rest should be +/-180 deg.
- `h` resets to OFF after every flash/reset; check the reply says ON.
- D-line columns: ms, th0, dth0, th1, dth1, ref (deg), u, E, pumpScale, refRaw (deg).
- Analysis scripts added: `sim_test/passes.py` (every near-top swing-up pass and why it
  was not caught), `sim_test/swing_steps.py` (energy change per half swing vs arm stroke),
  `sim_test/fit_lag.py`, `sim_test/fit_motor.py` (use steady balancing segments).
