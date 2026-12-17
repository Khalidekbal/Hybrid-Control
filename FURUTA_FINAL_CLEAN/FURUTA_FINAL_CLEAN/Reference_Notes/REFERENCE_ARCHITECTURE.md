# Reference Architecture Audit

Audited source: `Senior2Projects/Furuta-Pendulum`, `Full_Simulation.slx`, source commit `19874f9`.

The reusable topology is:

`energy/LQR -> Stateflow -> desired torque -> MATLAB torque_to_pwm -> PWM/H-bridge/DC motor -> Ideal Torque Sensor -> first Multibody joint`.

The reference function uses `V = R*(tau/Kt) + Ke*omega` and clamps signed PWM to +/-180. This clean project retains that equation with the reconciled motor parameters. It does not copy the reference's hardcoded resistance, gains, CAD parameters, direction split, or unavailable absolute `E:\...\Trial_5_DataFile.m` dependency.
