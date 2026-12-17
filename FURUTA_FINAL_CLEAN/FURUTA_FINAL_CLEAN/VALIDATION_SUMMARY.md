# Validation summary

End-to-end `run_all` passed on 2026-11-27 with MATLAB R2026a.

## Architecture

All five executable models passed the structural audit:

- embedded MATLAB Function converts desired torque to signed PWM;
- emergency-stop placeholder cuts PWM before the driver;
- PWM drives the H-bridge and DC Motor;
- the Ideal Torque Sensor is in series between motor and `arm_joint`;
- no controller applies desired torque directly to the joint.

The full five-state linearization retains motor current. Its commanded-torque/current realization has controllability rank 2 and observability rank 4 because the feed-forward conversion cancels the fast electrical relation. The documented quasi-static four-state mechanical reduction is fully controllable (rank 4) and is the plant used for PP/LQR synthesis.

## Upright tests

Both pole placement and LQR passed nonlinear electromechanical tests from 3 and 15 degree pendulum deviations. At 15 degrees, tail pendulum RMS was `1.3783e-4 deg` for pole placement and `1.1836e-5 deg` for LQR.

The gains, in state order `[theta0 theta0dot alpha alphadot]`, are:

```text
K_PP  = [-0.0506616972 -0.0356884666 0.331895832 0.0212129495]
K_LQR = [-0.889833627  -0.291696312  5.81955264  0.28236615]
```

## Energy and Stateflow tests

The energy controller was retuned for the real electrical actuator rather than the prior ideal torque source. It uses the same continuous reference law, a `50` energy gain, the protected actuator torque limit (`0.388263 N*m`), and a `0.01 N*m` startup pulse for `0.1 s`.

Both Stateflow paths reached Stabilize at `0.474 s`, made one transition, and finished in State 2:

| Stabilizer | Tail pendulum RMS | Tail arm RMS | Selection score | Selected |
|---|---:|---:|---:|---|
| LQR | 0.10031 deg | 0.083496 deg | 0.16081 | No |
| Pole placement | 1.161e-5 deg | 7.6058e-5 deg | 0.058839 | Yes |

The aggressive swing-up reaches the PWM cap and can emit recoverable variable-step solver warnings during the first 1.2 seconds. The run completes with finite signals and passes all capture, final-state, and tail-accuracy assertions. Before HIL, revisit current limiting, soft arm limits, and solver/local-solver settings using identified hardware parameters.

PID work remains deliberately on hold.
