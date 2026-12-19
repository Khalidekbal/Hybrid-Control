# Energy Swing-Up

The energy law is retained as its own module, but full validation is performed directly through the shared Stateflow supervisor and electromechanical plant with both LQR and pole-placement stabilizers. Only fast algebraic sign/convention checks are run separately.

PID is intentionally out of scope.
