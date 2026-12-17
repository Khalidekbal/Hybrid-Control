function P = plant_parameters
%PLANT_PARAMETERS Single authoritative parameter record for the clean project.

P.gravity = 9.80665;
P.motor.name = 'JGA25-370, 12 V, 250 rpm, 34:1 gearbox';
P.motor.ratedVoltage = 12;
P.motor.noLoadSpeedRPM = 250;
P.motor.stallCurrent = 1.2;
P.motor.gearRatio = 34;
P.motor.Ke = P.motor.ratedVoltage/(P.motor.noLoadSpeedRPM*2*pi/60);
P.motor.Kt = P.motor.Ke;
P.motor.K = P.motor.Kt;
P.motor.KVPerRPM = P.motor.ratedVoltage/P.motor.noLoadSpeedRPM;
P.motor.R = P.motor.ratedVoltage/P.motor.stallCurrent;
P.motor.L = 9e-4;
P.motor.J = 0.0024;
P.motor.b = 0.0055;
P.motor.stallTorque = P.motor.Kt*P.motor.stallCurrent;

P.bridge.supplyVoltage = 12;
P.bridge.maximumPWM = 180;
P.bridge.maximumDuty = P.bridge.maximumPWM/255;
P.bridge.voltageLimit = P.bridge.supplyVoltage*P.bridge.maximumDuty;
P.bridge.emergencyThreshold = 0.5;

P.joints.armDamping = 0;
P.joints.pendulumDamping = 0;
P.equilibrium.downward = 0;
P.equilibrium.upright = pi;

P.test.stopTime = 6;
P.test.initialDeviationsDeg = [3 15];
P.simulation.solver = 'ode15s';
P.simulation.maxStep = 1e-3;
end
