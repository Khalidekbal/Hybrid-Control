# Commands to run the hardware from MATLAB

Type these in the **Command Window** of the main MATLAB window, after `>>`. Copy the whole line and press Enter.
If you see `Choice:` instead of `>>`, the `run_all` menu is open: type `0` and press Enter.

**In an emergency use the motor switch or the E-stop. Do not type.**

## 1. Connect to the board

Motor power **off**. USB plugged in. Only one MATLAB may use the board.

```matlab
cd('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final\Rig')
rig_startup
open_system('furuta_esp32')
hwRun = 0; hwMode = 1; hwZero = 0;
set_param('furuta_esp32','SimulationMode','external')
set_param('furuta_esp32','SimulationCommand','connect')
set_param('furuta_esp32','SimulationCommand','start')
```

Check the link. The answer must be `external`:

```matlab
get_param('furuta_esp32','SimulationStatus')
```

- If it is already `external` (for example after **Hardware > Monitor & Tune**), skip this section.
- If `connect` gives an error, flash the board once (section 5), then connect again.

## 2. Run

**Before every run:** arm on its mark, pendulum hanging down and still, motor **on**, hand on the motor switch, stay clear of the arm.

**Zero the encoders**

```matlab
hwRun = 0; hwZero = hwZero + 1; set_param('furuta_esp32','SimulationCommand','update')
```

**Choose one controller**

```matlab
hwMode = 1; set_param('furuta_esp32','SimulationCommand','update')   % LQR
hwMode = 2; set_param('furuta_esp32','SimulationCommand','update')   % pole placement
hwMode = 3; set_param('furuta_esp32','SimulationCommand','update')   % PID
```

**Go (the arm moves right away)**

```matlab
hwRun = 1; set_param('furuta_esp32','SimulationCommand','update')
```

**Stop (the pendulum falls)**

```matlab
hwRun = 0; set_param('furuta_esp32','SimulationCommand','update')
```

For another run, prepare the rig and start again from **Zero**.
After an E-stop: release the button, then start again from **Zero**.

## 3. See and save the signals

```matlab
Simulink.sdi.view                                        % plots: hwLogSig and hwRawSig
Simulink.sdi.save('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final\Rig\results\my_run.mldatx')
```

| Signal | Columns |
|---|---|
| `hwLogSig` | arm angle [deg], arm speed [rad/s], pendulum angle [deg, 0 = upright], pendulum speed [rad/s], arm reference [deg], voltage [V], energy, pump, raw reference [deg], state, controller |
| `hwRawSig` | arm counts, pendulum counts, E-stop pin (1 = pressed), PWM (0 to 255), IN1, IN2 |

State: 0 = IDLE, 1 = SWINGUP, 2 = STABILIZE, 3 = ESTOP.

## 4. Disconnect

Always send **Stop** first, then:

```matlab
set_param('furuta_esp32','SimulationCommand','stop')
```

Then switch the motor off.

## 5. Flash the board

Only after you change the model or the gains, or if another program was put on the board. **Motor power off:** the motor can twitch.

```matlab
cd('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final\Rig')
rig_startup
load_system('furuta_esp32')
hwRun = 0;
slbuild('furuta_esp32')
```

Wait for **Deployed code to target successfully**, then go to section 1.

## 6. Dashboard (the same with buttons)

If the model is connected from section 1, send **Stop** and disconnect first (section 4). Only one of the two ways can use the board.

**Open the live dashboard**

```matlab
cd('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final')
run_all(4)
```

or without `run_all`:

```matlab
cd('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final\Rig')
rig_startup
furuta_dashboard
```

**Then use the buttons, in this order**

| Step | Button | Same as the command |
|---|---|---|
| 1 | **Connect**, wait about 1 minute | section 1 |
| 2 | Arm on its mark, pendulum still, motor on, hand on the switch | |
| 3 | **Zero (z)** | `hwZero = hwZero + 1` |
| 4 | **1 LQR**, **2 PP** or **3 PID** | `hwMode = 1`, `2` or `3` |
| 5 | **Go (g)**: the arm moves right away | `hwRun = 1` |
| 6 | **Stop (s)**: the pendulum falls | `hwRun = 0` |
| 7 | **Save log** | saves `Rig/results/dashboard_<date_time>.mat` |
| 8 | Motor off, then close the window with **x** | section 4 |

**Replay a saved run (no hardware needed).** Press **Play** in the window.

```matlab
cd('C:\Senior 2\Hybrid-Control\Furuta_Clean\2_MATLAB_Final\Rig')
rig_startup
furuta_dashboard('results\hw_session\onefile_lqr_r1.mat')      % LQR, 19 Dec 2026
furuta_dashboard('results\hw_session\onefile_pp_r1.mat')       % PP,  19 Dec 2026
furuta_dashboard('results\hw_session\onefile_pid_r1.mat')      % PID, 19 Dec 2026
```

Best earlier runs of LQR and PP, both at once:

```matlab
run_all(6)
```

**Show a simulation in the dashboard (no hardware needed)**

```matlab
S = run_simple_sim(1);      % 1 LQR, 2 PP, 3 PID; about 1 minute
furuta_dashboard(S)
```

For the last two, run `run_all(0)` once after opening MATLAB: it sets the paths.

## If something is wrong

| Problem | What to do |
|---|---|
| Connected, but nothing moves after Go | Motor switch on? E-stop released? Did you copy the whole line, with `set_param(...)`? |
| Error after `Choice:` | Type `0`, press Enter, then try again |
| `Undefined function or variable 'hwZero'` | Wrong MATLAB window, or the model is not open. Do section 1 |
| The arm angle stays 0 when you turn the arm by hand | Loose arm encoder wires (pins 25 and 26). **Do not run** |
| The arm runs to one side | Motor switch off |
| The link is lost | The board keeps running. Switch the motor off first, then connect again |
| It cannot find the board | It must be on COM5, and no other program may use that port |
