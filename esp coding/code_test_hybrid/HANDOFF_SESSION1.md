# Furuta pendulum: handoff, session 1

Written 15 Dec 2026. Project: MCT411 Hybrid Control, Ain Shams University.

**Status:** the swing-up controller is rewritten and works in simulation. It has **not** been built with ESP-IDF, flashed, or run on the real rig. LQR tuning has not started.

**Goal now:** get the swing-up working on hardware, watching the arm and pendulum angles on the serial terminal, until the pendulum reaches a state LQR can catch. Then remind the user that swing-up is achieved and move on to LQR.

---

## 1. Where things are

Root: `C:\Senior 2\Hybrid-Control`

| Path | What it is |
|---|---|
| `esp coding\code_test_hybrid\main\main.c` | Current firmware (v6, new swing-up). **Work here.** |
| `esp coding\code_test_hybrid\backup\main_v5_backup.c` | The user's firmware before my changes |
| `esp coding\code_test_hybrid\sim_test\` | My simulator. It compiles the real `main.c` against a simulated rig |
| `Project Description F26.pdf` | Project requirements |
| `FURUTA_FINAL_CLEAN555\FURUTA_FINAL_CLEAN\FinalEspTune_Hardware\README.md` | Motor fit from measured data, and the corrected voltage-input plant |
| `FURUTA_FINAL_CLEAN555\FURUTA_FINAL_CLEAN\ESP32_HIL\Standalone_Tests\HANDOFF_DRAFT.md` | Earlier bench-test plan (dead zone, sign checks) |
| `FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\Parameter-Estimation\` | Measured data and the estimation session |

Toolchain: ESP-IDF v5.3.2 at `C:\esp\v5.3.2\esp-idf`, classic ESP32, flashing over UART, monitor at 115200 baud. The COM port is unknown (the IDE shows "detect"). The files in `build\` date from 14 Dec, so they are the **old** firmware.

## 2. Hardware

| Item | Value | Source |
|---|---|---|
| Pendulum mass | 40 g | User |
| Pendulum length | 135 mm | User |
| Motor axis to pendulum | 57.3 mm | User |
| Motor | GA25-370, 12 V, 250 RPM no-load, about 34:1, stall about 1.2 A | Shop page |
| Pendulum encoder | 600 PPR, 2400 counts/rev | Shop page, code |
| Arm encoder | 1496 counts/rev | Code; not verified on the rig |
| Driver | L298N, PWM on ENA at 5 kHz, 8 bit | Code |

Pins: ENA 5, IN1 19, IN2 21, arm encoder 25/26, pendulum encoder 32/33, E-stop 23.

**E-stop:** GPIO23 HIGH means stop, with the internal pull-up on. If nothing pulls the pin to GND, the firmware refuses to start ("E-STOP held"). An IDE chat panel described a different version with `ESTOP_ACTIVE_LEVEL`; that is not in the file on disk. Ask the user how the button is wired before changing this.

**Angles in the code:** `theta0` is the arm, 0 at center. `theta1` is the pendulum, 0 upright and ±180° hanging. The loop runs at 200 Hz.

## 3. What I changed in `main.c`

**Why the old swing-up was a problem.** It commanded motor voltage directly. In simulation the arm ran out to 75-87° and often tripped the 85° cutoff. At handoff the arm was typically about 50° off center, which leaves LQR little travel to catch the pendulum.

**New swing-up law** (`compute_swingup_volts`):
1. The pendulum energy sets an **arm angle target**, capped at `SWING_ARM_DEG` = 38°.
2. A PD loop on the arm encoder tracks that target, so the result depends much less on the L298N and gearbox dead zone.
3. The pendulum state is predicted 95 ms ahead (`SWING_LEAD_S`) to cancel filter and arm lag.
4. The target shrinks as the energy approaches the upright value, so the arm is near center at the top.
5. `pumpScale` self-adjusts: 15% softer after going over the top, 20% harder after 1.75 s of stalling. It is kept between trials until reset.

**New handoff condition** (`capture_ready`). All four must hold:
- `|theta1|` < 18°
- `|theta1 + dtheta1/w0|` < 0.25 rad (the unstable part of the motion)
- `|theta0|` < 40°
- `|dtheta0|` < 8 rad/s

**Also:** lengths corrected to 135 and 57.3 mm (they were 130 and 55).

**Not changed:** all stabilizer gains (LQR, pole placement, PID), pins, signs, filters, E-stop logic and the 85° hard cutoff.

### Serial keys

| Key | Action |
|---|---|
| `z` | Zero both encoders: arm centered, pendulum hanging still |
| `i` | **New.** Measure the pendulum's natural frequency from a free swing |
| `w` | **New.** Swing-up only. Stops the motor at handoff, or after 20 s |
| `g` | Swing-up then balance. **Do not use yet** (section 5) |
| `b` | Balance only |
| `s` | Stop |
| `1` `2` `3` | Select LQR, pole placement, PID |
| `p` `m` | Toggle printing, toggle CSV output |

Messages to look for:
```
>> ID period=0.608s w0sq=109.2 (now in use until reset)
>> CAPTURE t=2.33s th1=17.9 dth1=-2.88 th0=-5.3 dth0=0.04 armMax=35
>> TIMEOUT closest=12.0 deg from upright armMax=38
```

## 4. Simulation results

Both versions ran on the same 300 simulated rigs, with a 20 s limit. Friction, inertia, motor constants, driver drop and driver behaviour were varied at random.

| | Old (v5) | New (v6) |
|---|---|---|
| Reached its own handoff condition | 176 / 300 | 298 / 300 |
| Arm hit the 85° cutoff | 58 / 300 | 0 |
| Median of the largest arm angle | 80° | 37° |
| Median arm angle at handoff | 50° | 3° |
| Median time to handoff | 1.5 s | 3.6 s |

- With the pendulum frequency known (what `i` provides), v6 reached handoff in 300 / 300, median 3.1 s.
- The two versions use different handoff conditions, so the first row is not a pure comparison.
- v6 is slower. That is the price of keeping the arm near center.

**What the simulation does not prove:** friction ranges are guesses, and backlash, cable drag, flex, supply sag and encoder noise are not modelled. The motor values come from the project's fit and the shop page, not from a fresh test.

## 5. What I understand about the LQR problem

**The 5-state A and B the user supplied should not be used for LQR design.**
1. No back-EMF: the arm-speed column is zero in the current row.
2. Motor rotor inertia appears to be missing. The model gives about 245 rad/s² of arm acceleration per volt. The project's own motor fit gives about 26.
3. The matrices imply an arm radius of about 91 mm, not 57.3 mm.

The project's `FinalEspTune_Hardware\README.md` independently says the torque-only connection held the motor shaft at zero speed.

**Corrected 4-state model**, states `[theta0, dtheta0, theta1, dtheta1]`, input in volts. It uses the fitted motor (Kt 0.1668, R 4.2 Ω, J 0.00149, b 0.00817) and the user's dimensions, with pendulum inertia raised 15% as a guess for the hub and shaft:
```
A = [0   1      0       0
     0  -9.63   9.55    0
     0   0      0       1
     0  -5.33   100.07 -0.02]
B = [0; 25.86; 0; 14.32]
```
Unstable pole: about +9.9 rad/s. Recompute this with the measured `w0sq`, since `w0sq = m*g*l/J1`.

**Simulated handoff test** (60 rigs, `g` mode, still balanced for more than 3 s at the end):

| LQR gains, `u = -Kx` | Balanced |
|---|---|
| Current firmware `[-1.5, -0.8, 22, 2.2]` | 0 / 60 |
| `[-3.0, -1.8, 60, 6.0]` | 28 / 60 |
| Corrected model `[-5.5, -2.75, 81, 8.3]` | 48 / 60 |

The last row used Q = diag(2, 0.05, 20, 0.2), R = 0.05, Ts = 5 ms. Treat it as a **starting point only**; it has never run on hardware and is not in the firmware.

**PID sign bug:** mode `3` computes `u = +(22*th1 + ...)` while LQR computes `u = -(22*th1 + ...)`. The signs are opposite, so PID would push the wrong way. I left it unfixed. Don't run it until it is corrected.

## 6. What I could not do

- **Build or flash.** My shell on the PC was an isolated Linux environment with no access to the COM ports or the Windows ESP-IDF install. I only checked `main.c` with GCC against stand-in ESP headers, so ESP-IDF could still report errors.
- **Send serial keys.** I could view the IDE but not type in it.
- **Watch the live angles.** No serial monitor was open when I looked, so there is **no hardware data** from this session.
- **Verify physical facts:** motor and encoder signs, arm counts per revolution, dead zone, real pendulum frequency, E-stop wiring.
- **Run MATLAB or Simulink.** I read project notes and parameter files only. `main.c` is hand-written C; the project brief asks for the controller to be built from Simulink/Stateflow, so this still has to be carried over.

## 7. Next steps

### A. Swing-up on hardware
1. Build `main.c` and fix any ESP-IDF compile errors without changing behaviour.
2. Find the COM port, flash, and log the serial output to a file.
3. **Motor power off:** press `z`, then turn the arm and pendulum by hand. A half turn of the pendulum should change `th1` by 180°. Check the arm angle against a known angle too.
4. **Sign check:** confirm a positive voltage increases `th0`. The `f` and `r` jog keys do not work as a test, because the idle state stops the motor on the same tick. Add a short, low-voltage timed pulse if needed.
5. Press `i`, hold the arm still, lift the pendulum about 30° and release. Put the measured value in `PEND_W0SQ_DEFAULT`.
6. Let it settle, press `z`, then `w`. Repeat about 10 times and log each run.
7. Tune one value at a time:

| Seen on the terminal | Change |
|---|---|
| Arm runs straight to one side | Cut power. A motor or encoder sign is wrong |
| Arm doesn't move at the start | Raise `SWING_KP`, or `SWING_KICK_DEG` |
| Swings grow, then stall below the top | Raise `SWING_K_E`, then `SWING_ARM_DEG` (stay under 50°) |
| Pendulum keeps spinning over the top | Lower `SWING_K_E` |
| Arm buzzes or shakes | Lower `SWING_KP` or adjust `SWING_KD` |
| Reaches the top but no `CAPTURE` | Read `dth1` and `th0` there to see which condition fails |

**Suggested finish line:** at least 9 of 10 `w` runs print `CAPTURE`, with the arm under 60° and no E-stop. Then tell the user: **"Swing-up goal achieved. Next: tune the LQR."**

### B. LQR, only after A
1. Rebuild the model with the measured `w0sq` and, ideally, a fresh motor step test.
2. Design with `dlqr` at 5 ms, including the velocity filter (`VEL_LPF_ALPHA` 0.18).
3. Test in the simulator, then with `b` (balance only), holding the pendulum near upright.
4. Use `g` only once `b` balances reliably.

### C. Later, from the project brief
Pole placement and PID, Stateflow version, dashboard, digital twin, performance comparison, report.

## 8. Using the simulator

Needs GCC. On Windows use WSL or MinGW. From `sim_test`:
```bash
gcc -O3 -w -Imock -DSRC='"../main/main.c"' sim.c -o sim -lm

# arguments: rig number, key to press, print telemetry (0/1), seconds
STOPCAP=1 ./sim 1 w 1 22         # one run with telemetry
STOPCAP=1 IDW=1 ./sim 1 w 0 22   # IDW=1 gives it the true pendulum frequency

# many rigs at once
for s in $(seq 5001 5100); do STOPCAP=1 ./sim $s w 0 22 | grep '^R'; done | python3 stats.py test
```
- Rig 0 is the nominal rig. Other numbers are random variations.
- `STOPCAP=1` ends a run at the first handoff. Leave it unset to test balancing with `g`.
- In swing-only mode a timeout also ends in idle. `stats.py` counts only runs under 19.9 s as successes.
- `lqr_corrected_model.py` reproduces the corrected model and gains (needs NumPy and SciPy).

## 9. Safety

- The user must be at the rig with a hand on the motor power switch for every powered run.
- Ask before each flash and before each command that moves the motor (`w`, `g`, `b`).
- Flash and zero with motor power off.
- Keep the 85° cutoff, the 75° brake and the E-stop. Send `s` if anything looks wrong.

