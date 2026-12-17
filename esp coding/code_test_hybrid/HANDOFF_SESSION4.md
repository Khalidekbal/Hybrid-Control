# Furuta pendulum: handoff after session 4 (16 Dec 2026). Next phase: PID

Project: `C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid` (MCT411 Hybrid Control, Ain Shams).
ESP32 on COM5, L298N, ESP-IDF v5.3.2 at `C:\esp\v5.3.2\esp-idf`.
Earlier handoffs: `HANDOFF_SESSION1.md` (session 1), `HANDOFF_SESSION2.md` (hardware, commands,
model, sim; sections 2-5 still valid), `HANDOFF_SESSION3.md` (LQR hybrid, hybrid_v4).
Every run and change: `TUNING_LOG.md` (LQR runs g1-g46, changes 1-21, pole-placement runs p1-p4).

---

## 1. Prompt to start the next chat (copy everything in the box)

```
Continue my Furuta pendulum project (ESP32 on COM5, ESP-IDF v5.3.2). Working folder:
C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid
First read HANDOFF_SESSION4.md fully, then sections 2-5 of HANDOFF_SESSION2.md (hardware,
commands, firmware, rig model), then the end of TUNING_LOG.md (session 4).

Current state: releases/hybrid_pp_v1 is flashed (swing-up + POLE PLACEMENT hybrid, key '2';
best run p3: caught at 3.2 s first try, held 57 s until stopped, pend rms 0.68 deg).
Key '1' on the same binary = LQR (= hybrid_v4, best run g43). Keep both as baselines.

NEXT PHASE: a PID stabilizer for the same hybrid (swing-up -> capture -> PID balancing ->
fallback to swing-up), compared with LQR and pole placement on the rig (time to a held catch,
hold time, pendulum/arm rms).
The firmware has a PID mode (key '3', CTRL_PID) but its signs are reversed relative to the
LQR/PP law, so it pushes the pendulum the wrong way: it must be fixed before it is ever run.
Plan:
1. Fix the PID sign convention in compute_stabilize_volts (see HANDOFF_SESSION4.md section 5),
   keep the predictor and dead-band compensation, and add anti-windup / integral reset at capture.
2. Design the gains from the rig model (sim_test/pp_design.py: model(), zoh(), loop_matrix()):
   pendulum PID + arm PD is a 5-state output feedback (4 states + integral of th1); check
   closed-loop poles, the full firmware loop with the 20 ms lag and predictor, and +/-25% motor gain.
   Explain the tuning choice for the course report. Run it through sim_test/sim_rig.c as a rough filter only.
3. Test balance-only and the full hybrid with PID on the rig, 2-3 runs per setting.
4. Save the best result as releases/hybrid_pid_v1 with a README, log everything.

Rules:
- I am at the rig with my hand on the motor power switch. Before a run I say "ready"
  (arm centered, pendulum hanging DOWN and still, motor on); then zero with
  `python zero_when_still.py 30` (from tools/), send h after a reset, select the controller key
  and check the reply, and run g directly without asking again. Flash without asking (my instruction).
- Do not run PID mode '3' until its signs are fixed and checked on the linear model
  (tools/furuta_serial.py blocks key 3: unblock it only after the fix).
- Do not remove or loosen the 85 deg cutoff, the 75 deg brake or the E-stop.
- Change one parameter at a time, back up main.c to backup/ before editing,
  log every run and change in TUNING_LOG.md.
- Report only what the logs show. Never call simulation results hardware results.
- The rig varies a lot from run to run: judge a change on 2-3 runs, not one.
```

---

## 2. Where things stand
- **On the board: releases/hybrid_pp_v1** (main/main.c = hybrid_pp_v1). It is hybrid_v4 with one
  change (21): `K_PP = {-1.414, -1.201, 26.334, 2.408}`. LQR mode (key 1) is unchanged = hybrid_v4.
- **The board starts in LQR after every reset.** Send `2` after `z` (refused before `z`) and check
  "Stabilizer: POLE_PLACEMENT"; the capture line then says "(POLE)".
- `h` is a toggle: send it once after a reset/flash only, check it says ON.

## 3. Releases
| Release | Stabilizer | Best rig result |
|---|---|---|
| hybrid_v4 | LQR K = [-1.5, -1.2, 22, 2.2] | g43: caught 7.6 s first try, held 52.6 s to stop; g41 held 22.8 s; g45, g46: 6 catches all lost within 5.2 s |
| **hybrid_pp_v1** | pole placement K = [-1.414, -1.201, 26.334, 2.408] | **p3: caught 3.2 s first try, held 57.0 s to stop, pend rms 0.68**; p1, p2: caught ~20.7 s, held 39.5 s to stop each |

## 4. Session 4: pole placement (details in TUNING_LOG.md, change 21, runs p1-p4)
**Design** (`sim_test/pp_design.py`, copy in the release):
- Rig-fit model (Bu 78.3, a 19.9, w0sq 107.6, coupling 0.70, bp 0.2), x = [th0, dth0, th1, dth1],
  u = volts above the dead band, ZOH 5 ms. Open-loop poles +10.27, -10.47, 0, -19.9 rad/s; controllable.
- K by Ackermann's formula (checked against scipy place_poles).
- Check of each K in the full firmware loop as a linear discrete system (`loop_matrix`): arm->pendulum
  lag 3/4/5 ticks, 0.18 velocity low-pass, the 20 ms predictor; grid Bu +/-25%, a +/-25%,
  coupling +/-15%, w0sq +/-5%.
- Poles chosen: pendulum pair wn 28 rad/s, zeta 0.9 (2.7x the unstable pole, well damped); real pole -8;
  arm pole -2.1 (same slow arm return as the LQR). Designs with K3 < 1.6 were dropped because the rig
  rejected lower pendulum-velocity gain (g15) and higher arm-velocity gain (g16).
- Linear model results (not hardware): LQR v4 leaves a 1.53 Hz, zeta 0.45 loop mode (rig wobble
  1.2-1.6 Hz); PP v1 moves it to 1.20 Hz, zeta 0.56. Both stable for +/-25% motor gain; both unstable
  only at 25 ms lag + arm damping -25% + coupling +15%. Linear catch: arm peak 5.7 deg (LQR 8.4).
- Rig simulator (simulation only, rough filter): 30 rigs, rigs holding >= 10 s at 15/20/25 ms:
  LQR 21/21/24, PP v1 21/21/25. Build with the PP override:
  `gcc -O3 -w -Imock -DSRC='"../main/main.c"' '-DSIMINIT={char*e=getenv("PPK");if(e){stabMode=CTRL_POLE_PLACEMENT;for(int i=0;i<4;i++)K_PP[i]=strtof(e,&e),e+=(*e==44);}}' sim_rig.c -o sim_pp.exe -lm`
  then `PPK=k0,k1,k2,k3` in the env of g_eval3.sh.

**Rig results (PP v1, g 60 s each, user chose no LQR control runs this session):**
| Run | Held catch at | Hold | Pend rms after 2 s | Arm rms (mean) | Wobble |
|---|---|---|---|---|---|
| p1 | 20.7 s first try | 39.5 s to stop | 0.75 | 7.1 (+4.7) | 0.83 Hz |
| p2 | 20.65 s first try | 39.5 s to stop | 1.00 | 6.1 (+3.1) | 1.01 Hz |
| **p3 (best)** | **3.2 s first try** | **57.0 s to stop** | **0.68** | 9.1 (+8.3) | 1.51 Hz |
| p4 | P4_RESULT | | | | |

## 5. PID mode: what is wrong and how to fix it
Current code (`compute_stabilize_volts`, CTRL_PID), after the predictor:
```
u = (PID_KP_PEN*th1 + PID_KI_PEN*int(th1) + PID_KD_PEN*dth1) + (PID_KP_ARM*th0 + PID_KD_ARM*dth0)
    with KP_PEN 22, KI_PEN 10, KD_PEN 2.2, KP_ARM -1.5, KD_ARM -0.8, integral clamp 0.5
```
The LQR law is `u = -(K0 th0 + K1 dth0 + K2 th1 + K3 dth1)` with K = [-1.5, -1.2, 22, 2.2], i.e.
`u = +1.5 th0 + 1.2 dth0 - 22 th1 - 2.2 dth1`. The PID has every sign the other way round
(+22 th1, -1.5 th0, ...): it is positive feedback on the pendulum. Fix: `u = -(...)` (or flip the
gain signs), so that with KI = 0 the PID equals the LQR law with K = [-1.5, -0.8, 22, 2.2]
(the old hybrid_v1 LQR). Then the integral term is the only new part; reset it at capture
(already done: pidIntegral = 0 at SWINGUP -> STABILIZE) and keep the clamp.
Note: a pure pendulum PID without the arm terms cannot balance a Furuta pendulum (the arm drifts to the
50 deg fallback); the arm PD loop is required.

## 6. Open issues
- The arm balances off-center (+3..+8 deg mean in p1-p3, positive side every time). Not investigated.
- Motor stall at break-away while the pendulum rests upright (g43 LQR 17 s, p3 PP 7.6 s): u ~+5.4..5.8 V
  with no motion; warms the motor.
- No LQR runs on the same evening as p1-p4: the LQR vs PP comparison is across evenings.
- Swing-up time varies (3-21 s): set by swing-up energy, not the stabilizer.
- Rig varies run to run (coupler, dead band, possibly motor temperature).

## 7. Procedure lessons (do not repeat)
- `z` defines the current pendulum angle as -180 deg: zero only with the pendulum hanging DOWN and still,
  arm centered (zero_when_still.py checks stillness only).
- `h` toggles: send it once after a reset only.
- New analysis script: `sim_test/hold_stats.py LOG` (per-5 s pend/arm rms, settle time, wobble Hz per stretch).
