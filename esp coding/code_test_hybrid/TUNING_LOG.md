# Swing-up tuning log (hardware)

Only results read from hardware logs go here. Simulation results stay in HANDOFF_SESSION1.md.
Logs: `tools/logs/`. Backups of main.c: `backup/`.

## Baseline (v6, 15 Dec 2026)

SWING_ARM_DEG 38, SWING_K_E 0.9, SWING_KP 50, SWING_KD 0.95, SWING_LEAD_S 0.095,
SWING_KICK_DEG 25, SWING_STALL_TICKS 350, PEND_W0SQ_DEFAULT 1.5*g/L (109.0).
Safety unchanged: 85 deg cutoff, 75 deg brake, E-stop on GPIO23.

## Firmware changes (non-tuning)

| Date | Change | Backup |
|---|---|---|
| 15 Dec | Added [t]/[T] motor sign test pulse (3 V, 80 ms, IDLE only, cut at 20 deg arm travel). No other behaviour changed. | backup/main_v6_before_pulse_20261215_183912.c |
| 15 Dec | Added [e] encoder pin diagnostic (levels + per-pin edge counts, print only). Reason: pendulum encoder only toggles +/-1 count by hand (log run_20261215_184203_z.log). | backup/main_v6_before_encdiag_20261215_184453.c |
| 15 Dec | Test pulse made adjustable: [+]/[-] voltage 1-8 V, []]/[[] length 40-400 ms (IDLE only, still cut at 20 deg arm travel). Report adds peak dth0 and th1 before/after. | backup/main_v6_before_pulseadj_20261215_190012.c |
| 15 Dec | End of [w] run (CAPTURE or TIMEOUT) now applies the L298N brake (ENA high, IN1=IN2=1) for 0.8 s instead of releasing the motor. Reason: at the end of run 2 the released arm coasted from -14 to -110 deg in 0.2 s (session_20261215_191522.log 19:18:41). E-stop pin or any key releases the brake. 85 deg cutoff and E-stop unchanged. | backup/main_v6_before_endbrake_*.c |

## Hardware notes (from logs)

- 15 Dec 18:47: pendulum channel B (GPIO33) intermittent. After user tied supply GND to ESP32 GND: pendulum returned to -179.8 deg (1 count) after >19000 edges. Pendulum encoder OK.
- 15 Dec 18:55: arm read +14 deg for a hand turn the user described as 45 deg; return to center not counted (log run_20261215_185325_z.log). User reports the arm encoder is fine by their own check. Buck for arm encoder: 3.3 V. To be confirmed by the motor pulse test.

## Measurements

| Date | Item | Value | Log |
|---|---|---|---|
| 15 Dec 19:08 | Pendulum free swing, 42 -> 2 deg, 21 half-periods | T = 0.610 s, w0 = 10.37 rad/s, w0sq = 107.6 (default formula gave 109.0) | run_20261215_190728_i.log |

Method: the firmware [i] timed out before release, so the period was computed from the logged telemetry (50 ms per line, zero crossings interpolated, amplitude-corrected as in firmware). Decay is roughly linear (about 1.9 deg per half swing), which points to dry friction at the pivot.
PEND_W0SQ_DEFAULT set to 107.6 (backup/main_v6_before_w0sq_*.c). This is the first parameter change.

## Motor pulse tests (motor power on, from IDLE, arm at 0, pendulum hanging)

| Time | Pulse | th0 moved | Peak dth0 | th1 response | Log |
|---|---|---|---|---|---|
| 19:04:13 | +3 V 80 ms (PWM 64) | 0.0 | 0.0 | none | run_20261215_190413_t.log |
| 19:04:48 | +4 V 80 ms | 0.0 | 0.0 | none | run_20261215_190447_t.log |
| 19:05:34 | +5 V 80 ms | 0.0 | 0.0 | none | (ramp) |
| 19:05:36 | +6 V 80 ms (PWM 128) | +7.0 deg | 1.3 rad/s | first moved to 177.3 (th1 decreasing) | run_20261215_190536_t.log |
| 19:06:24 | -6 V 80 ms | -2.2 deg (7.2 -> 5.1) | 0.5 rad/s | under 1 deg, inconclusive | run_20261215_190623_T.log |

Result: +V -> th0 increases (MOTOR_SIGN and ARM_ENC_SIGN agree). Positive arm acceleration makes th1 decrease when hanging, the same sign as the simulator's plant (M12 = -m r l cos th1). Breakaway for an 80 ms pulse is between 5 and 6 V.

## Swing-up runs and parameter changes

| # | Date | Parameter changed (old -> new) | Closest th1 to upright | Max arm | CAPTURE | E-stop | Log | Notes |
|---|---|---|---|---|---|---|---|---|
| 1 | 15 Dec 19:11 | PEND_W0SQ_DEFAULT 109.0 -> 107.6 (measured) | 102.3 deg (TIMEOUT) | 38 deg | no | no | run_20261215_191153_w.log | Swing reached 48 deg from hanging in 1 s, then plateaued at 40-76 deg for 19 s. Max E% 58. Arm fundamental about 27 deg (stroke saturated). Arm led pendulum velocity by about 45 deg (ideal 0), so pumping efficiency was about cos 45 = 0.7. |

Next change after run 1: SWING_LEAD_S 0.095 -> 0.045 (backup/main_v6_before_lead_*.c). Reason: the 95 ms lead was sized for the simulator's arm lag; on the rig the arm responds faster, so the lead over-advances the arm by about 45 deg (about 75 ms at w0 = 10.4 rad/s). 0.045 removes about 2/3 of that, leaving margin for the 50 ms telemetry resolution.

| 2 | 15 Dec 19:18 | SWING_LEAD_S 0.095 -> 0.045 | 91.8 deg (TIMEOUT) | 35 deg | no | no | run_20261215_191821_w.log | Arm phase vs pendulum velocity improved from +45 to +12 deg. Swing still plateaued at 43-87 deg from hanging, max E% 59. Arm fundamental about 19 deg, ref stroke saturated (pumpScale self-raises after 1.75 s stalls). |

Next change after run 2: SWING_ARM_DEG 38 -> 45 (backup/main_v6_before_armdeg_*.c). Reason: timing is now close to ideal but the swing still stalls with the stroke at its cap, so the pumping amplitude is the limit. 45 keeps the cap under the handoff's 50 deg ceiling; the 75 deg brake and 85 deg cutoff are unchanged.

| 3 | 15 Dec 19:42 | SWING_ARM_DEG 38 -> 45 (+ end-of-run brake, safety only) | 64.7 deg (TIMEOUT) | 40 deg | no | no | run_20261215_194206_w.log | Swings reached 99-113 deg from hanging most seconds, max E% 92. Phase +10 deg. Energy jumps up and down within 0.5 s; u flips between +12 and -12 V. Arm reversed direction about 7.7 times/s (clean pumping about 3.3/s; run 1, with no swings past horizontal, already 5.9/s). Peak arm speed 15.6 rad/s (a 30 deg sinusoid at w0 needs about 5.5). Brake: arm stopped at -18.5 deg (from -23.1 at TIMEOUT); no coast. |

Next change after run 3: SWING_KD 0.95 -> 1.4 (backup/main_v6_before_kd_*.c). Reason: the arm overshoots and chatters (handoff table: "arm buzzes or shakes -> adjust SWING_KD"). More damping should give a smoother stroke so energy stops being thrown out between swings. Raising KD rather than lowering KP keeps the arm's tracking stiffness.

| 4 | 15 Dec 19:45 | SWING_KD 0.95 -> 1.4 | 95.0 deg (TIMEOUT) | 37 deg | no | no | run_20261215_194524_w.log | Worse than run 3. Max E% 63, swings 52-84 deg. Arm reversals still 7.5/s, peak 13.8 rad/s, so damping did not remove the chatter. Phase +5 deg. Brake stopped arm at -4.6 deg. |

After run 4: revert SWING_KD to 0.95 (run 5 repeats the run 3 configuration to check repeatability) and add an [h] 100 Hz diagnostic log (arm target, dth0, E, pumpScale). The log does not change control.
Applied: SWING_KD back to 0.95; [h] diagnostic added (backup/main_v6_before_kdrevert_diag_*.c). Analyzer: tools/diag_report.py.

| 5 | 15 Dec 19:48 | none (run 3 settings again: KD back to 0.95) + [h] 100 Hz log | 79.0 deg (TIMEOUT) | 40 deg | no | no | run_20261215_194834_w.log | Repeat of run 3 config reached 79 deg vs 64.7, so single runs vary a lot. 100 Hz data: arm target reverses 12.1/s and jumps up to 60 deg in 10 ms (50 of 67 big jumps happen near hanging at low pendulum speed: kick branch and pump normalisation switching sign). Arm speed up to 14 rad/s, lag 30 ms, tracking error rms 14.8 deg. Pendulum half-swings between bottom crossings last 50-470 ms (free pendulum: 305 ms), and the energy at the bottom stays about -1.8 even after 90 deg swings, so the arm is throwing the pendulum around rather than pumping it. Arm acceleration about 260 rad/s^2 gives r*a/g = 1.5, a coupling torque bigger than gravity. Brake released at -42.1 deg. |

Next change after run 5: SWING_KP 50 -> 30 (backup/main_v6_before_kp_*.c). Reason: the arm's violent slews dominate the pendulum. A softer PD turns the jumpy target into smaller, smoother arm accelerations. The handoff table's remedy for arm shaking is "lower SWING_KP"; KD was already tried in run 4 and did not help.

| 6 | 15 Dec 19:53 | SWING_KP 50 -> 30 | 108.7 deg (TIMEOUT) | 42 deg | no | no | run_20261215_195300_w.log | Worse. Arm calmer (5.3 reversals/s) but the target still jumps up to 61 deg in 10 ms. Arm lag 40 ms, tracking error rms 20.3 deg, max E -0.86. Brake released at -12.3 deg. |

Conclusion after runs 4 and 6: gain changes do not fix it. The jumps come from a fast loop: an arm slam changes the measured pendulum speed by about 4 rad/s in 10 ms, which flips the target, which causes the next slam. Proposed: revert KP to 50 and low-pass the arm target (tau 25 ms).
Applied: SWING_KP back to 50; arm target low-passed with SWING_REF_TAU = 0.025 s (backup/main_v6_before_reffilt_*.c). The [h] log adds the raw target as an 11th column.

| 7 | 15 Dec 20:03 | arm target low-pass tau 25 ms (KP back to 50) | 119.8 deg (TIMEOUT) | 39 deg | no | no | run_20261215_200258_w.log | Arm smooth: target max step 17 deg per 10 ms (raw 61), arm reversals 4.2/s, tracking rms 10.6 deg. But the swing stayed at 37-60 deg. Brake released at +20.0 deg. |

Energy-flow check on runs 5-7 (100 Hz data): regressing the measured dE/dt on the model pumping term (r/g)*a0*cos(th1)*dth1 gives slope -0.68 / -0.57 / -0.57 and correlation -0.51 / -0.57 / -0.58. The real coupling has the OPPOSITE sign to the controller's model, at about 0.6x magnitude, so the controller has been removing energy while it thinks it is pumping. Swings came from kicks and jerks.
CORRECTION: the 19:05 pulse test (+6 V, 80 ms) did not establish the coupling sign; the arm sped up and stopped within about 110 ms, so the pendulum response mixed both. Only the motor/arm-encoder sign (+V -> +th0) is confirmed.
Next change: PEN_ENC_SIGN +1 -> -1 (backup/main_v6_before_pensign_*.c).

| 8 | 15 Dec 20:10 | PEN_ENC_SIGN +1 -> -1 | 14.1 deg (CAPTURE) | 38 deg | **YES** t=2.32 s | no | run_20261215_201019_w.log | First capture. `>> CAPTURE t=2.32s th1=14.1 dth1=-5.10 th0=1.4 dth0=-0.01 armMax=38`. E rose -1.64 -> -0.81 -> +0.20 in 3 half-second steps. Brake held arm at 1.0 deg. The sign flip confirms the energy-flow analysis. |

## Acceptance series (firmware as of run 8, no further changes): goal >= 9/10 CAPTURE, arm < 60 deg, no E-stop

| Series # | Run log | CAPTURE | t | Arm max | E-stop |
|---|---|---|---|---|---|
| 1 | run_20261215_201019_w.log | yes | 2.32 s | 38 | no |
| 2 | run_20261215_201652_w.log | yes | 3.33 s | 39 | no |
| 3 | run_20261215_201742_w.log | yes | 4.58 s | 39 | no |
| 4 | run_20261215_201831_w.log | yes | 3.35 s | 39 | no |
| 5 | run_20261215_202048_w.log | yes | 7.40 s | 38 | no |
| 6 | run_20261215_202158_w.log | **no** (closest 0.0) | 20 s | 37 | no |
| 7 | run_20261215_202301_w.log | yes | 15.61 s | 37 | no |
| 8 | run_20261215_202344_w.log | **no** (closest 0.0) | 20 s | 35 | no |

Saved as **releases/swingup_v1/** (main.c + sdkconfig + flashed binaries + README) at the user's request after run 8.

Series notes:
- series 2: pendulum went over the top once, max E +0.95, passing within 0.6 deg of upright too fast to capture; the controller then removed energy and captured at th1=17.6 dth1=-4.37 th0=0.7
- series 6 (MISS): 7 passes within 18 deg of upright, all failed only the z test (|th1 + dth1/w0| from 17 to 50 deg, needs < 14.3). The pendulum arrived with too much energy (E +0.13 to +0.59) at 6-11 rad/s; arm conditions were fine every time (|th0| < 3 deg, dth0 < 0.5). Final pumpScale 0.59. Candidate fix if misses repeat: stronger energy removal (SWING_K_E_OVER 0.5) or a lower SWING_E_TARGET. No change during the series.
- series 8 (MISS): 6 passes near upright, all failed only the z test; E at the passes +0.17 to +0.61. Final pumpScale 0.64.

**Series result: FAILED.** 2 misses in 8 runs (6/8; at most 8/10 now possible). Both misses (6 and 8) and the slowing captures (2.3 -> 15.6 s) share one cause: the pendulum arrives at upright with too much energy, and the over-energy branch removes it too weakly. At E = +0.3 the removal stroke is 0.5 x 0.285 = 0.14 of 45 deg, about 5 deg of arm.

Next change: SWING_K_E_OVER 0.5 -> 1.0 (backup/main_v6_before_keover_*.c). This doubles the removal stroke (still capped by SWING_STROKE_OVER 0.45, about 16 deg). The acceptance series restarts at 0 after flashing; the flash also resets pumpScale to 1.0.

## Acceptance series B (SWING_K_E_OVER 1.0, flashed 15 Dec ~20:26): goal >= 9/10 CAPTURE, arm < 60 deg, no E-stop

| Series # | Run log | CAPTURE | t | Arm max | E-stop |
|---|---|---|---|---|---|
| 1 | run_20261215_202543_w.log | yes | 12.73 s | 38 | no |
| 2 | run_20261215_202639_w.log | yes | 8.47 s | 40 | no |
| 3 | run_20261215_202713_w.log | yes | 12.59 s | 40 | no |
| 4 | run_20261215_202744_w.log | yes | 3.72 s | 34 | no |
| 5 | run_20261215_202806_w.log | yes | 3.72 s | 35 | no |
| 6 | run_20261215_202829_w.log | yes | 12.62 s | 34 | no |
| 7 | run_20261215_202855_w.log | yes | 13.20 s | 38 | no |
| 8 | run_20261215_202955_w.log | yes | 3.29 s | 37 | no |
| 9 | run_20261215_203017_w.log | yes | 3.45 s | 38 | no |
- B1: captured 12.73 s. E jumped -1.30 -> +0.94 within 1 s (overshoot happens in the last pump), then fell about 0.2/s; passes at 2.8/3.7/4.7/8.1 s too fast (z 64-38 deg), caught at 12.7 s. Removal still slow; the bigger issue may be the final pump overshooting.

**Series B result: PASSED.** 9 of 9 runs captured (goal >= 9/10 already met; run 10 not needed), arm max 40 deg, no E-stop or safety trip. Capture times 3.3-13.2 s; the slow ones were over-energy overshoots that the controller drained before catching.
Saved as **releases/swingup_v2/** (SWING_K_E_OVER 1.0). v1 stays in releases/swingup_v1/.


## LQR steps 1-3 (PC only, no motor) - 15 Dec 2026

CORRECTION to the run-7 note: the "-0.6 x model" pumping estimate was an artifact of differentiating noisy, differently-filtered signals. A proper fit (fit_pendulum.py, identical Savitzky-Golay smoothing on both angles) gives coupling Kp = +0.70 (model r*w0sq/g = 0.63): same sign as the model, with PEN_ENC_SIGN -1. The sign flip was right; the magnitude claim was wrong.

**Step 1, model from hardware logs** (15 post-fix `w` runs at 100 Hz; sim_test/fit_motor.py, fit_pendulum.py):
| Quantity | Fitted on rig | Handoff section 5 model |
|---|---|---|
| Motor dead band (voltage lost, incl. driver) | **5.7 V** | none |
| Arm accel per volt above dead band | 78.3 rad/s^2/V | 25.86 |
| Arm damping | 19.9 1/s | 9.63 |
| Pendulum pull on arm (A23) | ~0 (fit -0.012) | 9.55 |
| w0sq | 107.6 (free swing); 102-106 near upright from logs | 100.07 |
| Coupling Kp (pendulum accel per arm accel) | 0.70 | 0.55 |
Fitted model (above the dead band): A = [0 1 0 0; 0 -19.9 0 0; 0 0 0 1; 0 -13.93 107.6 -0.2], B = [0; 78.3; 0; 54.81]. Unstable pole +10.3 rad/s.
Check: the fit predicts the 80 ms pulses (3/4/5 V no motion, 6 V moves) as measured.

**Simulator**: sim_test/sim_rig.c = handoff sim with the plant replaced by the fitted model (rig variations: gain/damping +/-25%, dead band 4.5-6.5 V, Kp +/-15%, w0sq +/-5%). It runs the real main.c. Validation: `w` captures in 3-11 s with arm max 31-35 deg (rig: 3-13 s, 34-40 deg).

**Step 2, design** (sim_test/lqr_rig.py, dlqr at 5 ms; stability checked with the 0.18 velocity filter in the loop):
- Q = diag(2, 0.05, 20, 0.2), R = 0.05 on the fitted model -> K = [-4.509, -2.085, 49.935, 4.787]

**Step 3, simulation** (SIMULATION RESULTS, not hardware). Balance-only from the 15 logged hardware CAPTURE states x 10 rigs = 150 cases, 8 s (sim_test/lqr_batch.py). DZC = dead-band compensation added to the LQR output (emulated in the plant):
| K | no DZC | DZC 4.5 V | DZC 5.5 V | DZC 5.0 + 5 ms delay | DZC 6.5 + 5 ms delay |
|---|---|---|---|---|---|
| current firmware [-1.5,-0.8,22,2.2] | 0/150 | 93/150 | 149/150 | - | - |
| fitted design [-4.51,-2.09,49.9,4.79] | 129/150 | 150/150 | 150/150 (arm rms 6.5 deg) | 146/150 | 145/150 |
| handoff [-5.5,-2.75,81,8.3] | 148/150 | 150/150 | 150/150 (arm rms 6.4 deg) | 150/150 | 150/150 |
Full chain `g` (swing-up then LQR, 25 s, 30 rigs, DZC 5.5): fitted design 29/30 (28/30 with delay, 0 E-stop); handoff K 29/30 (27/30 with delay, 1 E-stop).
Conclusion: dead-band compensation is the decisive change (0/150 -> 149/150 with the current gains). Both new K sets work in the sim; arm excursions reach 60-80 deg in the worst cases, so the 75/85 deg limits stay essential.

**Step 4a (firmware):** STAB_DEADBAND_V 5.5 added to |u| in compute_stabilize_volts when |u| > 0.05 V (STABILIZE only; swing-up untouched). K_LQR unchanged [-1.5,-0.8,22,2.2]. Also: [h] 100 Hz log now runs during STABILIZE too (diagnostic only); `b` unblocked in furuta_serial.py (g and 3 still blocked). Backup: backup/main_v6_before_stabdz_*.c. Build clean.
Sim check of the built firmware (rig sim, plant emulation off): balance from 15 capture states x 10 rigs 150/150 (150/150 with 5 ms delay); arm rms median 18 deg, arm max 78-80 deg (75 deg brake reached in the worst cases). Swing-up in sim identical to before.

| b1 | 15 Dec 20:42 | step 4a (STAB_DEADBAND_V 5.5, K unchanged) | balanced ~1.4 s | 87 deg -> **E-STOP (85 deg cutoff)** | - | yes (safety cutoff) | run_20261215_204251_b.log | Start th1 4.8 deg. 0-1.4 s: th1 within +/-2 deg, arm drifting to -16 deg, u chattering +/-6 V tick to tick (compensation switching on noise). From 1.45 s: growing 8 Hz oscillation (arm +/-12-25 deg, th1 +/-10 deg, u +/-12 V) until the arm hit -87 deg at 2.2 s. Arm coasted to about -150 deg after the cutoff. The rig sim (same firmware, same start) does NOT reproduce the divergence (stays balanced, arm max 25-59 deg for dead band 4.5-6.5 V, 0-10 ms delay). Hypothesis: something the sim lacks, most likely gearbox backlash (ARM_CPR 1496 = 11 PPR x 4 x 34:1, so the encoder is on the motor shaft, not the arm). |
Follow-up on b1 (sim only): the user confirmed play in the arm. Gearbox backlash added to sim_rig (BL 1-5 deg, two-mass contact model) does NOT reproduce the divergence; neither do motor gain x2, damping x0.5, or dead band 3.5-6.5 V. A smooth ramp-in of the compensation does not help in the sim. Rig vs sim in the calm first 1.4 s: u changes sign 28 times/s on the rig vs 4 times/s in the sim (same |u| ~5.5 V); the rig chatters much more. Cause not identified yet; no firmware change made.

| b2 | 15 Dec 20:49 | same firmware as b1 (STAB_DEADBAND_V 5.5, K [-1.5,-0.8,22,2.2]) | balanced **86 s** with live encoder data (user said hands off) | arm max 11.1 deg | - | no | run_20261215_204913_b.log | Start th1 0.6 deg. 0-86 s: pendulum rms 0.48 deg (max 3.4), arm rms 2.9 deg (max 11.1), u chattering +/-5.7 V. At 86.1 s (20:50:39.4) BOTH encoders stopped changing at once (th1 0.0, th0 1.7) and stayed frozen through the stop at 20:52:02 and after it; a free pendulum cannot stay still, so the data after 86 s is not a balance. Explained: the user did nothing, and the pendulum was still standing upright on its own after the stop. Its bearing friction (dry friction about 1.5 rad/s^2, from the swing decay) holds it once it is within about Tp/w0sq = 0.8 deg of upright; the LQR output was then below the 0.05 V threshold, so the motor was off and nothing moved. Encoders are fine. CORRECTION: the 122 s / 169 s figures reported in chat included the frozen part. |
| b3 | 15 Dec 20:57 | same firmware | **failed in 0.8 s** | 85.9 deg -> **E-STOP (85 deg cutoff)** | - | yes (safety cutoff) | run_20261215_205705_b.log | Start th1 -5.4 deg, released at once. Growing 6.7 Hz oscillation from the first cycle (arm 13 -> 22 -> 34 -> 44 deg peaks, th1 +/-4 -> 16 deg). Arm coasted to about -145 deg after the cutoff. Key sign of mechanical compliance: at 0.07-0.10 s the motor-shaft arm angle was already decelerating, yet the pendulum kept accelerating (dth1 1.8 -> 2.2 rad/s). |

b3 analysis (sim): the stiff rig sim balances from the same start (arm max 33 deg). Adding a SOFT shaft-to-arm connection reproduces the rig: with a 10-15 Hz coupling (+/- 2 deg play) the sim fails like b3; at 25 Hz or stiffer it balances. With a 10-15 Hz coupling, no tested change rescues it: 7 gain sets (0.5x to 2x) x dead-band comp 3.5/4.5/5.5 V give at most 4/12. Conclusion: the play/compliance between the motor encoder and the arm is the likely limit; a controller change alone is unlikely to fix it. Recommended: mechanical fix first (tight, rigid shaft-to-arm joint), or an encoder on the arm itself.

## Full hybrid `g` (user request 15 Dec: swing-up and stabilization automatic, no hand)
**Change:** STAB_ARM_FALLBACK_DEG 50: in STABILIZE, if |th0| > 50 deg -> back to SWINGUP (in `b`: -> IDLE), like the existing |th1| > 35 deg fallback. Gives up a failing catch before the 75 deg brake / 85 deg cutoff, which stay unchanged. Backup: backup/main_v6_before_armfallback_*.c. `g` unblocked in furuta_serial.py (3 still blocked).
Sim, `g` for 40 s x 10 rigs (SIMULATION ONLY): stiff joint 7/10 hold >= 10 s, 0 E-stop; 25 Hz joint + 1 deg play 8/10; 20 Hz + 2 deg 7/10; 15 Hz + 2 deg 0/10 (but 0 E-stop: it keeps re-swinging and retrying). Tighter capture (10 or 6 deg) did not help in any case; kept 18 deg.
| g1 | 15 Dec 21:04 | hybrid g (arm fallback 50 deg) | CAPTURE at 14.07 s (th1 17.7, dth1 -4.59, th0 2.9); STABILIZE held 0.22 s | 60.6 deg | caught, not held | no (arm fallback worked, no E-stop) | run_20261215_210358_g.log | LQR braked the fast approach (u +9 V), pendulum stalled at 13.5 deg and came back to 21 deg, then the same ~7 Hz growing oscillation as b1/b3; arm passed 50 deg at 0.22 s -> back to SWINGUP. No second capture in the remaining 18 s (closest 0.2 deg but too fast; pumpScale 0.54). Stopped with s at 32 s. |

## Why balancing fails on the rig: 20 ms coupling delay (15 Dec, after g1)
User: the arm sits on a rigid coupler; play is 2-3 deg, in the motor gearbox. Replaying the logged rig voltages through the fitted model: the motor-shaft arm angle matches the model, but the pendulum reacts 20-30 ms late. sim_test/fit_lag.py (STABILIZE data from b1, b2, b3, g1): best fit = pure 20 ms delay between motor-shaft arm acceleration and pendulum response (rms th1 error 1.93 -> 0.65 deg; Kp stays 0.70). With that delay in sim_rig (CPLD=20), the sim fails like the rig (0/4 rig start states; 4/4 at 0 ms delay). Linear analysis (lqr_delay.py): with a 20 ms delay the current K is unstable (spectral radius 1.08), and no static 4-gain controller has real margin (best about 1.00).
**Fix: pendulum predictor** (sim_test/patch_pred.py): in STABILIZE, predict th1 and dth1 20 ms (4 ticks) ahead from the arm motion of the last 20 ms, which the pendulum has not felt yet (uses only pendW0sq and Kp 0.70), and feed the prediction to the LQR.
Sim, b from the 4 rig start states x rig delay 0/15/20/25 ms: current K 3/16 without predictor, 16/16 with it.
Sim, g 40 s x 10 rigs, rig delay 20 ms: current K 0/10 hold >= 10 s without predictor, 6/10 with it; fitted K [-4.509,-2.085,49.935,4.787] + predictor 10/10 (median longest hold 32.5 s); fitted K + predictor across delay 15/25 ms 9/10 and 8/10, 30 ms 1/10, 20 ms + 2 deg gear backlash 9/10. 0 E-stops in all.
**Change 1 (this flash):** predictor STAB_PRED_STEPS 4, STAB_PRED_KP 0.70; K unchanged. Backup: backup/main_v6_before_predictor_*.c. Planned change 2: K -> fitted design.
| g2 | 15 Dec 21:15 | change 1: 20 ms pendulum predictor (K unchanged) | **CAPTURE at 6.97 s, then balanced 35.4 s hands-off until stopped with s** | 34.9 deg (first second), then max 23.1 | yes | no | run_20261215_211509_g.log | First full automatic swing-up + balance on hardware. After the first 1 s: pendulum rms 1.54 deg (max 4.2), arm rms 11.4 deg (max 23.1), mean |u| 5.6 V. No fallback, no E-stop, encoder data live throughout. Saved as releases/hybrid_v1/. |

### Hybrid v1 repeat series (firmware = releases/hybrid_v1, tools/g_run.py, about 40 s per run then s)
| Run | Log | Catches | Result | Balanced total | Steady-state (after 1 s) | E-stop |
|---|---|---|---|---|---|---|
| g2 | run_20261215_211509_g.log | 1 (7.0 s) | held until s | 35.4 s | pend rms 1.54, arm rms 11.4 (max 23.1) | no |
| g3 | run_20261215_224325_g.log | 2 (7.4 s lost after 0.2 s by arm > 50 deg; 18.8 s held) | held until s | 21.7 s | pend rms 1.47, arm rms 11.4 (max 26.7) | no |
| g4 | run_20261215_230559_g.log | 2 (8.0 s lost after 0.3 s by arm > 50 deg; 16.9 s held) | held until s | 23.6 s | pend rms 1.53, arm rms 11.5 (max 25.5) | no |
| g5 | run_20261215_230810_g.log | 2 (24.5 s lost after 0.2 s by arm > 50 deg; 25.5 s held) | held until s | 15.2 s | pend rms 1.72, arm rms 12.2 (max 25.3) | no |

Lost first catches (g3, g4, g5): in g3/g4 the pendulum arrived SLOWLY (dth1 -2.0 / -3.2 at 17-18 deg, so it needs a long push). The LQR pushed steadily at -7 to -8 V and brought th1 smoothly from 18 deg to 0, but the arm had to travel 50 deg doing it (weak arm gains K0 -1.5, K1 -0.8) and hit the 50 deg fallback just as the pendulum reached upright. g5's first catch (dth1 +1.1) jerked around instead. Catches arriving fast (dth1 4.0-4.6) all held. Proposed change 2: fitted K [-4.509,-2.085,49.935,4.787] (about 3x the arm gains, 2.3x pendulum gain), which held 10/10 sim rigs with the predictor.

**Change 2:** K_LQR [-1.5,-0.8,22,2.2] -> [-4.509,-2.085,49.935,4.787] (dlqr on the rig-fitted model, Q = diag(2,0.05,20,0.2), R = 0.05). Predictor, dead-band compensation, boundaries unchanged. Backup: backup/main_v6_before_fittedK_*.c.
Sim (rig delay 20 ms): g 40 s x 10 rigs 10/10 hold >= 10 s (v1 gains 6/10), 0 E-stop. From the 4 real g catch states: 3/4 held with arm max 23-44 deg (v1 gains in sim: 2/4, failing the g3 slow catch like the rig, arm max 42-72 deg); the slow dth1 +1.1 catch (g5) still fails in sim.
| g6 | run_20261215_232716_g.log | **change 2: fitted K** | 7 catches (4.3-27.4 s), **every one lost in 0.2-0.7 s** (arm > 50 deg) | 2.1 s | - | no |

Change 2 result: WORSE on the rig, opposite to the sim. Trace of catch 1: u bangs between +12 and -12 V every 2-3 ticks (~20 Hz) from the first 20 ms, the pendulum never settles (13-17 deg), the arm is kicked back and forth, then runs to -50 deg. The higher gains (2.3x on th1, 2.2x on dth1), multiplied through the predictor, saturate on the rig. Recommendation: go back to hybrid_v1 (4/4 runs ended balanced). If tighter arm control is still wanted later, try a moderate step (e.g. K [-2.643,-1.373,32.096,3.075], sim 10/10) instead.

Reverted to hybrid_v1 (main.c copied from releases/hybrid_v1; fitted-K version kept as backup/main_v6_fittedK_reverted_*.c).
Flashed hybrid_v1 back at 23:30 (binary identical to releases/hybrid_v1).
| g7 (v1 again) | run_20261215_233142_g.log | 3 (10.4 s and 11.1 s lost after 0.2-0.3 s by arm > 50 deg; 21.2 s held) | held until s | 19.5 s | pend rms 1.50, arm rms 11.5 (max 21.7) | no |
Hybrid v1 on the rig: 5/5 runs ended balanced, 0 E-stops; 6 of 11 catches lost (all by the 50 deg arm switch-back), every run recovered automatically.

## Hybrid v2 attempt: capture energy window (user: keep working until it is done)
Held vs lost catches on the rig (hybrid v1, 10 catches; E = 0.5*dth1^2/w0sq + cos th1 - 1, 0 = exactly enough to reach upright):
- held (5): E +0.029, +0.054, +0.052, +0.054, -0.006
- lost (5): E -0.027, +0.001, -0.040, -0.030, +0.092
Lost catches came in short of energy (E < -0.01: the LQR has to lift the pendulum the last few degrees, the arm runs 50 deg) or with too much (+0.092). Every held catch had E between -0.006 and +0.054.
**Change 3:** capture_ready also requires -0.01 < E < +0.07 (CAPTURE_E_MIN/MAX). Everything else = hybrid v1. Backup: backup/main_v6_before_ecap_*.c.
Sim, g 40 s x 10 rigs (SIMULATION ONLY): delay 15/20/25 ms -> v1 6/6/5 of 10 rigs hold >= 10 s; with the window 8/8/7. 0 E-stops. On the rig only ~9% of arrivals within 18 deg fall in the window, so catches will be rarer but better.
| g8 | run_20261215_233550_g.log | **change 3: energy window** | 2 catches (19.9 s, 28.7 s), both lost after 0.2/0.5 s (arm > 50 deg) | 0.7 s | - | no |

Change 3 result: no better. Catch 1 had E = +0.006 (inside the window) and was lost exactly like the v1 losses, so energy at hand-over is NOT what separates held from lost; the 10-catch pattern was chance. Trace (lost vs held, similar states): in both the LQR first brakes the arriving pendulum (dead-band compensation turns a small net command into ~6-8 V) and then drags it the last ~13 deg with a steady ~6 V push; the arm accelerates the whole time (4 rad/s, lost: 2 -> 49 deg in 0.25 s; held: 2.5 rad/s, recovered). The arm needs more damping during the catch.
Reverted change 3 (backup/main_v6_ecap_reverted_*.c).
Sim search (rig model, 20 ms delay, g 40 s x 10 rigs; metric: rigs holding >= 10 s and number of catches needed): only the arm-velocity gain K1 helps robustly. K1 -0.8 (v1): 6/10 hold, 93 catches. K1 -1.2: 10/10 (15 ms), 10/10 (20 ms), 7/10 (25 ms), 28-65 catches. K1 -1.4: 9/10/6; K1 -1.8: collapses (0-1/10). Arm-angle gain K0 -2.5 or -3.5: 9/10 then 1/10 (sensitive). Smaller dead-band comp 4.5/3.5 V: 0/10. Arm fallback 62 deg: 8/10.
**Change 4:** K1 -0.8 -> -1.2 (everything else = hybrid_v1).

### Change 4 (K1 -1.2) on the rig
| Run | Log | Catches | Final hold | Balanced | Steady state (after 1 s) | E-stop |
|---|---|---|---|---|---|---|
| g9 | run_20261215_234424_g.log | **1 (16.1 s), held first time** | 24.2 s until s | 24.2 s | pend rms 0.70 (max 3.6), **arm rms 4.2 (max 14.4)** | no |
(v1 for comparison: pend rms ~1.5, arm rms 11-12, max 22-27; first catch held in 1 of 5 runs.)
| g10 | run_20261215_234549_g.log | **1 (4.1 s), held first time** | 36.1 s until s | 36.1 s | pend rms 0.96 (max 5.0), arm rms 5.8 (max 13.7) | no |
| g11 | run_20261215_234708_g.log | **1 (13.5 s), held first time** | 26.6 s until s | 26.6 s | pend rms 1.04 (max 4.6), arm rms 6.1 (max 17.8) | no |
Change 4 on the rig: 3/3 runs caught on the FIRST try and balanced until stopped (24-36 s), 0 E-stops, arm rms 4-6 deg (v1: 11-12). Saved as releases/hybrid_v2.
| g12 (push test, 60 s) | run_20261215_234908_g.log | 1 (5.8 s), held first time | 54.7 s until s | 54.7 s | pend rms 1.10 (max 4.8), arm rms 6.2 (max 15.2) | no |
Push test g12: no push visible in the log. Largest pendulum excursions after settling: 3.8 deg (2-3 s, 14-15 s), 3.9 deg (18-19 s), 4.8 deg (21-22 s); v2 runs without pushes reach 3.6-5.0 deg, so these cannot be told apart from normal motion. Asked the user whether and when they pushed. Arm sits off-center while balancing: range about -5 to +15 deg (mean positive).
User confirmed: no push in g12, so g12 is an undisturbed 54.7 s hold. Push test still to do.
| g13 (push test 2, 60 s) | run_20261215_235111_g.log | 2 (22.7 s lost after 0.2 s; 55.1 s lost after 1.0 s), both by arm > 50 deg | none (stopped in SWINGUP) | 1.3 s | - | no |
g13: it never settled, so no push was possible. Catch 1 came in slow (dth1 -2.9 at capture): the LQR drove the arm steadily to -50 deg while the pendulum crossed upright and kept going at -1.6 rad/s (same pattern as the v1 losses). Between catches (23-55 s) the pendulum passed within 2 deg of upright in almost every 3 s window but too fast to capture. Catch 2 came in fast (dth1 +5.6): growing arm oscillation, about 1.5 Hz, arm 23 -> 43 -> 32 -> 55 deg, lost at 1.0 s. Hybrid v2 so far: first catch held in 4 of 5 runs.
| g14 (push test 3, 60 s) | run_20261215_235332_g.log | 9 catches, see below | 3.3 s until s | 19.8 s | - | no |

g14 events found in the log (disturbance = pendulum acceleration not explained by gravity + arm coupling, model residual in rad/s^2; undisturbed balancing stays under ~100):
- 5.3 s catch held; 7.8 s: sharp disturbance (residual 501), pendulum thrown to 46 deg at 12.7 rad/s -> arm hit -51 -> SWINGUP. Not recoverable from 46 deg (fallback is 35).
- 10.7 s slow catch (dth1 -1.5) lost in 0.2 s; 32.8 s catch lost in 0.7 s; 33.5 and 33.6 s re-captures with arm already at 39 deg moving out at 4 rad/s, lost in 0.1 s each (capture allows |th0| < 40, fallback at 50: too close); 34.7 s fast catch lost in 0.3 s.
- 40.0 s catch held 10.5 s. 46.3-46.8 s: disturbance (residual ~150-166), pendulum to 12.5 deg, arm swung -45/+43 -> RECOVERED, settled by ~48.3 s. 50.4 s: sharp disturbance (residual 509), pendulum 13 deg at 6.2 rad/s -> arm hit -50.5 -> SWINGUP.
- 50.6 s re-capture with arm at -37.5 deg; residual stayed 300-400 for 2 s (looks like sustained contact), pendulum fell at 52.6 s.
- 57.1 s catch held 3.3 s until s.
Waiting for the user to confirm when they pushed.
User confirmed: the disturbances at 7.8 s, 46.3-46.8 s and 50.4 s were their taps (the 50.6-52.6 s contact was part of it).

## After hybrid v2: catch reliability
Rig tally for v2 (g9-g14, catches straight from swing-up, i.e. not counting the 3 re-catches with the arm already at 37-39 deg): 7 held, 5 lost (g13 x2, g14 at 10.7, 32.8, 34.7 s).
Capture arm limit 40 -> 20 deg (all 32 normal captures had |th0| < 10; the 3 wide ones came right after a fallback and failed): sim, 10 rigs, delay 15/20/25 ms: 9/7/7 hold vs v2 10/10/7. No sim support, not applied.
Sim, 30 NEW rigs (seeds 401-430), 40 s g each, rigs holding >= 10 s / total catches needed:
| K | 15 ms | 20 ms | 25 ms |
|---|---|---|---|
| v2 [-1.5,-1.2,22,2.2] | 26/30, 99 | 26/30, 94 | 19/30, 158 |
| [-1.5,-1.2,22,2.0] | 29/30, 63 | 29/30, 55 | 21/30, 108 |
**Change 5:** K3 (pendulum-velocity gain) 2.2 -> 2.0. Backup: backup/main_v6_before_K3_*.c. Everything else = hybrid v2.
| g15 (change 5, K3 2.0, 60 s) | run_20261215_235830_g.log | 2 (41.6 s lost after 1.1 s; 49.4 s lost after 3.8 s), both by arm > 50 deg | none | 4.9 s | stretch 2: pend rms 8.7 (max 15.4), arm rms 29.1 (max 49.8) | no |
Change 5 result: WORSE on the rig. Stretch 2 is a sustained ~1.25 Hz oscillation, arm swinging +/-35-45 deg and pendulum +/-8-13 deg, until the arm reaches 50 deg. Never seen with K3 2.2 (v2 steady state: arm rms 4-6). Less pendulum-velocity damping leaves this mode under-damped on the rig; the sim did not show it (third time the sim was wrong about a gain change). Reverted to hybrid_v2 (main.c copied from releases/hybrid_v2; K3 2.0 kept as backup/main_v6_K3_reverted_*.c).
(First capture at 41.6 s is a swing-up delay, unrelated to K3.)
Flashed hybrid_v2 back 16 Dec 00:00 (binary identical to releases/hybrid_v2).

**Change 6:** K1 (arm-velocity gain) -1.2 -> -1.4, continuing the only direction that worked on the rig (-0.8 -> -1.2). Sim (10 rigs, earlier search): 9/10/6 hold at 15/20/25 ms; collapses near -1.8. Backup: backup/main_v6_before_K1_14_*.c. Everything else = hybrid_v2. Judge on 3 runs of g 60 s with no pushes.
(Handoff for a new chat written: HANDOFF_SESSION2.md.)
| g16 (change 6, K1 -1.4, 60 s) | run_20261216_000507_g.log | 2 (6.4 s lost after 1.7 s; 13.9 s held) | 46.7 s until s | 48.3 s | pend rms 2.82 (max 8.4), arm rms 9.8 (max 35.1) | no |
Change 6 result: WORSE balance quality. Catch 1 lost with a large oscillation (pend rms 10, arm rms 30). The 46.7 s hold has a persistent ~1.6 Hz wobble the whole time: pendulum rms 2-4 deg, arm rms 8-12 deg in every 5 s window (v2: pend 0.7-1.1, arm 4-6). K1 -1.2 is near the best on this rig; -1.4 is past it. Reverted to hybrid_v2 after one run (the wobble is clear), backup/main_v6_K1_14_reverted_*.c.

**Change 7:** CAPTURE_ARM_DEG 40 -> 25 (on hybrid_v2). Rig evidence: all 32 normal captures had |th0| < 10 deg; the 3 re-catches right after a fallback with the arm at 37-39 deg all failed (0.1-2 s). Only blocks those doomed re-catches; swing-up then keeps pumping until the arm is back near center. Backup: backup/main_v6_before_caparm_*.c.
| g17 (change 7, capture arm 25, 60 s) | run_20261216_000918_g.log | 4 (18.6 s lost 0.4 s; 23.2 s held 31.5 s; 56.7 s lost 0.3 s; 58.9 s held until s) | 1.4 s until s | 33.6 s | stretch 2: pend rms 0.99, arm rms 6.4 | no |
g17 notes: every capture had |th0| < 3.1 deg, so change 7 never blocked anything and there were no edge re-catches this run (re-captures came 2-4 s after each fallback, arm back near center). The 31.5 s hold ended from calm balancing (pend within 1 deg, arm 0-10 deg): at 54.45 s the pendulum suddenly tipped to -4.4 deg at -1.2 rad/s with the arm almost still (model residual ~160, a disturbance), the LQR ran the arm out to +50 deg at 5.6 rad/s while the pendulum sat at +8 deg -> SWINGUP at 00:10:12.81. Also seen in calm balancing: u flips between about -6 and +5.6 V every few ticks (dead-band compensation switching sign around |u| = 0.05 V).
User confirmed: the rig got bumped at ~00:10:12 (g17, 54.45 s), so the end of the 31.5 s hold was an outside disturbance, not the controller.
| g18 (change 7, 60 s) | run_20261216_001411_g.log | 5 (7.4 s lost 0.2; 11.7 s held 9.4; 23.9 s lost 0.2; 27.6 s lost 0.3; 29.4 s held until s) | 30.9 s until s | 41.0 s | stretch 5: pend rms 0.91, arm rms 6.6 | no |
Change 7 decision: kept. In g17 + g18 all 9 captures had |th0| < 4 deg, so it never blocked a catch and cannot have hurt; it only removes the failing edge re-catches seen in g14.

### Catch speed decides (hybrid_v2 K, g9-g18 without g15/g16, 21 catches with |th0| < 10)
| |dth1| at capture | held (>2 s) | lost |
|---|---|---|---|
| < 3.5 rad/s | 2 | 6 |
| 3.5 - 5.0 | 8 | 2 |
| > 5.0 | 1 | 2 |
Slow arrivals at the 17-18 deg boundary are short of energy (E = 0.5 dth1^2/w0sq + cos th1 - 1 < ~+0.01 for |dth1| < 3.5): the LQR must lift the pendulum the last degrees and the arm runs to 50 deg. (The earlier energy window, change 3, used E > -0.01 with the old K1 -0.8; this is a different threshold on a different controller.)
**Change 8:** capture also requires E > +0.01 (CAPTURE_E_MIN 0.01, no upper limit: CAPTURE_E_MAX 10). On hybrid_v2 + change 7. Backup: backup/main_v6_before_emin_*.c.
| g19 (change 8, E > 0.01, 60 s) | run_20261216_003055_g.log | **1 (26.7 s), held** | 33.8 s until s | 33.8 s | pend rms 0.92 (max 2.8), arm rms 6.6 (max 13.0) | no |
g19: before the catch, the energy floor turned down 3 slow arrivals inside the old capture region (3.5 s: E +0.005, 20.8 s: E -0.037, 22.4 s: E -0.014) - the kind that were lost 6 of 8 times. The other arrivals were too fast (E +0.14..+0.52, swinging through upright). Catch at 26.7 s with E +0.048 held cleanly. Time to first catch is set by swing-up arriving with the right energy, not by the stabilizer.

## Time to balance (user: the stabilizing must not take long)
Settling time after a catch that holds (|th1| < 3 deg and |th0| < 15 deg for 1 s), rig: g9 0.74, g10 1.34, g11 1.50, g12 2.78, g17 3.93, g18 1.49 / 1.93, g19 0.84 s. The stabilizer itself settles in ~1.5 s (0.7-3.9).
Time from g to the first catch that holds: 16.1, 4.1, 13.5, 5.8, 23.2, 11.7, 26.7 s. This is the slow part, and it is swing-up: most arrivals at the top come too fast (g19: E +0.14..+0.52).
Cause found in the logs: during swing-up the energy estimate is not conserved over a swing. From bottom speed vs the turning angle of the same half-swing, the implied w0sq is 78-101 (median ~83) in 5 runs, against 107.6 from the free swing. So at the bottom (17 rad/s) the swing-up's E reads ~0.3 too low, it keeps pumping, and the pendulum arrives over-energetic.
Sim check of energy-removal strength (K_E_OVER 1/2/3, 30 rigs): no difference (the sim does not have this bias).
**Change 9:** swing-up energy uses SWING_W0SQ_KE 86 for the kinetic term (swing-up only; capture energy floor, LQR and predictor still use pendW0sq 107.6). On top of changes 7 and 8. Backup: backup/main_v6_before_swingke_*.c.
| g20 (change 9, SWING_W0SQ_KE 86, 60 s) | run_20261216_003558_g.log | 1 (**56.6 s**), held | 3.5 s until s | 3.5 s | pend rms 1.43, arm rms 6.1 | no |
Change 9 result: WORSE, overcorrected. The swing now mostly falls SHORT: turning points ~57-64 deg from upright (median, every 5 s window from 5 s to 55 s), only 5 arrivals within 18 deg in 56 s (2 slow ones turned down by the energy floor, E -0.013/-0.007; 2 too fast). With 107.6 the swing overshoots, with 86 it undershoots.
**Change 10:** SWING_W0SQ_KE 86 -> 96 (between the two). Backup: backup/main_v6_before_ke96_*.c. If not better than 107.6 (g19: first held catch 26.7 s; v2 runs 4-23 s), revert to 107.6.
| g21 (change 10, SWING_W0SQ_KE 96, 60 s) | run_20261216_004030_g.log | **1 (4.0 s), held** | 56.2 s until s | 56.2 s | pend rms 1.05 (max 5.0), arm rms 5.8 (max 16.4) | no |
| g22 (change 10, 60 s) | run_20261216_004636_g.log | 3 (3.7 s lost 0.3 s; 27.5 s lost 0.3 s; 36.4 s held) | 24.1 s until s | 24.7 s | pend rms 0.82 (max 4.2), arm rms 8.0 (max 20.7) | no |
g22: the two lost catches came in at |dth1| 3.78 and 3.58 (just above the energy floor, E ~+0.02/+0.01); the held one at 5.13. After the first fallback it took 24 s to catch again.
| g23 (change 10, 60 s) | run_20261216_004938_g.log | 2 (16.1 s lost 0.3 s; 38.2 s held) | 22.0 s until s | 22.3 s | pend rms 1.14 (max 5.7), arm rms 6.7 (max 15.4) | no |
Change 10 decision: kept. First capture 4.0 / 3.7 / 16.1 s (v2 with 107.6: 4.1-22.7 s, median ~10); first catch that holds 4.0 / 36.4 / 38.2 s. Swing-up reaches the top sooner, but catches are still lost (g22, g23: 3 of 5 lost, at |dth1| 3.6, 3.8, 5.0) and each loss costs ~20 s to get back.
All lost catches start at the 17-18 deg capture edge.
**Change 11:** CAPTURE_ANGLE_DEG 18 -> 12 (hand over closer to upright: smaller error for the LQR, less arm travel; with the right energy the pendulum still passes 12 deg, and |th1 + dth1/w0| < 0.25 still holds there). Sim, 30 rigs, 20 ms delay (sim only): hold >= 10 s 23/30 vs 21/30, catches needed 26 vs 45, median time to the long hold 10.3 vs 15.0 s. Backup: backup/main_v6_before_capang_*.c.
| g24 (change 11, capture 12 deg, 60 s) | run_20261216_005304_g.log | **1 (37.2 s), held first time** | 23.0 s until s | 23.0 s | pend rms 0.73 (max 1.8), arm rms 6.4 (max 14.7) | no |
g24: the catch held first time with the cleanest settle yet. But it took 37 s: the 8 earlier passes near upright came every ~5 s and were too fast (z -21..-46 deg, E +0.15..+0.53), one fell short (E -0.014, peaked at 14.9 deg). The bottleneck is now swing-up energy removal.
Why removal does not work: with E above target the stroke is K_E_OVER*(E_target - E); at E = +0.15 that is -0.135 -> arm target amplitude ~6 deg -> SWING_KP 50 V/rad * 0.1 rad = ~5 V, inside the 5.7 V motor dead band. So small over-energies are never removed.
**Change 12:** when E is more than 0.03 above the target, the energy-removing stroke is at least 0.25 (arm target ~11 deg, ~10 V, above the dead band): SWING_STROKE_OVER_MIN 0.25. Change 11 kept. Backup: backup/main_v6_before_overmin_*.c.
Change 12 sim check (30 rigs, 20 ms, SIMULATION ONLY): hold 23/30 both, catches 26 both, first capture median 11.8 s vs 9.5 s without it (slightly slower; the sim has no swing-up energy bias). Rig decides.
| g25 (change 12, removal stroke min, 60 s) | run_20261216_005617_g.log | **1 (1.8 s), held first time** | 58.4 s until s | 58.4 s | pend rms 0.61 (max 2.1), arm rms 3.9 (max 9.9) | no |
Saved as releases/hybrid_v3 (changes 7, 8, 10, 11, 12 on hybrid_v2), with test_g25_best_run.log.

## Hybrid v3 balance quality (user: make the balance perfect)
g25 after 2 s: arm mean +0.76 deg, rms about the mean 3.77; pendulum mean +0.23, rms 0.56. No drift (arm 1-s means -1.8..+2.7). What remains is one small steady wobble at ~0.9 Hz in both arm and pendulum. The LQR output sits on the dead-band compensation: |u| > 5 V in 91% of samples, sign flips ~47 per second.
Smooth compensation ramp instead of the step at 0.05 V (sim, b from 3 deg, 20 rigs, SIMULATION ONLY): ramp 0.5 V same as now; 1 V and 2 V worse (arm rms up to 23 deg). Not applied. The sim's arm rms (7.9 without backlash, 1.6 with 2.5 deg) does not match the rig (3.8), so it cannot judge this wobble.
Likely cause: gearbox backlash (2-3 deg) + motor dead band; a small limit cycle like this is typical with both.
| g26 (hybrid_v3 repeat, 60 s) | run_20261216_010219_g.log | **1 (14.0 s), held first time** | 46.2 s until s | 46.2 s | pend rms 0.67 (max 1.9), arm rms 5.0 (max 12.0) | no |
| g27 (hybrid_v3 repeat) | run_20261216_010446_g.log | 2 (5.5 s lost after 1.3 s; 14.5 s lost after 0.7 s) | stopped with s at ~27 s | 2.0 s | - | no |
g27 INVALID: the user found a loose bolt on the rig during the run; stopped with s at 01:05:13. Both catches lost to the arm fallback, likely from the loose bolt. Not counted. Rerun after the fix.
| g27b (hybrid_v3 repeat after the bolt fix, 60 s) | run_20261216_010656_g.log | 1 (**56.7 s**), held | 3.8 s until s | 3.8 s | (only 3.8 s: pend rms 1.39, arm rms 10.1, includes settling) | no |
g27b: swing-up took 56.7 s. 11 passes within 18 deg before the catch: 6 slow (|dth1| 3.0-3.7 at 18 deg) that peaked 10-12 deg from upright, just short of the 12 deg capture angle (energy slightly below upright, E ~ -0.02), and 5 too fast (6.7-9.7 rad/s). Swing peaks otherwise ~50-60 deg from the top in every 6 s window. With the 12 deg capture and the energy floor, the swing-up energy target (SWING_E_TARGET 0.015) is now a little low: arrivals stall just below the top.
**Change 13:** SWING_E_TARGET 0.015 -> 0.04 (aim slightly over the top so arrivals reach the 12 deg capture with E > +0.01). Backup: backup/main_v6_before_etarget_*.c. hybrid_v3 stays saved.
| g28 (change 13, SWING_E_TARGET 0.04, 60 s) | run_20261216_011032_g.log | 2 (5.1 s held 20.9 s; 36.8 s held 21.9 s), both ended by arm > 50 deg with no touch | none (SWINGUP at s) | 42.8 s | pend rms 2.87 (max 14.5), arm rms 10.8 (max 49.8) | no |
g28: swing-up fast again (first catch 5.1 s), but BALANCE IS MUCH WORSE THAN BEFORE THE BOLT FIX, and change 13 only touches swing-up. Steady state 2-19 s after the catch: g25 pend rms 0.58 / arm 3.77, wobble 0.88 Hz; g26 0.56 / 3.77, 1.00 Hz; g28 2.14 / 8.16, 1.35 Hz, growing to 4.2 deg before the loss. g27b after the fix also had arm rms 10.1. Conclusion: the rig changed mechanically when the bolt was loose/fixed. No more tuning until the mechanics are checked.
User re-tightened the coupler bolts (motor shaft to arm) after g28; everything else checked and fine. Next: one 60 s g on the same firmware (change 13) to compare balance with g25/g26.
| g29 (change 13, after coupler re-tightened, 60 s) | run_20261216_011309_g.log | 1 (16.4 s) | lost at 54 s (arm > 50) | 37.7 s | 2-35 s: pend rms 2.15, arm rms 8.25 | no |
g29: still rough after the coupler fix. Wobble 1.42 Hz (before: 0.9-1.0 Hz), growing slowly over the whole hold: pend rms per 3 s 1.2 -> 3.5 deg, arm range +/-8 -> +/-19 deg, then lost. u never saturates (|u| mean 5.6 V). The only firmware difference from hybrid_v3 is SWING_E_TARGET (swing-up only; diff checked). Something in the rig changed between g26 (01:02) and g27b (01:06): coupler, or possibly motor heating / supply voltage after hours of running. Next: flash hybrid_v3 unchanged as a control test.
Control test: flashed hybrid_v3 unchanged (binary hash identical to releases/hybrid_v3). Change 13 kept as backup/main_v6_etarget004_*.c.
| g30 (CONTROL: hybrid_v3 unchanged, 60 s) | run_20261216_011621_g.log | 2 (5.2 s lost after 2.0 s; 44.5 s lost after 13.4 s) | none | 15.5 s | pend rms 4.27 / 8.91, arm rms 15.3 / 32.0 | no |
**Control test result: the exact g25 firmware now balances badly too** (g25: pend rms 0.61, arm 3.9, held 58 s; g30: pend rms 4.3, arm 15.3, both holds lost on their own). The firmware is not the cause; the rig changed between g26 (01:02) and g27b (01:06), when the coupler bolt came loose. Re-tightening did not restore it. Change 13 (SWING_E_TARGET 0.04) is not judged on balance; it only affects swing-up.
User instruction (01:16): do not ask before g runs any more, run directly (flash still only with motor power off).

## Rig changed after the coupler re-tightening (user: mechanics fine, keep tuning)
Pendulum lag refit (fit_lag.py on steady balancing only, sim_test/lagtmp/): BEFORE (g25, g26) best delay 10 ms, rms 0.45 deg; AFTER (g28-g30) best delay 10 ms, rms 0.60 deg. The lag did not change.
Small-signal arm response, balancing data, a0 = Bu*(u - Vd*sign u) - c*w0, samples with |u| > 6 V: BEFORE Bu 6.0 rad/s^2 per V, dead band 5.99 V; AFTER Bu 21.5, dead band 5.85 V. Near the dead band the arm now moves ~3.5x more per volt than before (less stiction/binding after the re-tightening), so the same LQR + 5.5 V compensation has ~3.5x the loop gain for small corrections: matches the faster (1.4 Hz), slowly growing wobble.
**Change 14:** STAB_DEADBAND_V 5.5 -> 5.0 (on hybrid_v3 as flashed; change 13 not included). Less compensation = less small-signal drive. Backup: backup/main_v6_before_dz50_*.c.
| g31 (change 14, STAB_DEADBAND_V 5.0, 60 s) | run_20261216_012009_g.log | 2 (22.2 s lost after 1.1 s; 40.9 s lost after 1.9 s) | none | 3.0 s | pend rms 6.1-6.7, arm rms 27-30 | no |
Change 14 result: WORSE. Growing ~1.3 Hz oscillation from the start (arm +/-30-36 deg with only 5-8 V), arm and pendulum in phase. Reverted (user asked to rerun hybrid_v3).
Full motor refit (fit_motor.py, output error): BEFORE (g25, g26) break-away voltage 5.76 V, 6 V x 80 ms pulse -> 2.2 deg; AFTER (g29-g31) break-away 5.43 V, same pulse -> 3.9 deg. The dead-band compensation (5.5 V) was 0.26 V BELOW break-away before and is now 0.07 V ABOVE it: every tiny LQR command now moves the motor, which explains the faster, growing wobble with v3 unchanged. 5.0 V (0.43 V below) was also bad (g31). Candidate: ~5.2 V (about the old 0.26 V margin).
User asked to rerun hybrid_v3 (g25 firmware): rebuilt, binary identical to the release.
| g32 (hybrid_v3 rerun, user request, 60 s) | run_20261216_012305_g.log | 3 (19.2 s held 5.4; 36.2 s held 1.1; 39.8 s held 16.1), all ended by arm > 50 deg | none | 22.5 s | pend rms 3.6-8.4, arm rms 12.9-35.2 | no |
g32 confirms g30: the g25 firmware no longer balances well on the rig as it is now.
| g33 (hybrid_v3 retry, 60 s) | run_20261216_012426_g.log | **1 (6.3 s), held first time** | 54.3 s until s | 54.3 s | pend rms 1.00 (max 5.7), arm rms 5.0 (max 20.5) | no |
g33: v3 balanced well again (2+ s after the catch: pend rms 0.85, arm rms 2.81, steady 0.7-0.9 per 5 s, no growth; wobble at 1.6 Hz). Same firmware as g30/g32 (bad) 3-8 minutes earlier: the rig is not constant right now (coupler settling after the re-tightening, or motor temperature). Need more runs before judging any change.

## Reducing the balance wobble (user request)
Rig not constant: judge each change on 3 runs, compare with v3 on the same evening (g30 4.3, g32 3.6-8.4, g33 0.85 deg pend rms).
**Change 15:** STAB_DEADBAND_V 5.5 -> 5.2 on hybrid_v3 (break-away now 5.43 V; old margin was 0.26 V). Backup: backup/main_v6_before_dz52_*.c.
| g34 (change 15, 5.2 V, run 1/3) | run_20261216_012834_g.log | 2 (17.7 s lost after 0.7 s; 29.3 s lost after 1.0 s) | none | 1.7 s | - | no |
| g35 (change 15, 5.2 V, run 2/3) | run_20261216_012948_g.log | **INVALID**: z was sent while the pendulum was still swinging (th1 169.6, dth1 2.3 right after z); at rest after the run it reads 165.6 instead of 180, so "upright" was 14.4 deg off. Both catches ran away in 0.2 s (arm -52 deg). | - | - | - | - |
Fix (tools only): tools/zero_when_still.py sends z only after 8 status lines with |dth1| < 0.03 and th1 spread < 0.3 deg. Use it for every zero from now on.
| g36 (change 15, 5.2 V, run 2/3 redo, zeroed when still) | run_20261216_013216_g.log | 1 (14.9 s, lost after 0.4 s) | - | 0.4 s | - | no |

### Catch arrival speed decides the hold (all catches since 01:04, E with w0sq 107.6)
Every catch with capture energy E >= 0.050 (|dth1| >= 3.9 rad/s at 11-12 deg) was lost within 2.0 s (7 of 7: 1.3, 0.7, 2.0, 1.1, 0.7, 1.0, 0.4 s).
Catches with E <= 0.041 held 1.1-54.3 s (median ~16 s), incl. g33 54.3 s at E 0.014.
So 5.2 V (g34, g36) was never tested fairly: all 3 of its catches were fast (E 0.070-0.078). Change 15 is set aside, not judged.
**Change 16:** back to hybrid_v3 (5.5 V) + CAPTURE_E_MAX 10 -> 0.045: do not hand over on a fast arrival, keep swinging and catch a slower one. Backup: backup/main_v6_dz52_setaside_*.c.
| g37 (change 16, E cap 0.045, run 1/3) | run_20261216_013457_g.log | 1 (21.8 s, E 0.042) | 38.6 s until s | 38.6 s | pend rms 3.1-4.7 per 5 s (slowly growing after 20 s), arm 11-16, 1.55 Hz, no saturation | no |
g37: the slower catch held, but it wobbles at 1.55 Hz with ~3.5 deg pend rms (g33: 0.85). Sustained, slowly growing oscillation without saturation = loop gain too high near the dead band (matches the motor refit).
**Change 17:** keep change 16, and STAB_DEADBAND_V 5.5 -> 5.2 (retest of change 15, now with fair catches). Backup: backup/main_v6_before_dz52b_*.c.
| g38 (change 17: E cap 0.045 + 5.2 V) | run_20261216_013723_g.log | 1 (7.1 s, E 0.032) | lost at 34.9 s (arm > 50) | 34.9 s | pend rms per 5 s 2.3 1.2 1.4 1.9 2.4 2.8 5.1 (2-30 s: 1.96), arm 8.1, 1.32 Hz | no |
g38 vs g37 (same E cap, 5.5 V): wobble lower (2-30 s pend 1.96 vs ~3.5, arm 8.1 vs ~12) and slower (1.32 vs 1.55 Hz), but it still grows until lost. Direction confirmed: less compensation = less wobble.
**Change 18:** STAB_DEADBAND_V 5.2 -> 5.0 with the E cap (g31 at 5.0 had only one slow catch, lost after 1.9 s; retest with fair catches). Backup: backup/main_v6_before_dz50b_*.c.
| g39 (change 18: E cap + 5.0 V) | run_20261216_013949_g.log | 2 slow catches (E 0.033, 0.039) | lost after 2.2 s and 1.6 s (arm > 50) | 3.8 s | pend rms 6.9-7.7, arm 28-33 | no |
Change 18 rejected: 5.0 V loses slow catches within 2 s (g31 and g39 agree). Back to 5.2 V (change 17), to repeat it twice before changing anything else. Backup: backup/main_v6_dz50b_rejected_*.c.
User asked to rerun the saved hybrid_v3 (01:41). Change 17 (E cap 0.045 + 5.2 V) saved as backup/main_v6_change17_ecap_dz52_*.c.
| g40 (hybrid_v3 rerun, user request) | run_20261216_014211_g.log | 2: 29.5 s fast (E 0.073) lost 0.3 s; 30.3 s slow (dth1 2.60) held | 29.8 s until s | 30.1 s | see below | no |
g40 detail: fast catch (dth1 -4.50) lost in 0.3 s, again matches the E pattern. Slow catch held to the stop: pend rms per 5 s 2.5 1.2 1.0 1.3 1.5 1.5 (2 s on: 1.37), arm 6.3, 1.19 Hz.

## Shortening the time to a held catch (user, 01:44: focus on this, not the wobble)
Pass analysis (sim_test/passes.py, runs g30-g40): most near-top passes are either well short (20-40 deg from upright, E -0.05..-0.2) or over the top (E 0.1-0.6). Few land in the catch window.
Energy change per half swing vs commanded arm stroke (sim_test/swing_steps.py, 543 half swings, turning-point energy cos(th1)-1):
  target 6-9 deg: dE -0.29 | 9-13 deg: -0.21 | 13-20 deg: +0.13 | 20-46 deg: +0.40
Strokes under ~13 deg lose energy (friction wins, the motor barely moves the arm: 3-6 deg actual). Near the target the law asks for small strokes (SWING_STROKE_MIN 0.08 = 3.6 deg), so the pendulum stalls 20-40 deg short until the stall logic raises pumpScale and it overshoots.
**Change 19:** SWING_STROKE_MIN 0.08 -> 0.35 (with pump ~0.8: ~13 deg, the break-even stroke). On change 17 (E cap 0.045 + 5.2 V). Backup: backup/main_v6_before_strokemin_*.c.
| g41 (change 19: SWING_STROKE_MIN 0.35, on change 17) | run_20261216_014602_g.log | 3: **5.2 s** held 22.8 s; 40.2 s held 2.0; 42.8 s held to s (17.3 s) | - | 42.1 s | pend rms 3.0-3.5 | no |
g41: first catch at 5.2 s (g38 same base without change 19: 7.1 s). Re-catch after the loss at 30.7 s took 12 s. Half swings still asked for only 9-13 deg in 14 of 27 cases (stroke x pump < 1): those still lose energy (dE -0.15); the approach crept 22 -> 25 -> 24 -> 16 -> 13 deg short before the catch.
**Change 20:** SWING_STROKE_MIN 0.35 -> 0.50 (~13-20 deg arm target). Backup: backup/main_v6_before_strokemin50_*.c.
| g42 (change 20: SWING_STROKE_MIN 0.50) | run_20261216_014757_g.log | 1 at **51.3 s**, held to s (9.1 s) | - | 9.1 s | pend rms 1.77 | no |
Change 20 REJECTED: the pendulum whirled over the top for most of 50 s (passes at E 0.3-0.5, 90+ over-the-top passes). Likely cause: the swing-up energy estimate is too low near the bottom at whirl speeds (filtered dth1; bottom-crossing E reads -0.3..-1.0 in logs), so E_err > 0 there and the 0.5 minimum stroke pumps a whirling pendulum. Back to change 19 (0.35).
| g43 (change 19 repeat: E cap + 5.2 V + stroke min 0.35) | run_20261216_014954_g.log | **1 at 7.6 s, first try** | 52.6 s until s | 52.6 s | pend rms per 5 s 2.1 0.7 0.4 0.0 0.0 0.0 0.0 1.4 1.0 0.7 0.5; arm rms 0.0-6.5 | no |
g43: from 11.7 to 28.6 s the pendulum reading did not change (0.0-0.1 deg), arm at 12.5 deg, u steady 5.5 V (motor stalled right at break-away).
**Saved as releases/hybrid_v4** (user: "save this one this is the best one").
| g44 (hybrid_v4 rerun) | run_20261216_015226_g.log | **INVALID**: the pendulum was not hanging down when z was sent (user). 3 'catches' each lost in 80 ms (arm -45..-48 deg). Stopped with s at 01:52:56. zero_when_still.py checks stillness only; it cannot tell if the pendulum is hanging. | - | - | - | - |
| g45 (hybrid_v4 rerun, pendulum down) | run_20261216_015347_g.log | 4 (8.3 s held 2.0; 26.5 s held 2.0; 37.3 s held 1.0; 38.9 s held 5.2), all lost at arm 50 deg | none | 10.1 s | pend rms 4.7-7.0, arm 17-26 | no |
g45: v4 did not repeat g43. All 4 catches were slow (|dth1| 2.8-3.7) and still lost within 5 s with a growing arm oscillation. hybrid_v4 record: g41 good, g43 very good, g45 bad. The run-to-run variation of the rig remains the main open problem.
| g46 (hybrid_v4 rerun) | run_20261216_015516_g.log | 2 (11.9 s, 53.8 s), both slow (|dth1| 3.2, 3.6), each lost after 2.1 s at arm 50 deg | none | 4.2 s | pend rms 6.9-8.2, arm 27-31 | no |
hybrid_v4 record: g41 good, g43 very good, g45 bad, g46 bad. The bad runs came right after g43 (17 s motor stall at 5.5 V); possible motor heating, not shown by the logs. Untested.

## Session 4 (16 Dec 2026): pole-placement stabilizer (PP) for the hybrid
Baseline: hybrid_v4 (LQR K = [-1.5, -1.2, 22, 2.2]). PP uses the same predictor, dead-band compensation (5.2 V), capture and fallback; only the 4 gains differ (key '2' selects PP; the board starts in LQR after every reset).
Design (sim_test/pp_design.py, LINEAR ANALYSIS, not hardware): rig-fit model (Bu 78.3, a 19.9, w0sq 107.6, coupling 0.70, bp 0.2), ZOH 5 ms; open-loop poles +10.27, -10.47, 0, -19.9 rad/s. K by Ackermann (checked against scipy place_poles). Each K is checked in the full firmware loop as a linear system: 20 ms arm->pendulum lag (3/4/5 ticks), 0.18 velocity low-pass, the 20 ms predictor, grid Bu +/-25%, a +/-25%, coupling +/-15%, w0sq +/-5%.
- LQR v4 on this model: 4-state poles -15.8 +/- 15.4j, -13.5, -2.1. In the full loop (lag + filter + predictor) the dominant oscillatory mode is -4.8 +/- 9.6j: 1.53 Hz, zeta 0.45 (the rig wobble is 1.2-1.6 Hz).
- Pole choice: pendulum pair wn 28 rad/s (2.7x the unstable pole 10.3), zeta 0.9; real pole -8; arm pole -2.1 (same slow arm return as the LQR). Faster pendulum poles push the gains up, and the rig rejected changes in that direction (K1 -1.4, g16). Lower gains (K3 ~1-2) gave more damping on paper, but the rig rejected K3 2.0 (g15), so designs with K3 < 1.6 were dropped.
- PP v1: K = [-1.414, -1.201, 26.334, 2.408]. Full loop: dominant mode 1.20 Hz, zeta 0.56 (LQR 1.53 Hz, 0.45). Stable for Bu x0.75/1/1.25 at 20 ms. Unstable only at 25 ms lag + arm damping -25% + coupling +15% (24/243 corners, same corners as the LQR). Linear catch from th1 10 deg, dth1 -2 rad/s: arm peak 5.7 deg (LQR 8.4), settles in 0.54 s (LQR 0.54).
- Rig simulator (sim_rig.c, SIMULATION ONLY, rough filter), 30 fresh rigs x 40 s g, rigs holding >= 10 s: 15/20/25 ms lag: LQR 21/21/24, PP v1 21/21/25, (PP A [-1.01,-1.12,25.16,2.29] 18/19/22, placeholder 16 at 20 ms).
**Change 21:** K_PP placeholder {-1.8,-1.0,26,2.6} -> {-1.414,-1.201,26.334,2.408} (PP v1). Backup: backup/main_v6_before_pp1_20261216_020036.c. Flashed 02:00. LQR mode unchanged (= hybrid_v4).
Rig runs, PP v1 (key 2, confirmed "Stabilizer: POLE_PLACEMENT" and "(POLE)" at the transition). User chose PP runs only, no LQR control run first. New script: sim_test/hold_stats.py (per-5 s stats of each STABILIZE stretch).
| Run | Log | Captures | Last hold | Total balanced | Balance quality | E-stop |
|---|---|---|---|---|---|---|
| p1 (PP v1, g 60 s) | run_20261216_020229_g.log | **1 at 20.7 s (th1 11.3, dth1 -2.78), held first try** | 39.5 s until s | 39.5 s | settle 0.45 s; after 2 s: pend rms 0.75 (mean +0.31), arm rms 7.05 (mean +4.69, so ~5.3 about the mean), wobble 0.83 Hz, no growth (pend rms per 5 s 1.67 0.65 0.70 0.75 0.85 0.95 0.62 0.73) | no |
Saved as releases/hybrid_pp_v1 (user, 02:05: p1 was good), with test_p1_run.log and README.
| p2 (PP v1, g 60 s) | run_20261216_020428_g.log | **1 at 20.65 s (th1 9.5, dth1 -3.45), held first try** | 39.5 s until s | 39.5 s | settle 5.3 s (pend over 3 deg until then); after 2 s: pend rms 1.00 (mean +0.31), arm rms 6.08 (mean +3.1), wobble 1.01 Hz, no growth (pend rms per 5 s 2.24 1.12 0.86 0.97 0.83 1.09 0.94 1.05) | no |
| p3 (PP v1, g 60 s) | run_20261216_020553_g.log | **1 at 3.17 s (th1 11.4, dth1 -3.06), held first try** | 57.0 s until s | 57.0 s | settle 0.79 s; after 2 s: pend rms 0.68 (mean +0.25), arm rms 9.06 (mean +8.3), wobble 1.51 Hz, no growth (pend rms per 5 s 1.83 0.75 0.84 0.82 0.87 0.52 0.51 0.72 0.66 0.66 0.20 0.20) | no |
p3: from 49.4 s to the stop (7.6 s) the arm reading did not change (13.2 deg), pendulum 0.2-0.5 deg, u mostly +5.4..+5.8 V: the motor stalled at break-away while the pendulum rested upright, as in g43 (LQR). The arm sits off-center during the whole hold (mean +8.3 deg; p1 +4.7, p2 +3.1).
PP v1 after 3 runs (p1-p3): 3/3 first catches held to the stop (39.5, 39.5, 57.0 s), time to the held catch 20.7, 20.65, 3.2 s, pend rms after 2 s 0.75 / 1.00 / 0.68, arm rms 7.1 / 6.1 / 9.1 (mostly a +3..+8 deg offset), no growing oscillation in any run.
LQR (hybrid_v4, same stabilizer settings except K) for comparison: g41 caught 5.2 s, held 22.8 s, pend rms 3.0-3.5; g43 caught 7.6 s, held 52.6 s; g45, g46: 6 catches all lost within 5.2 s (pend rms 4.7-8.2). Not run on the same evening as p1-p3 (user chose PP runs only), so the rig state may differ.
User (02:08): p3 is the best run; saved as releases/hybrid_pp_v1/test_p3_best_run.log (binary unchanged since p1, same release).

## Session 5 (16 Dec 2026): PID stabilizer for the hybrid
Baseline on the board before this: releases/hybrid_pp_v1 (key 1 LQR = hybrid_v4, key 2 PP v1).
**Old PID mode (key 3) was wrong-signed:** u = +(22 th1 + 10 int(th1) + 2.2 dth1) + (-1.5 th0 - 0.8 dth0), i.e. state feedback with -K. Linear model (pid_design.py, LINEAR ANALYSIS): 4-state pole at +60 rad/s, firmware-loop rho 1.21. Never run on the rig.
**Pendulum integral is structurally useless (linear model):** with xi = int(th1) the 5-state model has controllability rank 4. The plant gives dth1 + bp th1 - w0sq int(th1) - Kp dth0 = const for ANY input (integrate th1'' + bp th1' - w0sq th1 = Kp dth0'), so the xi mode stays at s = 0 (z = 1.000000 in the firmware loop for all gains). The only steady effect of KI on th1 is an arm offset: KI 10, catch at th1 11 deg / dth1 -3 rad/s -> arm settles +10.5 deg; a pendulum zero error b makes xi ramp at b per s to the clamp. Also: a pendulum zero error b alone gives an arm offset KP_PEN*b/|KP_ARM| = 14.7 b (0.3 deg -> +4.4 deg arm): a likely cause of the +3..+8 deg arm offset in p1-p3.
User decision (02:1x): integral on the ARM angle instead (controllable, rank 5): pendulum PD + arm PID.
Design (pid_design.py, pid_scan.py, pid_arm_scan.py; LINEAR ANALYSIS of the full firmware loop: 15/20/25 ms lag, 0.18 velocity filter, 20 ms predictor, integrator; grid Bu/a +/-25%, coupling +/-15%, w0sq +/-5%):
- Successive loop closure: pendulum PD alone (arm gains 0, KP_PEN 22, KD_PEN 2.2) leaves a real unstable pole at +1.6 rad/s and one at 0 (the arm walks away while the pendulum stays up), so the arm loop is required and its gains are negative (non-minimum-phase outer loop). Arm PD scan with KD_ARM -0.8 had fewer unstable corners but a 0.85 Hz zeta 0.36 mode; the rig strongly preferred KD_ARM -1.2 (change 4), so KD_ARM -1.2 kept.
- Arm integral KI_ARM: -0.3 / -0.6 / -1.0 move the slowest pole to -0.23 / -0.65 / -0.87 rad/s (complex at -1.0); the 1.5 Hz loop mode is unchanged (zeta 0.45). KI -0.6 chosen (real, ~1.5 s time constant, no slow oscillation for stiction to excite). Clamp 1.0 rad*s (|KI xi| <= 0.6 V, enough for a pendulum zero error up to ~1.5 deg). Anti-windup: clamp + conditional integration (not while saturated or in the arm soft-limit zone) + reset at capture/b/mode change.
- PD candidates (all with KI -0.6), unstable grid corners (all at 25 ms only) / loop zeta_min / sim_rig rigs holding >= 10 s at 15/20/25 ms (SIMULATION ONLY, 30 rigs, seeds 401-430):
  | PD [KP_ARM, KD_ARM, KP_PEN, KD_PEN] | linear | sim_rig |
  |---|---|---|
  | LQR v4 reference (no integral) | 24/243, 0.45 @ 1.53 Hz | 21/21/24 |
  | A [-1.5, -1.2, 22, 2.2] + KI -0.6 | 24/243, 0.45 @ 1.52 Hz, Bu +/-25% stable | 21/22/24 |
  | B [-1.2, -1.2, 22, 2.6] + KI -0.6 | 20/243, 0.40 @ 1.32 Hz | 13/18/22 (KI 0: 14/18/20) |
  | C [-1.5, -1.2, 22, 2.6] + KI -0.6 | 19/243, 0.37 @ 1.32 Hz | 13/18/21 |
  | D [-1.2, -1.2, 22, 2.2] + KI -0.6 | 24/243, 0.48 @ 1.50 Hz | 21/21/22 |
  | E = A with KI -1.0 | 24/243, 0.45 @ 1.51 Hz | 21/21/22 |
  | old gains sign-fixed [-1.5, -0.8, 22, 2.2], KI 0 | 9/243, 0.36 @ 0.85 Hz | 10/12/16 |
  KD_PEN 2.6 is what hurts B and C in the sim. Chosen for the first rig setting: **A** (P and D gains = rig-proven LQR v4, so the integral is the only new element on the rig). D is the next candidate.
**Change 22:** CTRL_PID rewritten: u = -(KP_ARM th0 + KD_ARM dth0 + KP_PEN th1 + KD_PEN dth1 + KI_ARM xi), xi = int(th0), PID v1 = A, same predictor and dead-band compensation as LQR/PP; key 3 prints the gains; tools/furuta_serial.py no longer blocks key 3. Backup: backup/main_pp1_before_pid_20261216_021518.c. LQR (key 1) and PP (key 2) unchanged.
Flashed change 22 (PID v1 = A) at 02:19, build/code_test_hybrid.bin sha256 A1553A7A...F14D. Serial session restarted (terminal tab). Next: rig runs with key 3 (check the reply prints the PID gains).
PID rig runs (key 3 confirmed: reply "Stabilizer: PID (arm PID + pend PD) KP_ARM -1.50 KD_ARM -1.20 KI_ARM -0.60 KP_PEN 22.00 KD_PEN 2.20", transition "(PID)").
| Run | Log | Captures | Last hold | Total balanced | Balance quality | E-stop |
|---|---|---|---|---|---|---|
| q1 (PID v1 = A, g 60 s) | run_20261216_022039_g.log | **1 at 24.6 s (th1 -11.7, dth1 3.65), held first try** | 35.5 s until s | 35.5 s | settle 2.05 s; after 2 s: pend rms 1.67 (mean +0.45), **arm mean -0.03** rms 6.10, wobble 1.49 Hz; pend rms per 5 s 3.28 1.08 0.81 0.96 1.00 1.55 2.94, arm rms 13.1 3.4 2.8 3.5 4.9 5.8 10.5 (growing in the last 15 s) | no |
q1: the arm offset is gone (mean -0.03 deg; PP p1-p3 +3.1..+8.3), first catch held to the stop. But the wobble grew over the last 15 s (pend rms 0.8 -> 2.9, arm range +/-5 -> -18..+25). One run: not judged yet.
Serial session had died between q1 and q2 (app restart); restarted at 10:43, which reset the board (LQR mode): z, h (ON), 3 (PID gains confirmed) sent again. ~8 h gap since q1: rig cold.
| q2 (PID v1 = A, g 60 s) | run_20261216_104344_g.log | 1 at 39.8 s (th1 -12.0, dth1 3.48) | lost after 3.0 s (arm 50.3 deg) | 3.0 s | pend rms 6.4, arm rms 23.4, arm range -36..+48, never settled | no |
q2: no re-catch in the remaining 17 s.
q2 detail (D-lines): after the catch a growing oscillation, period ~0.8 s (~1.2 Hz), arm and pendulum in phase, arm +/-10 -> +/-50 deg in 3 s, u +/-5.5..8.6 V (not saturated until the last swing). Same shape as the LQR losses g31/g39/g45/g46. In 3 s the arm integral can contribute at most ~0.6*0.3*0.1 ~ 0.02-0.05 V, so this loss does not point at the integral; rig state (cold after 8 h) unknown.
| q3 (PID v1 = A, g 60 s) | run_20261216_104720_g.log | 2: 8.5 s (th1 4.9, dth1 -3.21) lost after 1.4 s; 31.8 s (th1 -12.0, dth1 2.66) lost after 25.5 s | 25.5 s, lost (arm 51.3 deg) | 26.9 s | stretch 2 after 2 s: pend rms 3.59 (mean +0.30), arm mean -0.06 rms 12.5, wobble 1.53 Hz, never settled; pend rms per 5 s 2.75 2.52 3.16 3.45 4.78 (growing) | no |
PID v1 (A) after 3 runs (q1-q3): time to first catch 24.6 / 39.8 / 8.5 s; holds 35.5 s (to s), 3.0 s, 1.4 s + 25.5 s. Arm mean -0.03 / - / -0.06 deg: the arm integral removed the offset in every hold that lasted. All holds show a growing 1.2-1.5 Hz arm+pendulum oscillation (q1 only in its last 15 s). The integral cannot drive it: at 1.5 Hz with arm +/-15 deg, xi swings only ~0.03 rad*s -> ~0.02 V. Same failure shape as LQR g31/g39/g45/g46 on "bad rig" evenings. q2-q3 ran 8 h after q1 with no LQR/PP control run today, so PID vs LQR/PP cannot be judged yet.
| c1 (CONTROL: PP v1, key 2 confirmed "Stabilizer: POLE_PLACEMENT", g 60 s) | run_20261216_104943_g.log | **0 catches** | - | 0 s | - | no |
c1: swing-up never handed over. The pendulum passed within 1 deg of upright in every 10 s window from 10 s on (closest per 10 s: 12.6, 0.3, 0.4, 0.9, 0.0, 0.2 deg), i.e. arrivals too fast (refused by the capture E cap 0.045), like g42. Swing-up only: says nothing about the stabilizer. Control run to be repeated.
| q4 (PID v1 = A, g 60 s, user chose PID again instead of a 2nd control run) | run_20261216_105111_g.log | 1 at 22.3 s (th1 11.7, dth1 -2.92), first try | lost after 23.9 s (arm 50.5 deg) | 23.9 s | never settled; after 2 s: pend rms 3.15 (mean +0.51), arm mean +0.93 rms 11.1, wobble 1.46 Hz; pend rms per 5 s 2.47 2.11 2.62 3.22 5.11 (growing) | no |
q4 repeats q3 stretch 2: held ~24-26 s with a ~1.5 Hz wobble growing from the start until the arm fallback. Today (10:43-10:52) PID A: 4 catches, holds 3.0, 1.4, 25.5, 23.9 s; q1 (02:20, other rig state) held 35.5 s.
User (10:57): focus on PID only, no LQR/PP control runs. PID changes are judged on PID runs (2-3 each).
**Change 23:** PID_KP_ARM -1.5 -> -1.2 (setting D: the arm integral now centers the arm, so less arm P; linear: loop zeta_min 0.45 -> 0.48 @ 1.50 Hz, same unstable corners 24/243 at 25 ms only; sim_rig 21/21/22 vs A 21/22/24, SIMULATION ONLY). Aimed at the growing 1.5 Hz wobble of q3/q4. Backup: backup/main_pidA_before_kparm12_20261216_105806.c. Flashed 10:59, sha256 9B854F32...4D99. After the flash: h and 3 needed.
| d1 (change 23, PID D: KP_ARM -1.2, g 60 s; key 3 reply KP_ARM -1.20 confirmed) | run_20261216_105925_g.log | **1 at 9.7 s (th1 -11.7, dth1 3.15), held first try** | 50.5 s until s | 50.5 s | settle 1.1 s; after 2 s: pend rms 1.91 (mean +0.37), arm mean -0.05 rms 7.43, wobble 1.44 Hz; pend rms per 5 s 2.16 0.90 0.61 1.05 1.35 1.41 1.64 2.50 2.93 3.22 2.82 (slow growth 10-50 s, levelled at the end) | no |
d1: longest PID hold today (q2-q4 today: 3.0, 1.4, 25.5, 23.9 s). The wobble still grows slowly (0.6 -> 3.2 deg pend rms over 40 s) but far slower than q3/q4. One run.
| d2 (PID D, g 60 s) | run_20261216_110049_g.log | **1 at 9.2 s (th1 11.5, dth1 -2.86), held first try** | 51.0 s until s | 51.0 s | settle 0.87 s; after 2 s: pend rms 1.18 (mean +0.41), arm mean +0.32 rms 5.57, wobble 1.22 Hz; pend rms per 5 s 1.95 0.81 0.82 0.90 0.83 1.23 1.18 1.23 1.39 1.77 2.11 (slow growth after 40 s) | no |
| d3 (PID D, g 60 s) | run_20261216_110225_g.log | 2: **3.2 s (th1 11.3, dth1 -3.28) first try**, lost after 35.4 s (arm 50.3); re-catch at 49.5 s (th1 11.9, dth1 -3.54) held to s (10.9 s) | 10.9 s until s | 46.4 s | stretch 1 never settled: after 2 s pend rms 3.84, arm mean +0.68 rms 13.7, 1.47 Hz, pend rms per 5 s 3.58 2.39 3.08 3.28 3.75 4.08 5.75 (growing); stretch 2 pend rms 3.69 2.34 1.83 (settling), arm mean +1.23 | no |
**PID D after 3 runs (d1-d3, 10:59-11:03):** first catch 9.7 / 9.2 / 3.2 s, all held on the first try: 50.5 s (to s), 51.0 s (to s), 35.4 s (lost, re-caught in 14 s, held to s). Pend rms after 2 s 1.91 / 1.18 / 3.84, arm mean -0.05 / +0.32 / +0.68 deg. Same session with A (q2-q4): holds 3.0, 1.4, 25.5, 23.9 s, first catches lost 2/3. D is better than A on every run. The ~1.2-1.5 Hz wobble is still present and grows slowly in every hold (fastest in d3 stretch 1).
Saved as releases/hybrid_pid_v1 (setting D, changes 22+23; binary = flashed 10:59), best run d2 as test_d2_best_run.log, README with design notes.
## PID tuning against the slow 1.2-1.5 Hz wobble (user: keep tuning)
Single steps from D, linear full loop (LINEAR ANALYSIS): wobble-mode zeta / unstable corners: D 0.48 @ 1.50 Hz / 24; KP_ARM -1.0 0.50 / 24; KP_ARM -0.9 0.51 / 24; KD_ARM -1.0 0.49 @ 1.11 Hz / 15; KD_ARM -1.4 0.48 @ 2.09 Hz / 97; KP_PEN 20 0.40 / 23; **KP_PEN 24 0.56 @ 1.38 Hz / 30** (all at 25 ms); KD_PEN 2.4 0.44; KI -0.4/-0.8 no change in the wobble mode.
sim_rig (SIMULATION ONLY, 30 rigs, holding >= 10 s at 15/20/25 ms): D 21/21/22, KP_PEN 24 22/21/23, KP_ARM -1.0 19/22/21.
Note: PP v1 has pendulum P gain 26.3 and its rig holds p1-p3 showed no wobble growth.
**Change 24:** PID_KP_PEN 22 -> 24 (on D). Backup: backup/main_pidD_before_kppen24_20261216_110505.c. Flashed 11:06, sha256 7A111CBB...0DB5. releases/hybrid_pid_v1 (D) unchanged.
| e1 (change 24, KP_PEN 24, g 60 s; reply KP_PEN 24.00 confirmed) | run_20261216_110718_g.log | **1 at 9.1 s (th1 3.3, dth1 -3.14), held first try** | 51.5 s until s | 51.5 s | settle 5.0 s; after 2 s: pend rms 1.56 (mean +0.60), arm mean +0.32 rms 6.44, wobble 1.31 Hz; pend rms per 5 s 3.02 1.08 0.74 1.22 1.06 1.50 1.60 1.87 2.14 2.27 1.88 (slow growth, levelled at the end) | no |
| e2 (KP_PEN 24, g 60 s) | run_20261216_110843_g.log | **1 at 13.3 s (th1 -4.8, dth1 3.21), held first try** | 47.0 s until s | 47.0 s | settle 0.77 s; after 2 s: **pend rms 0.98** (mean +0.61), **arm mean +0.11 rms 3.79**, wobble 1.24 Hz; pend rms per 5 s 1.77 1.04 0.89 1.00 1.02 1.09 0.79 1.07 0.86 0.96: **no growth** | no |
e2: best PID balance so far: flat ~1 deg pend rms for 45 s, arm rms 3.8 (range ~+/-7 deg), no growing wobble.
| e3 (KP_PEN 24, g 60 s) | run_20261216_111004_g.log | **1 at 3.2 s (th1 9.7, dth1 -3.56), held first try** | 57.2 s until s | 57.2 s | settle 0.76 s; after 2 s: **pend rms 0.80** (mean +0.26), **arm mean -0.03 rms 3.39**, wobble 1.52 Hz; pend rms per 5 s 2.14 0.92 0.83 0.87 0.82 0.93 0.88 0.74 0.96 0.43 0.20 0.51: no growth | no |
e3: from ~49 s to the stop the arm reading stayed at -0.7 deg with u +5.3..5.6 V and the pendulum at 0.0..-0.3 deg: motor stalled at break-away while the pendulum rests upright (as g43 LQR, p3 PP), this time with the arm centered.
**KP_PEN 24 after 3 runs (e1-e3, 11:07-11:11):** first catch 9.1 / 13.3 / 3.2 s, all held on the first try until s: 51.5 / 47.0 / 57.2 s. Pend rms after 2 s 1.56 / 0.98 / 0.80, arm mean +0.32 / +0.11 / -0.03, arm rms 6.4 / 3.8 / 3.4. Wobble growth only in e1 (slow, levelled); none in e2, e3. Better than D (d1-d3: 1.91 / 1.18 / 3.84, d3 lost after 35 s) on the same morning.
Saved as releases/hybrid_pid_v2 (changes 22+23+24, binary flashed 11:06), best run e3 as test_e3_best_run.log. hybrid_pid_v1 (D) kept.
User (11:12): saved v2, continue tuning.
Single steps from v2 (KP_PEN 24), linear full loop (LINEAR ANALYSIS): wobble-mode zeta / unstable corners: v2 0.56 @ 1.38 Hz / 30; KP_PEN 26 0.64 @ 1.24 Hz / 31; KP_PEN 28 0.72 @ 1.09 Hz / 33; KP_ARM -1.0 0.58 / 30; KD_ARM -1.0 0.57 @ 1.00 Hz / 17; KD_PEN 2.4 0.51 / 24; KD_PEN 2.0 0.64 / 38.
sim_rig (SIMULATION ONLY, 30 rigs, 15/20/25 ms): v2 22/21/23, KP_PEN 26 22/21/23, KP_PEN 28 20/22/23.
**Change 25:** PID_KP_PEN 24 -> 26 (continue the direction of change 24). Backup: backup/main_pidv2_before_kppen26_20261216_111217.c. Flashed 11:13, sha256 14C3FA8A...484D. releases/hybrid_pid_v2 unchanged.
| f1 (change 25, KP_PEN 26, g 60 s; reply KP_PEN 26.00 confirmed) | run_20261216_111409_g.log | **1 at 1.9 s (th1 -11.8, dth1 3.04), held first try** | 58.7 s until s | 58.7 s | settle 0.73 s; after 2 s: **pend rms 0.71** (mean +0.40), **arm mean +0.18 rms 2.80**, wobble 1.34 Hz; pend rms per 5 s 1.79 0.87 0.80 0.94 0.84 0.83 0.85 0.75 0.43 0.30 0.30 0.30: no growth; from ~44 s the arm reading stayed at ~0 deg (motor at break-away, pendulum resting upright) | no |
Saved as releases/hybrid_pid_v3 (changes 22-25, KP_PEN 26, binary flashed 11:13), best run f1 as test_f1_best_run.log (user: save this one too). v1, v2 kept.
| f2 (KP_PEN 26 = hybrid_pid_v3, g 60 s) | run_20261216_111618_g.log | **1 at 25.1 s (th1 -4.4, dth1 3.17), held first try** | 35.0 s until s | 35.0 s | settle 0.73 s; after 2 s: pend rms 0.85 (mean +0.47), arm mean +0.39 rms 3.50, wobble 1.46 Hz; pend rms per 5 s 1.75 0.95 0.87 0.79 0.88 0.86 0.72: no growth | no |
f2: swing-up took 25.1 s (swing-up only, not the stabilizer); the hold was steady to the stop.
| f3 (KP_PEN 26 = hybrid_pid_v3, g 60 s) | run_20261216_111819_g.log | **1 at 8.2 s (th1 11.5, dth1 -2.74), held first try** | 52.0 s until s | 52.0 s | settle 1.64 s; after 2 s: pend rms 0.85 (mean +0.47), arm mean +0.26 rms 3.46, wobble 1.54 Hz; pend rms per 5 s 1.70 0.87 0.86 0.78 0.98 0.99 0.84 0.71 0.82 0.82 0.82: no growth | no |
**KP_PEN 26 (hybrid_pid_v3) after 3 runs (f1-f3, 11:14-11:19):** first catch 1.9 / 25.1 / 8.2 s, all held on the first try until s: 58.7 / 35.0 / 52.0 s. Pend rms after 2 s 0.71 / 0.85 / 0.85, arm mean +0.18 / +0.39 / +0.26, arm rms 2.8 / 3.5 / 3.5. No wobble growth in any run. Best PID setting so far: steadier than v2 (e1-e3 pend rms 1.56 / 0.98 / 0.80, e1 grew) and D.
PID progression this morning (3 runs each, first catches held to the stop / pend rms after 2 s): A 0/3 today (q2-q4) | D 2/3, 1.91 1.18 3.84 | v2 (KP_PEN 24) 3/3, 1.56 0.98 0.80 | v3 (KP_PEN 26) 3/3, 0.71 0.85 0.85.
**Change 26:** PID_KP_PEN 26 -> 28 (user: try 28). Linear: wobble-mode zeta 0.64 -> 0.72 @ 1.09 Hz, unstable corners 33/243 (all 25 ms); sim_rig 20/22/23 (SIMULATION ONLY). Backup: backup/main_pidv3_before_kppen28_20261216_112252.c. Flashed 11:23, sha256 5A515857...3016. releases/hybrid_pid_v3 unchanged.
| h1 (change 26, KP_PEN 28, g 60 s; reply KP_PEN 28.00 confirmed) | run_20261216_112341_g.log | **1 at 22.2 s (th1 -11.9, dth1 3.46), held first try** | 37.9 s until s | 37.9 s | settle 0.78 s; after 2 s: pend rms 0.79 (mean +0.51), arm mean +0.28 rms 3.35, wobble 1.73 Hz (faster than v3 1.34-1.54); pend rms per 5 s 1.68 0.89 0.83 0.74 0.69 0.78 0.80 0.87: no growth | no |
| h2 (KP_PEN 28, g 60 s) | run_20261216_112507_g.log | **1 at 8.2 s (th1 9.6, dth1 -3.48), held first try** | 52.0 s until s | 52.0 s | settle 0.90 s; after 2 s: pend rms 0.76 (mean +0.45), arm mean +0.15 rms 3.88, wobble 0.96 Hz; pend rms per 5 s 1.77 0.86 0.71 0.74 0.73 0.75 0.82 0.83 0.76 0.74 0.37: no growth | no |
Saved as releases/hybrid_pid_v4 (changes 22-26, KP_PEN 28, binary flashed 11:23), best run h2 as test_h2_best_run.log (user: save this one). v1-v3 kept.
| h3 (KP_PEN 28 = hybrid_pid_v4, g 60 s) | run_20261216_113925_g.log | **1 at 8.1 s (th1 -11.8, dth1 3.00), held first try** | 52.0 s until s | 52.0 s | settle 0.62 s; after 2 s: **pend rms 0.74** (mean +0.47), arm mean +0.13 rms 3.74, wobble 1.66 Hz; pend rms per 5 s 1.53 0.69 0.70 0.84 0.66 0.80 0.77 0.76 0.72 0.75 0.90: no growth | no |
**KP_PEN 28 (hybrid_pid_v4) after 3 runs (h1-h3):** first catch 22.2 / 8.2 / 8.1 s, all held on the first try until s: 37.9 / 52.0 / 52.0 s. Pend rms after 2 s 0.79 / 0.76 / 0.74, arm mean +0.28 / +0.15 / +0.13, arm rms 3.4 / 3.9 / 3.7. No growth. Vs v3 (KP_PEN 26): 0.71 / 0.85 / 0.85, arm rms 2.8 / 3.5 / 3.5: about equal; v4 slightly more consistent pendulum rms, v3 slightly lower arm rms. Session 5 ends here (HANDOFF_SESSION5.md).

## Session 6 (16 Dec 2026): faster swing-up (user: swing up so the stabilizer gets the pendulum sooner)
Base: hybrid_pid_v4 (keys 1 LQR / 2 PP / 3 PID KP_PEN 28). Swing-up is shared by all three.
Swing-up analysis of the 17 session 5 runs (sim_test/passes.py + per-half-swing turning points):
- The pendulum gets near the top in ~2 s, then hovers 7-40 deg short (E -0.01..-0.2) or goes over the top (E 0.1-0.8); first catch 1.9-39.8 s, c1 none in 60 s.
- Inside ONE half swing the firmware's running energy estimate (filtered dth1, SWING_W0SQ_KE 96, arm motion) swung -0.6..+0.3 while the true turning-point energy was -0.01..-0.2 (f2, 2.9-9.0 s). The stroke sign flipped between pumping and removal within the half swing: net dE ~0, the swing stalled.
- Near the target the law sat on its floor: pumpScale*0.9*E_err < SWING_STROKE_MIN 0.35 for any E_err < ~0.4, i.e. a constant stroke, no proportional action.
**Change 27 (swing-up law):** (a) energy feedback = energy at the last turning point, cos(th1)-1 (exact, no velocity), held for the next half swing; a pass over the top sets it to 0.5*dth1^2/w0sq at th1 = 0; (b) pumping stroke = SWING_STROKE_MIN + pumpScale*SWING_K_TP*E_err (K_TP 2.0), clamp [0.35, 1]. Removal side, capture, stabilizers and safety unchanged. SWING_TP_E 0 restores v4 exactly (sim check: identical results).
Done as one change because the parts only work together in the sim: (a) alone did not help, (b) alone with the old estimate left 10-11/30 rigs with no catch in 60 s.
Sim (SIMULATION ONLY, PID v4, 30 rigs seeds 401-430, g 60 s, 15/20/25 ms) - median time to the start of the final hold / rigs holding by 20 s:
  | Law | 15 ms | 20 ms | 25 ms |
  |---|---|---|---|
  | v4 swing-up | 16.6 s, 17/30 | 19.9 s, 15/30 | 17.9 s, 17/30 |
  | (a) only | 16.0, 18 | 24.6, 12 | 15.6, 17 |
  | (a)+(b) K 1 | 13.4, 20 | 12.1, 21 | 16.6, 17 |
  | **(a)+(b) K 2** | 15.1, 18 | **10.1, 24** | 12.2, 19 |
  | (a)+(b) K 3 | 18.5, 20 | 12.9, 18 | 14.7, 17 |
  | (a)+(b) K 4 | 15.3, 18 | 13.1, 22 | 16.3, 20 |
  | (b) K 2 with old estimate | 12.8, 16 (10 no catch) | 16.1, 18 (11 no catch) | 13.1, 19 |
  Sim traces: seed 405 first catch 13.0 -> 5.2 s, seed 410 none -> 4.5 s; the stall 20-60 deg short is gone.
Backup: backup/main_pidv4_before_tpE_20261216_114324.c. Flashed 11:50, build/code_test_hybrid.bin sha256 8AEFCF3A...BF1C. Serial session restarted (board in LQR, h OFF).
Rig plan: 3 g 60 s runs with key 3 (PID v4, the stabilizer that held 6/6 first catches); compare time to the first held catch with v3/v4 runs f1-f3, h1-h3 (1.9 / 25.1 / 8.2 / 22.2 / 8.2 / 8.1 s) and session 5 overall.
| s1 (change 27, K_TP 2, key 3 PID v4 confirmed, g 60 s) | run_20261216_115107_g.log | **0 catches** | - | 0 s | - | no |
s1: the new law locked into a period-2 cycle for the whole run: turning points ~70-78 deg short (E -0.65..-0.80) -> full pumping stroke (0.35 + 2*pumpScale*E_err ~1.0) -> over the top with E +0.4..+0.8 (z ~1, far too fast) -> removal stroke -> 70-78 deg short again, every 0.8 s from 7 s to 60 s. pumpScale fell to its 0.4 floor and the cycle stayed. On the rig a full stroke moves E by ~1.2 per half swing, much more than in the sim. Says nothing about the stabilizer.
Sim check K_TP 0.5 (SIMULATION ONLY): final hold median 16.2 / 26.8 / 99 s, no catch on 3 / 8 / 23 of 30 rigs at 15/20/25 ms (sim pumps much less than the rig). K_TP 1.0 in the sim: 13.4 / 12.1 / 16.6 s.
**Change 28:** SWING_K_TP 2.0 -> 1.0 (at the pumpScale floor 0.4 the stroke from 75 deg short drops from ~0.98 to ~0.67). Backup: backup/main_c27_ktp2_before_ktp1_*.c. Flashed 11:5x, sha256 BD0ADC16...3A1D. Serial session restarted (board in LQR, h OFF).
| s2 (change 28, K_TP 1, key 3 PID v4 confirmed, g 60 s) | run_20261216_115417_g.log | **1 at 13.4 s (th1 -11.5, dth1 3.36, th0 -6.7), held first try** | 46.8 s until s | 46.8 s | settle 0.59 s; after 2 s: pend rms 0.78 (mean +0.40), arm mean +0.02 rms 3.79, wobble 1.07 Hz; pend rms per 5 s 1.73 0.73 0.86 0.78 0.78 0.73 0.73 0.84 0.76 0.96: no growth | no |
s2 swing-up: approach from below at 1.9-3.2 s (15, 19, 26 deg short), then one pump went over the top (3.8 s) and the same cycle as s1 ran from 4.7 to 12.4 s (turning points 37-78 deg short <-> over the top with E +0.2..+1.1), weaker than s1 (some turning points only 37-47 deg short); it broke out at 12.9 s and caught at 13.4 s. The removal side looks too strong: after an over-the-top pass at E +0.5..+0.8 the -0.45 removal stroke drops E to -0.7..-0.8 in one half swing.
| s3 (change 28, K_TP 1, key 3 PID v4 confirmed, g 60 s) | run_20261216_120150_g.log | **1 at 9.6 s (th1 -11.6, dth1 3.24, th0 -6.3), held first try** | 50.7 s until s | 50.7 s | settle 0.59 s; after 2 s: pend rms 0.71 (mean +0.40), arm mean -0.10 rms 3.85, wobble 1.76 Hz; pend rms per 5 s 1.70 0.68 0.70 0.79 0.67 0.74 0.67 0.75 0.68 0.57 0.88: no growth | no |
s3 swing-up: 2.9 s one pass 13 deg short (E -0.021, just under the 12 deg capture), then the same cycle as s2 from 4.0 to 8.6 s (over the top at E +0.2..+0.6 <-> 37-39 deg short, E ~ -0.19), broke out at 9.0 s, caught at 9.6 s.
**K_TP 1 (change 28) after 2 runs (s2, s3):** first catch 13.4 / 9.6 s, both held to s (46.8 / 50.7 s), pend rms 0.78 / 0.71. Not faster than v4 swing-up today (f1-f3, h1-h3: 1.9 / 25.1 / 8.2 / 22.2 / 8.2 / 8.1 s), but no long failures yet. In both runs the time was lost in the over-the-top <-> 37-78 deg short cycle: the removal stroke (SWING_STROKE_OVER 0.45) takes the pendulum from E +0.2..+0.8 to -0.2..-0.8 in one half swing.
Sim SWING_STROKE_OVER 0.45 vs 0.30 (SIMULATION ONLY, K_TP 1, 30 rigs): final hold start median 13.4/12.1/16.6 s vs 11.9/10.9/16.4 s, holding by 20 s 20/21/17 vs 25/24/19 at 15/20/25 ms.
**Change 29:** SWING_STROKE_OVER 0.45 -> 0.30 (largest energy-removing stroke; the 0.25 minimum removal stroke, change 12, unchanged). On change 28. Backup: backup/main_c28_ktp1_before_over30_*.c. Flashed 12:04, sha256 D8778879...6B30. Serial session restarted (board in LQR, h OFF).
| s4 (change 29, STROKE_OVER 0.30, key 3 PID v4 confirmed, g 60 s) | run_20261216_121952_g.log | **1 at 5.5 s (th1 -11.8, dth1 3.14, th0 -7.0), held first try** | 54.6 s until s | 54.6 s | settle 0.59 s; after 2 s: **pend rms 0.65** (mean +0.37), arm mean -0.01 rms 4.23, wobble 1.12 Hz; pend rms per 5 s 1.66 0.64 0.71 0.27 0.72 0.66 0.64 0.67 0.63 0.62 0.76: no growth | no |
s4 swing-up: the first pump went over the top at 1.8 s (E +0.34), 4 fast passes (E +0.26..+0.69) until 4.4 s, then one removal half swing to 36 deg short (E -0.17) and the next pump arrived 12.6 deg short with E +0.025 -> catch at 5.5 s. The over-the-top phase lasted 2.6 s (s2 7.7 s, s3 4.6 s).
| s5 (change 29, key 3 PID v4 confirmed, g 60 s, 13:15 after a ~55 min pause) | run_20261216_131534_g.log | 1 at 23.0 s (th1 -11.7, dth1 2.87, th0 -6.5), held first try | 37.2 s until s | 37.2 s | settle 0.60 s; after 2 s: **pend rms 0.63** (mean +0.38), arm mean -0.21 rms 3.24, wobble 0.80 Hz; pend rms per 5 s 1.81 0.54 0.71 0.64 0.62 0.64 0.57 0.63: no growth | no |
s5 swing-up: over the top (E +0.05..+0.46) <-> turning points 39-64 deg short (E -0.22..-0.56) for most of 23 s; one turning point at 7.4 s was 8.6 deg from upright with E -0.011 (just under CAPTURE_E_MIN 0.01).
**Rig energy map of the new law** (sim_test-style fit, events = turning points and top crossings, dE per half swing; s4+s5, STROKE_OVER 0.30): pumping stroke 0.38 -> dE -0.28; 0.54 -> +0.40; 0.63 -> +0.65; 0.88 -> +1.12 (break-even ~0.43, slope ~2.7 per stroke unit). Removal: from E0 +0.01..+0.2, stroke -0.25 -> dE -0.46 (lands at -0.34); from +0.2..+0.5, -0.28 -> -0.74 (lands at -0.42). So both sides overshoot, removal by far the most: the cycle is E ~-0.4 -> pump -> +0.2..+0.3 -> removal -> -0.4. The 0.25 removal floor (change 12) was set for the old law whose strokes cancelled inside each half swing.
Change 29 (STROKE_OVER 0.30) runs s4, s5: first catch 5.5 / 23.0 s, both held to s (54.6 / 37.2 s), pend rms 0.65 / 0.63.
Sim OVER_MIN 0.25 vs 0.10 (SIMULATION ONLY, 30 rigs): final hold start median 11.9/10.9/16.4 vs 11.0/8.8/14.9 s at 15/20/25 ms.
**Change 30:** SWING_STROKE_OVER_MIN 0.25 -> 0.10 (removal stroke when over target = max(E_err, -0.30), at least 0.10). Backup: backup/main_c29_over30_before_overmin10_20261216_131758.c.
Flashed 13:18, sha256 AEA377E4...BAFE. Serial session restarted (board in LQR, h OFF).
| s6 (change 30, OVER_MIN 0.10, key 3 PID v4 confirmed, g 60 s) | run_20261216_132411_g.log | 1 at 17.2 s (th1 11.5, dth1 -3.50, th0 7.5), held first try | 43.2 s until s | 43.2 s | settle 0.81 s; after 2 s: pend rms 0.75 (mean +0.50), arm mean +0.21 rms 3.62, wobble 1.82 Hz; pend rms per 5 s 1.59 0.76 0.79 0.76 0.71 0.81 0.79 0.75 0.62: no growth | no |
s6 swing-up: still alternating, but closer: turning points 14-40 deg short (E -0.03..-0.21) and over-the-top passes mostly at E +0.05..+0.43. Two passes just too fast for capture (10.5 s E 0.050 z 0.25; 16.1 s E 0.058 z 0.30).
Energy map s6 (removal stroke now max(E_err,-0.30) with floor 0.10): removal from E0 +0.01..+0.2 -> dE -0.31, lands -0.21 (s4/s5 with floor 0.25: -0.46, lands -0.34); pumping from E0 -0.1..-0.3, stroke ~0.51 -> dE +0.29 (sd 0.18), lands +0.11. Rig pumping fit s4-s6: break-even stroke ~0.41, ~2.8 E per stroke unit; the law's pumping is close to that (slightly strong at large errors). The half-swing scatter (sd ~0.15-0.2 in E) is now as large as the remaining error and much wider than the capture window (E 0.01..0.045).
New swing-up first catches so far (all held to s): s2 13.4, s3 9.6 (change 28); s4 5.5, s5 23.0 (change 29); s6 17.2 (change 30). Old v4 swing-up today with PID v3/v4: 1.9, 25.1, 8.2, 22.2, 8.2, 8.1 s. So far the new law is NOT faster (median 13.4 vs 8.2 s); its long failure (s1, K_TP 2) is fixed by change 28.
| s7 (change 30, key 3 PID v4 confirmed, g 60 s) | run_20261216_132601_g.log | **1 at 1.87 s (th1 -11.8, dth1 3.74, th0 -8.9), held first try** | 58.5 s until s | 58.5 s | settle 0.58 s; after 2 s: pend rms 0.70 (mean +0.44), arm mean +0.06 rms 3.76, wobble 0.85 Hz; pend rms per 5 s 1.59 0.70 0.70 0.63 0.66 0.74 0.65 0.87 0.71 0.61 0.69 0.76: no growth | no |
s7: caught on the very first arrival from the bottom (like f1 with the old law, 1.9 s); the near-top regulation was not exercised.
**Change 30 after 2 runs (s6, s7):** first catch 17.2 / 1.87 s, both held to s (43.2 / 58.5 s), pend rms 0.75 / 0.70.
New swing-up first catches (changes 28-30, all held to s): 13.4, 9.6, 5.5, 23.0, 17.2, 1.87 s (median ~11.5). Old v4 swing-up today: 1.9, 25.1, 8.2, 22.2, 8.2, 8.1 s (median 8.2). No clear difference yet; both have runs over 20 s.
User (13:28): widen the capture window.
Sim CAPTURE_E_MAX 0.045 vs 0.07 (SIMULATION ONLY, PID v4, change 30 swing-up, 30 rigs): first catch median 10.1/6.7/12.5 vs 9.2/6.5/10.3 s; final hold start median 11.0/8.8/14.9 vs 10.2/8.8/14.6 s; holding by 20 s 25/23/19 vs 26/23/22; catches needed 33/44/60 vs 34/45/74 (more lost catches at 25 ms) at 15/20/25 ms.
At the 12 deg capture edge E 0.07 means |dth1| ~4.45 rad/s (0.045: ~3.9). The capture z test (|th1 + dth1/w0| < 0.25) still applies.
**Change 31:** CAPTURE_E_MAX 0.045 -> 0.07 (shared by LQR/PP/PID). Backup: backup/main_c30_before_emax07_20261216_134148.c.
Flashed 13:42, sha256 CEB8F7D5...7462. Serial session restarted (board in LQR, h OFF).
| s8 (change 31, E_MAX 0.07, key 3 PID v4 confirmed, g 60 s) | run_20261216_134319_g.log | **1 at 5.64 s (th1 -11.7, dth1 3.62, th0 -7.0; E 0.040), held first try** | 54.6 s until s | 54.6 s | settle 0.68 s; after 2 s: **pend rms 0.64** (mean +0.38), arm mean -0.08 rms 3.15, wobble 1.29 Hz; pend rms per 5 s 1.77 0.58 0.64 0.61 0.54 0.72 0.66 0.70 0.67 0.65 0.62: no growth | no |
s8: the catch had E 0.040 (inside the old window), so change 31 was not exercised; the 4.5 s pass (E 0.087, z -0.32) was too fast even for 0.07. Swing-up: over the top 1.8-4.5 s, one removal to 38 deg short, then the catch.
| s9 (change 31, key 3 PID v4 confirmed, g 60 s) | run_20261216_134700_g.log | **1 at 7.88 s (th1 11.6, dth1 -2.99, th0 7.2; E 0.021), held first try** | 52.4 s until s | 52.4 s | settle 0.15 s; after 2 s: pend rms 0.68 (mean +0.42), arm mean +0.10 rms 3.57, wobble 1.45 Hz; pend rms per 5 s 1.46 0.60 0.72 0.75 0.59 0.68 0.66 0.59 0.73 0.76 0.70: no growth | no |
s9: catch E 0.021, change 31 again not exercised. Swing-up: 2.3-4.1 s four turning points 19-29 deg short (E -0.04..-0.12; strokes near break-even, energy crept), then one pump over the top (5.1 s, E +0.36), 3 fast passes, catch at 7.9 s.
Change 31 after 2 runs (s8, s9): first catch 5.64 / 7.88 s, both held to s; neither catch used the wider window (E 0.040 / 0.021), so its effect is not measured yet. New swing-up first catches so far (changes 28-31, 8 runs, all held to s): 13.4, 9.6, 5.5, 23.0, 17.2, 1.87, 5.64, 7.88 s (median 8.8). Old v4 swing-up today: 1.9, 25.1, 8.2, 22.2, 8.2, 8.1 (median 8.2).
| s10 (change 31, key 3 PID v4 confirmed, g 60 s) | run_20261216_135505_g.log | 1 at 23.3 s (th1 -11.3, dth1 4.37, th0 -8.9; **E 0.069**), held first try | 36.8 s until s | 36.8 s | **settle 7.73 s**; 0-5 s pend rms 2.48, arm rms 13.9, arm range -21..+30; 5-10 s 1.41 / 6.2; then pend rms 0.84 0.87 0.78 0.85 0.89 0.76 (no growth); after 2 s overall pend rms 1.04, arm mean +0.98 rms 5.13 | no |
s10: the FIRST catch that used the wider window (E 0.069, the old 0.045 cap would have refused it). PID v4 held it, but it took 7.7 s to settle with the arm out to +30 deg (other PID catches today, E 0.02-0.04: settle 0.15-0.81 s, arm within ~+/-14). Swing-up: the same over-the-top (E +0.1..+0.7) <-> 31-39 deg short cycle for 23 s; one pass at 9.8 s had E 0.069 but z -0.28 (refused by the z test); one at 21.1 s E -0.004 (just under E_MIN).
Change 31 after 3 runs (s8-s10): first catch 5.64 / 7.88 / 23.3 s, all held to s; only s10 used the wider window and its hold took 7.7 s to settle.
New swing-up first catches (changes 28-31, 9 runs, all held to s): 13.4, 9.6, 5.5, 23.0, 17.2, 1.87, 5.64, 7.88, 23.3 s (median 9.6). Old v4 swing-up today: 1.9, 25.1, 8.2, 22.2, 8.2, 8.1 (median 8.2).
User (13:57): revert the window, keep the new swing-up law.
**Change 32:** CAPTURE_E_MAX 0.07 -> 0.045 (back to change 16). Firmware = changes 27-30 (turning-point energy law, K_TP 1.0, STROKE_OVER 0.30, STROKE_OVER_MIN 0.10) on hybrid_pid_v4. Backup: backup/main_c31_emax07_before_revert_20261216_135651.c. Flashed 13:57, sha256 B396017D...8A87. Serial session restarted (board in LQR, h OFF).
| s11 (change 32, E_MAX 0.045, key 3 PID v4 confirmed, g 60 s) | run_20261216_135831_g.log | 1 at 13.45 s (th1 -3.6, dth1 3.16, th0 -6.7; E 0.044), held first try | 46.8 s until s | 46.8 s | settle 2.4 s; after 2 s: pend rms 1.24 (mean +0.57), arm mean +0.62 rms 5.45, |u| mean 7.05 V; pend/arm rms per 5 s 1.97/11.1 1.75/6.5 1.65/5.4 1.49/9.1 0.87/3.8 0.93/2.5 0.90/3.9 0.79/4.5 0.98/3.8 0.88/3.6 (rougher first 20 s, then normal) | no |
s11 swing-up: the same over-the-top <-> 35-37 deg short cycle; the catch came at 3.6 deg from upright (not at the 12 deg edge) with E 0.044, right at the cap. The rougher first 20 s of the hold is the PID stabilizer, not the swing-up law; rig ~3 h after the PID runs, cause not shown by the log.
User (14:1x): test the LQR now.
| l1 (LQR key 1, reply "Stabilizer: LQR" confirmed, K [-1.5,-1.2,22,2.2], change 32 swing-up, g 60 s) | run_20261216_141550_g.log | **1 at 14.0 s (th1 11.8, dth1 -3.69, th0 7.7; E 0.042), held first try** | 46.2 s until s | 46.2 s | settle 1.5 s; after 2 s: pend rms 0.95 (mean +0.46), **arm mean +8.19** (rms 8.66 incl. the offset), wobble 1.58 Hz, |u| mean 5.02 V; pend/arm rms per 5 s 2.46/9.9 1.04/9.4 0.90/8.6 0.92/8.1 1.02/8.8 1.00/8.2 0.94/8.7 0.90/9.5 0.87/8.2 0.79/6.6: no growth | no |
l1: first LQR run on the new swing-up and first LQR run since 01:55 (g46). Held to the stop with no growing wobble; the arm sat ~+8 deg off center the whole hold (the known LQR/PP offset; PID's arm integral removes it). Swing-up: over-the-top <-> 29-39 deg short cycle; a pass at 4.0 s entered the capture zone with E 0.077 (refused by the 0.045 cap), catch at 14.0 s.
User: PP next.
| pp1 (PP key 2, reply "Stabilizer: POLE_PLACEMENT" confirmed, K [-1.414,-1.201,26.334,2.408], change 32 swing-up, g 60 s) | run_20261216_141733_g.log | **1 at 2.74 s (th1 9.7, dth1 -3.57, th0 7.7; E 0.045), held first try** | 57.4 s until s | 57.4 s | settle 0.24 s; after 2 s: **pend rms 0.63** (mean +0.13), **arm mean +4.10** (rms 5.04 incl. the offset), wobble 1.43 Hz, |u| mean 4.43 V; pend/arm rms per 5 s 1.64/5.5 0.65/3.4 0.70/4.3 0.60/5.0 0.59/3.6 0.61/7.1 0.58/3.8 0.71/6.9 0.69/4.5 0.83/7.0 0.31/3.8 0.20/3.6: no growth | no |
pp1: one over-the-top pass (1.8 s, E +0.41), then caught on the next arrival at 2.74 s. Arm offset +4.1 deg (LQR l1 +8.2, PID today -0.2..+0.6).
| pp2 (PP key 2 confirmed, g 60 s) | run_20261216_142037_g.log | **1 at 8.25 s (th1 11.4, dth1 -3.23, th0 7.2; E 0.029), held first try** | 52.1 s until s | 52.1 s | settle 0.18 s; after 2 s: pend rms 0.62 (mean +0.22), **arm mean +13.25** (range -11..+26 in 0-5 s, then +4..+26); pend rms per 5 s 1.74 0.79 0.84 0.75 0.75 0.78 0.43, then 0.00 from ~31 s to s: pendulum resting upright, arm frozen at +14.4 deg, u steady +5.6 V (motor stalled at break-away, as g43/p3/e3/f1) | no |
pp2 swing-up: one over-the-top pass at 1.8 s, then 9 turning points 19-40 deg short with slow creep (strokes near break-even), catch at 8.2 s. Hold: no growth, but the arm offset was +13 deg (pp1 +4.1) and the motor sat stalled at 5.6 V for the last ~21 s.
| l2 (LQR key 1 confirmed, g 60 s) | run_20261216_142536_g.log | **1 at 6.33 s (th1 -11.1, dth1 3.68, th0 -7.7; E 0.044), held first try** | 54.0 s until s | 54.0 s | settle 6.9 s (by the 15 deg arm rule: arm mean +12.35); 0-5 s pend rms 2.28, arm -15..+26; 5-10 s 0.53, arm +7..+16; **from ~10 s to s (44 s): pendulum resting upright (0.1 deg), arm frozen at +12.3 deg, u steady +5.5 V: motor stalled at break-away** | no |
l2: before z the arm read +14.2 deg relative to the previous zero (pp2 ended frozen at +14.4); if the arm was not re-centered by hand, this run's arm zero is ~14 deg off the mechanical center. The pend rms 0.10 of the last 44 s is a stall resting on bearing friction, not active balancing. Swing-up: 3 over-the-top passes, 3 turning points 14-35 deg short, catch at 6.3 s.
Motor stall at break-away with the pendulum resting upright: pp2 last 21 s (5.6 V), l2 last 44 s (5.5 V); both with the arm +12-14 deg off zero (LQR/PP have no arm integral). The dead-band compensation (STAB_DEADBAND_V 5.5) keeps ~5.5 V on a stalled motor.
User: run the PID again, then save everything as "Final version Hybrid Controllers HW".
| s12 (PID v4 key 3 confirmed, g 60 s) | run_20261216_142749_g.log | **1 at 3.70 s (th1 -11.6, dth1 2.78, th0 -7.2), held first try** | 56.5 s until s | 56.5 s | settle 1.97 s; 0-5 s arm out to **+48 deg** (fallback at 50) and back; after 2 s: pend rms 0.90 (mean +0.58), arm mean -0.09 rms 5.69; pend/arm rms per 5 s 1.79/21.1 1.06/7.3 0.95/6.7 0.81/3.4 0.60/1.2 0.57/1.3 0.99/9.3 0.89/4.1 0.90/4.9 1.12/7.4 0.97/5.6 0.85/4.5: no growth | no |
s12: before z the arm read +12.0 deg relative to the l2 zero (l2 ended frozen at +12.3), so the arm was probably not re-centered; the PID arm integral pulled the arm to its zero (mean -0.09), which may be ~12-14 deg off the mechanical center if l2's zero was also off. The first 5 s after the catch were the roughest PID start today (arm to +48 deg).
Saved as **releases/Final version Hybrid Controllers HW** (user request, 14:30): main.c (change 32), sdkconfig, 3 binaries (sha256 B396017D...8A87 = flashed), README with keys, flash command, swing-up changes 27-32 and the session 6 results table, best logs (PID s4 [change 29 firmware], PID s12, LQR l1, PP pp1) and all session 6 g logs in run_logs/.

## Session 7 (16 Dec 2026): push tests (measurement only, firmware unchanged: Final version Hybrid Controllers HW, change 32, sha256 B396017D...8A87)
Tools: `tools/push_run.py` (sends g, waits for the first capture, cues: short beep 2 s before, long beep = PUSH at +15/+30/+45 s after the capture, s at +60 s; three low beeps = not balancing, do not push; cue times saved as `<runlog>.cues.json`). Dry run 15:21 (`--dry --pushes 4,8,12 --stop 14`, no serial): cues on time within 10 ms. `sim_test/push_stats.py LOG` (per push: direction, kick, peak |th1|, |th0|, |u|, recovery to |th1| < 1 deg and |th0 - pre-push arm mean| < 5 deg held 1 s, fall + re-catch held >= 3 s, E-stop; pre-push pend rms, arm mean, % of time already in the recovery band, stall flag). Checked on old logs: no false pushes in pp1 / l1 holds; s12 has one natural 3.3 deg event at 31.6 s that it would flag as a push if a cue were there (so the kick size must be read with each push); g14 (old firmware, real tap) found at 45.3 s, fall, re-catch 4.5 s.
Procedure: one-finger sideways tap on the pendulum rod near the tip, aim for a 5-10 deg kick, push 1 one way, push 2 the other, push 3 the first way. Plan: PID, LQR, PP x3 interleaved (9 runs, 27 pushes).
Results, logs and tools: releases/Final version Hybrid Controllers HW/push_tests/.
| Run | Ctrl | Log | Catch | Push 1 | Push 2 | Push 3 | Notes |
|---|---|---|---|---|---|---|---|
| P1 (PID key 3 confirmed, 15:23; arm read -5.1 deg vs the old zero before z) | run_20261216_152335_g.log | 17.2 s (th1 -11.4, dth1 3.55, th0 -8.2) | **no push: the first catch fell on its own at +7.3 s** (24.5 s, arm -50.5, pend rms per s 0.67 0.52 0.80 1.88 0.90 1.14, arm -5..+27 deg) before push 1; re-catch at 31.6 s = 0.5 s before the push 1 cue | not found in the data | not found | **after the re-catch the whole 45 s hold was a 20.5 Hz +/-12 V chatter** (u saturated every cycle, pend rms 1.7-2.1 deg, arm -35..+36 deg, slow 0.25 Hz arm wander); no fall, no E-stop. A tap is not separable from this chatter (|dth1| change per 30 ms ~3.4 rad/s all the time). Run not usable as a push test. |
P1 note: the 20 Hz +/-12 V chatter is new for PID v4 (s2-s12: pend rms 0.63-1.24, |u| mean 5-7 V); it looks like the ~20 Hz chatter of change 2 (gearbox backlash limit cycle). The first hold (18-24 s) had no chatter (|u| max 6-7 V). Cause not shown by the log (rig/coupler state, or the large re-catch transient: arm swung -13..+36 deg in the first 2 s after it). Tool issue: cues are fixed to the FIRST capture, so a fall + re-catch can put a push right after a re-catch.
| P1b (PID key 3 confirmed, 15:26; arm +4.6 vs old zero before z) | run_20261216_152632_g.log | 4.7 s (th1 -11.4, dth1 3.15, th0 -7.2) | onset +16.4 s, dir -, kick 5.4, pk th1 5.7, arm to -35 then +50.1 -> **fall 3.3 s after the push** (24.4 s), re-catch 10.2 s later (34.6 s) | cue came 0.13 s after the re-catch: tool said "do not push" at the ready beep, "PUSH" at the cue; no push found in the data | cue 1.8 s after another re-catch (49.5 s); no push found after excluding the catch transient | **unprovoked fall at 46.4 s** (11.8 s into the 2nd hold, no cue near, arm -> +50.1). All holds today: irregular arm bursts to +/-25-35 deg every few s (pend rms per s 0.5-2.4); s2-s12 PID holds had arm rms 3-6. No 20 Hz chatter this run. No E-stop. |
P1b: push 1 is the only valid push (fell 3.3 s later; the pre-push hold already had arm bursts to -30 deg, so the fall cannot be blamed on the tap alone). PID today falls on its own (P1 at +7.3 s, P1b at +11.8 s of a hold); in session 6 all 10 PID first catches held 37-58 s. Rig state differs from session 6 (cause not shown by the logs).
Tool fixes after P1b (analysis/cue tools only, firmware unchanged): push_run.py cues PUSH only if balancing at the ready beep and at the cue with no fall/re-catch in between (else three low beeps); push_stats.py ignores the first 1 s after any capture (P1b push 3 was a false detection of the catch transient, kick 16.7).
| L1 (LQR key 1 "Stabilizer: LQR" confirmed, 15:37; arm +9.4 vs old zero before z, user said re-centered) | run_20261216_153750_g.log | 3.0 s (th1 5.3, dth1 -3.22, th0 7.7) | skipped (fell 5.3 s after the catch, arm 50.1) | skipped (swing-up 8.3-41.9 s, 33.6 s to re-catch) | cued at 48.0 s, **no push found** (max 30 ms dth1 change 0.6 rad/s); fell at 52.3 s (arm 50.3), 10.4 s into the hold, 4.3 s after the cue | **arm sat at +20..+47 deg in every hold (mean +29.9) with a ~1 Hz swing; all 3 holds ended at the 50 deg arm fallback**; pend mean +1.25 deg (session 6 holds +0.13..+0.59, PID today +0.30/+0.41). No E-stop. No push data. |
L1: the arm offset fits the known LQR/PP offset from a pendulum zero error (K: 22 x 1.25 deg / 1.5 ~ +18 deg static, plus the swing): with no arm integral the hold sits near the 50 deg fallback and falls from small swings. The zero was taken by zero_when_still (spread 0.00) with the pendulum hanging, but the hanging rest position has bearing friction too, so each z can be off by up to ~1 deg; for LQR/PP that is up to ~15-18 deg of arm offset. PID (arm integral) is not affected by this.
| PP1 (PP key 2 "Stabilizer: POLE_PLACEMENT" confirmed, 15:41; arm +22.9 vs the L1 zero before z, user confirmed arm centered) | run_20261216_154142_g.log | 3.0 s (th1 11.7, dth1 -3.00, th0 6.3) | skipped (fell 1.9 s after the catch, arm 50.3) | skipped (swing-up, no re-catch by 33 s) | - | **stopped by the user at 15:42:15 (s sent, push_run killed)**, no push data, no E-stop. Arm readings before each z today: -5.1, +4.6, +9.4, +22.9 deg (each vs the previous zero, user re-centered each time): possible arm encoder count loss, not checked yet. |
Arm encoder check 15:56-15:58 (board IDLE, PP): th0 read -43.1 deg without change from the stop (15:42) through 15:58:26, including after the user said the arm was re-centered by hand (15:57:54, 15:58:00). Status stream live. Either the arm was not moved, or the arm encoder does not count hand motion (e.g. encoder supply tied to the motor supply). Not resolved yet; runs paused.
Encoder diagnostic 16:00:06-16:00:52 ('e' on/off, board IDLE; user asked to turn the arm and nudge the pendulum during it, motor power on): all four pins A25 B26 A32 B33 read 0 the whole time, edge counters frozen (pen edgesA 488289 / edgesB 488266, arm edgesA 82137), th0 -43.1, th1 179.6 unchanged. If the arm/pendulum were moved in that window, NEITHER encoder is counting now (common cause: encoder supply/ground). Not yet confirmed that they were moved.
Encoder question resolved: the arm encoder counts (PP1b ran normally, arm guard passed). The frozen -43.1 deg reading before 16:02 means the arm was not moved by hand in the windows checked, not an encoder fault.
push_run.py: added an arm-encoder guard (sends s and aborts if th0 has not changed 0.5 s after g, or if no D-lines 3 s after g). Tool only.
| PP1b (PP key 2 confirmed, 16:02; user: arm centered, encoders fine) | run_20261216_160220_g.log | 4.9 s (th1 11.6, dth1 -2.75, th0 6.3) | skipped (fell 9.4 s after the catch at the arm fallback, th0 50.1, no push) | cued at 34.9 s (3rd hold, 7 s after its catch): **no push found** (max 30 ms dth1 change 0.8 rad/s) | cued at 49.9 s: **no push found** (max 1.1) | holds: 1st 9.4 s, 2nd 4.5 s (both ended at the 50 deg arm fallback, no push), 3rd 37 s until s (after its first 1 s): pend rms 1.01 (mean +0.69), **arm mean +21.7** (range +10.1..+38.7), mean |u| 5.23 V. No E-stop. No push data. |
PP1b: like L1, the LQR/PP holds sit ~+20-30 deg off the arm zero (pend mean +0.7..+1.25 deg after z; static offset = K_th1 x pend error / |K_th0|) and the unprovoked falls happen when the ~1 Hz arm swing on top of the offset reaches the 50 deg fallback.
