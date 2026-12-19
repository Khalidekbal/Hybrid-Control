%% SETUP_PROJECT Configure paths and the shared electromechanical workspace.
CleanRoot = fileparts(mfilename('fullpath'));
addpath(CleanRoot, ...
    fullfile(CleanRoot,'Base_Model','parameters'), ...
    fullfile(CleanRoot,'Base_Model','scripts'), ...
    fullfile(fileparts(CleanRoot),'Simple_Simulation'), ...
    fullfile(CleanRoot,'Torque_Input_Controllers','scripts'), ...
    fullfile(CleanRoot,'Energy_Swing_Up','parameters'), ...
    fullfile(CleanRoot,'Energy_Swing_Up','scripts'), ...
    fullfile(CleanRoot,'Hybrid_Stateflow','parameters'), ...
    fullfile(CleanRoot,'Hybrid_Stateflow','scripts'));

P = plant_parameters;
Actuator = actuator_parameters;
motor_R = P.motor.R;
motor_L = P.motor.L;
motor_K = P.motor.K;
motor_Ke_V_per_rpm = P.motor.KVPerRPM;
motor_J = P.motor.J;
motor_b = P.motor.b;
arm_joint_b = P.joints.armDamping;
pendulum_joint_b = P.joints.pendulumDamping;

if exist('energy_swingup_parameters','file') == 2
    TorqueSwingUp = energy_swingup_parameters;
end
if exist('hybrid_parameters','file') == 2
    HybridControl = hybrid_parameters;
end

% Models are intentionally portable and resolve their recorded parameters
% from the MATLAB base workspace, regardless of which build function calls setup.
assignin('base','P',P);
assignin('base','Actuator',Actuator);
assignin('base','TorqueActuator',Actuator);
assignin('base','motor_R',motor_R);
assignin('base','motor_L',motor_L);
assignin('base','motor_K',motor_K);
assignin('base','motor_Ke_V_per_rpm',motor_Ke_V_per_rpm);
assignin('base','motor_J',motor_J);
assignin('base','motor_b',motor_b);
assignin('base','arm_joint_b',arm_joint_b);
assignin('base','pendulum_joint_b',pendulum_joint_b);
if exist('TorqueSwingUp','var'), assignin('base','TorqueSwingUp',TorqueSwingUp); end
if exist('HybridControl','var'), assignin('base','HybridControl',HybridControl); end
designFile=fullfile(CleanRoot,'Torque_Input_Controllers','parameters','torque_controller_design.mat');
if isfile(designFile)
    savedDesign=load(designFile,'design');
    K_CleanPP=savedDesign.design.polePlacement.K;
    K_CleanLQR=savedDesign.design.lqr.K;
    assignin('base','K_CleanPP',K_CleanPP);
    assignin('base','K_CleanLQR',K_CleanLQR);
    assignin('base','K_TorqueLQR',K_CleanLQR);
end
if ~evalin('base','exist(''HybridStabilizerSelect'',''var'')')
    assignin('base','HybridStabilizerSelect',0);
end

fprintf('Modeling_and_Linearization ready: %s\n',CleanRoot);
