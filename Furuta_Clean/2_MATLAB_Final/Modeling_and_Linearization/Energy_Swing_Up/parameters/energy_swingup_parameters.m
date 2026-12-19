function S = energy_swingup_parameters
%ENERGY_SWINGUP_PARAMETERS Reference-checked energy controller parameters.

P=plant_parameters; A=actuator_parameters;
S.coordinateConvention='theta1=0 downward; theta1=pi upright';
S.pendulum.mass=0.0484112289256446;
S.pendulum.comLength=0.0169865901085502;
S.pendulum.inertiaPivot=4.5675867290702e-5;
S.energy.lossAllowance=1.05;
S.energy.desired=S.energy.lossAllowance*2*S.pendulum.mass*P.gravity*S.pendulum.comLength;
S.control.kEnergy=50.0;
S.control.armPositionGain=0.030;
S.control.armRateGain=0.006;
S.control.torqueLimit=A.torqueLimit;
S.control.startupTorque=0.010;
S.control.startupDuration=0.100;
S.test.captureAngleDeg=15;
S.test.captureSpeedRadPerSec=7;
S.test.stopTime=12;
end
