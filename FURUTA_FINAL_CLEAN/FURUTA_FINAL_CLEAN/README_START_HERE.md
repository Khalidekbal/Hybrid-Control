# FURUTA FINAL CLEAN

This project contains one canonical electromechanical Furuta plant and only torque-command PP/LQR controllers. Desired torque is converted by an embedded MATLAB Function into signed PWM. PWM drives the electrical H-bridge/DC-motor path, and only measured motor torque is applied to the first Multibody joint.

Run:

```matlab
cd('<project folder>')
run_all_torque_models
```

(Renamed from `run_all` on 17 Dec 2026: `run_all` is now the menu for the whole project, option 8 runs this.)
`run_all_torque_models` rebuilds the base model, linearizes the complete torque-command/electrical path, redesigns PP/LQR, validates 3/15 degree regulation, and tests energy swing-up under Stateflow with both stabilizers before selecting the better result.

Validated on MATLAB R2026a. Both upright controllers settle from 3 and 15 degrees. Both Stateflow energy-swing-up tests capture Stabilize at 0.474 s and finish in State 2; pole placement is the current selected stabilizer. See `VALIDATION_SUMMARY.md` and the CSV files in each `results` folder.

The imported motor shaft direction is opposite the arm-joint coordinate. The MATLAB Function therefore evaluates the reference equation using `omegaMotor=-theta0dot`:

```text
Vcmd = R*(tauCmd/Kt) + Ke*omegaMotor
PWM  = clamp(255*Vcmd/12, -180, 180)
```

The emergency-stop input is an ESP placeholder and cuts PWM to zero. Hardware acquisition/debouncing is intentionally deferred.

Every saved model has a relocatable initialization callback. You can open a model in a fresh MATLAB session and press **Run**; it automatically locates and executes `setup_project.m`. Running `setup_project` manually remains supported but is no longer required.

Mechanics Explorer is enabled for every model and opens when the model updates or starts simulation. Each model contains exactly one Simscape Solver Configuration block.

PID, PID2, PID Autotuned, direct-joint-torque helpers, legacy voltage controllers, duplicate versions and generated caches are intentionally excluded.
