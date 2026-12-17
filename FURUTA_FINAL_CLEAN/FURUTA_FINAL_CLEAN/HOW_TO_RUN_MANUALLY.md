# How to open and run everything by hand (MATLAB only)

This guide covers the project without the AI helper scripts. Everything goes through the MATLAB Command Window, the Simulink models and the dashboard window. You don't need Python, `hw_session`, `hw_go.py` or `hw_stats.py`; those were only my automation.

---

## 0. What you need

- **MATLAB R2026a** with Simulink, Simscape, Simscape Multibody, Stateflow, the Control System Toolbox and Embedded Coder.
- **Simulink Support Package for Arduino Hardware**, with the ESP32 board installed.
- **The ESP32 on USB**, port **COM5**. If Windows gives it another number, change the COM port under Hardware Settings → Target hardware resources → Host-board connection in `furuta_esp32.slx`.
- **Only one program on COM5 at a time.** Close any other MATLAB, the Arduino IDE, PuTTY or the old `furuta_serial.py` before you connect.

---

## Quick start: `run_all`

```matlab
cd('C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN')
run_all
```

`run_all` does the whole set-up:
- adds the paths;
- loads all parameters into the workspace as `R`;
- sets the board variables `hwRun`, `hwMode` and `hwZero`;
- prints the controller gains.

Then it shows a menu:
1. simulate one controller and watch it in the dashboard;
2. simulate all three;
3. show the LQR and PP designs;
4. **live dashboard on the rig**;
5. flash the ESP32;
6. replay the best rig runs;
7. open the Simulink models.

`run_all(4)` goes straight to option 4. The sections below explain the same steps one by one.

---

## 1. Every time you open MATLAB (what `run_all` does for you)

```matlab
cd('C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\Rig')
rig_startup          % adds all Rig sub-folders to the path
```

Everything below assumes you did this first.

### Where things are (inside `Rig/`)

| Folder | What is in it |
|---|---|
| `params/furuta_rig_params.m` | **All numbers in one file**: the fitted plant, the controller gains (LQR, PP, PID), swing-up, safety limits |
| `plant/` | Simscape plant of the real rig (DC motor + arm + pendulum), `furuta_rig_plant_lib.slx` |
| `controller/` | Shared controller library `furuta_ctrl_lib.slx` (Stateflow supervisor + LQR/PP/PID + swing-up), `design_lqr.m`, `design_pp.m` |
| `sim/` | Closed-loop simulation model `furuta_rig_sim.slx` and `run_rig_sim.m` |
| `validation/` | Plant checks against the equations and the rig logs |
| `hardware/` | ESP32 model `furuta_esp32.slx` (the same controller block), `hw_params.m`, encoder driver in `src/` |
| `dashboard/furuta_dashboard.m` | Dashboard + digital twin (live and replay) |
| `releases/` | Saved good versions: `LQR_v2_20261217`, `PP_v2_20261217` (each has a README, the build, the sources and the best runs) |
| `results/` | Run logs, plots, CSV files |

The history of every change and run is in `MATLAB_LOG.md` in the project root.

---

## 2. Look at the models

```matlab
open_system('furuta_rig_sim')        % full closed loop in simulation (plant + controller)
open_system('furuta_ctrl_lib')       % the controller library: double-click the Stateflow chart
open_system('furuta_rig_plant_lib')  % the Simscape plant
open_system('furuta_esp32')          % the hardware model that runs on the ESP32
```

In `furuta_ctrl_lib`, the chart holds the states **IDLE → SWINGUP ⇄ STABILIZE → ESTOP**. The capture guard and the safety transitions are written on the arrows.

---

## 3. Run a simulation (no hardware)

```matlab
S = run_rig_sim(1);      % 1 = LQR, 2 = PP, 3 = PID; 61 s, starts hanging down, 'go' at 1 s
furuta_dashboard(S)      % watch it in the dashboard (replay), press Play
```

To plot it yourself, use `S.t` with the columns of `S.log`: θ0 deg, dθ0, θ1 deg, dθ1, ref, u, E, pump, refRaw, state and mode. Or open `furuta_rig_sim` and press **Run**; the scopes are inside the model.

Other ready-made studies:

```matlab
T = sim_campaign;        % all three controllers, timing table
T = lqi_sim_study;       % old vs new LQR, with a 1 deg imbalance and small kicks
```

These are SIMULATION results. Never present them as rig results.

---

## 4. Re-do the controller designs

```matlab
design_lqr                       % prints K, Ki and the poles of the current LQR (v2)
design_pp                        % prints the poles of the old (main.c) PP gains
D = design_pp([-25.2+12.21i -25.2-12.21i -7.991 -2.102 -0.5])   % the PP v2 design
```

To use new gains on the rig:
1. Write them into `params/furuta_rig_params.m` (`C.K_LQR`, `C.KI_LQR`, `C.K_PP`, `C.KI_PP`, `C.pid.*`).
2. Flash the board again (section 5). The gains are compiled into the board, so changing them in MATLAB alone does nothing on the rig.

---

## 5. Flash the controller to the ESP32

Do this only when the model or the gains changed. The board keeps its program after a power-off.

1. Switch the **motor power OFF**. The motor can twitch during a flash.
2. In MATLAB, after `rig_startup`:
   ```matlab
   hw_params                        % default values of hwRun / hwMode / hwZero
   load_system('furuta_esp32')
   slbuild('furuta_esp32')          % builds, then downloads to COM5 (about 1-2 min)
   ```
   Wait for **"Deployed code to target successfully"**.

   Instead of `slbuild`, you can open `furuta_esp32.slx` and press **Hardware → Monitor & Tune**. That builds, flashes, connects and starts in one go. If you do that, skip the dashboard's Connect: control it from the model (section 7) or close the model first.

Flashing replaces the ESP-IDF firmware. To put the ESP-IDF firmware back, use the esptool command in
`esp coding/code_test_hybrid/releases/Final version Hybrid Controllers HW/README.md`.

---

## 6. Run the rig from the dashboard (normal way)

```matlab
furuta_dashboard
```

1. Click **Connect** and wait about 1 minute, until the plots move and the text says "Connected". Connect does **not** flash; it uses the program already on the board (section 5).
2. Prepare the rig:
   - centre the arm **by hand on its mark**;
   - let the pendulum **hang down and still**;
   - switch the **motor on**;
   - keep your hand on the motor switch.
3. Click **Zero (z)**. It sets both angles to zero at this position.
4. Choose the controller: **1 LQR**, **2 PP** or **3 PID**. The info line shows its gains.
5. Click **Go (g)**. The banner turns orange during SWING-UP and green during STABILIZE.
6. Click **Stop (s)** to end the run. Nothing stops it automatically.
7. Click **Save log**. It writes `Rig/results/dashboard_<date_time>.mat`.
8. Close the window with **×**. That also sends a stop and disconnects.

**E-stop:**
- Pressing the **physical E-stop** stops the motor, and the banner shows *E-STOP (pressed)*.
- The E-stop stays latched after you release the button; the banner then shows *E-STOP: press Go*.
- Click **Go** to start again. Go is refused while the button is still pressed.

**If the dashboard says the link to the board was lost:** the board keeps doing what it was doing. Stop it with the **E-stop or the motor switch**, then click Connect again. Unplugging and replugging USB also resets the board.

**Replay a saved run:**
```matlab
furuta_dashboard('results\hw_session\sl_lqi_r2.mat')                          % any saved run
furuta_dashboard('releases\LQR_v2_20261217\runs\lqr_v2_best_run_r2.mat')       % best LQR
furuta_dashboard('releases\PP_v2_20261217\runs\pp_v2_best_run_r1.mat')         % best PP
```
Press **Play**.

---

## 7. Run the rig without the dashboard (from the model)

If you used **Monitor & Tune** (section 5), the model is connected. The run is controlled by three workspace variables. After each change, press **Ctrl+D** in the model, or type the `update` line:

```matlab
hwRun = 0; hwZero = hwZero + 1; set_param('furuta_esp32','SimulationCommand','update')   % zero (z)
hwMode = 1;                     set_param('furuta_esp32','SimulationCommand','update')   % 1 LQR, 2 PP, 3 PID
hwRun = 1;                      set_param('furuta_esp32','SimulationCommand','update')   % go (g)
hwRun = 0;                      set_param('furuta_esp32','SimulationCommand','update')   % stop (s)
set_param('furuta_esp32','SimulationCommand','stop')                                      % disconnect
```

- After an E-stop: release the button, then send `hwRun = 0` and then `hwRun = 1`.
- The signals appear in the **Simulation Data Inspector**: `hwLogSig` (θ0, dθ0, θ1, dθ1, ref, u, E, …, state, mode) and `hwRawSig` (raw encoder counts, E-stop pin, PWM).

---

## 8. Safety (do not change)

All of these are inside the Stateflow chart on the ESP32. They work with or without MATLAB connected.

- **E-stop** (GPIO 23) or **|θ0| > 85°** → ESTOP, motor off.
- **75°** → brake.
- **|θ1| > 35° or |θ0| > 50°** during STABILIZE → back to SWINGUP (fallback).

Before every run: arm on its mark, pendulum hanging still, hand on the motor switch.
