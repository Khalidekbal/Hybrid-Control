function A = actuator_parameters
%ACTUATOR_PARAMETERS Limits shared by every controller and hybrid model.

P = plant_parameters;
A.Kt = P.motor.Kt;
A.Ke = P.motor.Ke;
A.R = P.motor.R;
A.L = P.motor.L;
A.Vdc = P.bridge.supplyVoltage;
A.maximumPWM = P.bridge.maximumPWM;
A.maximumDuty = P.bridge.maximumDuty;
A.voltageLimit = P.bridge.voltageLimit;
A.currentLimit = A.voltageLimit/A.R;
A.torqueLimit = A.Kt*A.currentLimit;
A.emergencyThreshold = P.bridge.emergencyThreshold;
end
