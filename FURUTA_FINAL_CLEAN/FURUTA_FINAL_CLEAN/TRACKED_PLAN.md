# Tracked plan after Step 11

The electromechanical architecture, torque linearization, PP/LQR controllers, energy swing-up, and Stateflow handoff tests are complete. Pole placement is the selected simulation stabilizer; retain LQR as the comparison controller.

## Next work, in order

1. Data acquisition and parameter estimation: identify motor resistance/inductance/constants, drivetrain inertia/friction, joint damping, pendulum mass properties, PWM dead zone, supply sag, and sensor offsets.
2. Replace the `ESP Emergency Stop Placeholder` with the acquired ESP32 signal. Keep the implemented behavior: asserted emergency input forces PWM to zero before the bridge.
3. Implement and validate arm end stops/soft limits in Stateflow, including controlled deceleration and SafeStop behavior.
4. Re-linearize and redesign PP/LQR from identified parameters; repeat 3 and 15 degree tests and swing-up handoffs.
5. ESP32 HIL: sample timing, PWM quantization, encoder wrapping, latency, packet loss, current limiting, watchdog, and emergency-stop tests.
6. Revisit solver/local-solver settings and smooth or rate-limit the aggressive swing-up command before hardware tests.
7. PID/PID2/PID Autotuned remain on hold. If resumed, investigate a new torque-domain tuning method against the identified electromechanical plant; do not reuse the unstable legacy cascade unchanged.
8. Build the GUI/dashboard and digital twin only after the acquisition/HIL signal contract is stable.

Do not reintroduce direct-joint-torque helpers. Every future controller must output desired torque into the shared MATLAB Function and electrical actuator path.
