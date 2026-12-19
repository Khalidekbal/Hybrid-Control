function H = hybrid_parameters
%HYBRID_PARAMETERS Stateflow thresholds shared by LQR and PP tests.

S=energy_swingup_parameters; A=actuator_parameters;
H.catchAngleDeg=S.test.captureAngleDeg;
H.catchSpeedRadPerSec=S.test.captureSpeedRadPerSec;
H.lossAngleDeg=25;
H.catchDwellSec=0;
H.overspeedRadPerSec=45;
H.swingupTimeoutSec=10;
H.recoveryExitSpeedRadPerSec=6;
H.recoveryExitAngleDeg=110;
H.swingupEntryDelaySec=0;
H.torqueLimitNm=A.torqueLimit;
H.test.initialPendulumAngleDeg=0;
H.test.stopTime=12;
end
