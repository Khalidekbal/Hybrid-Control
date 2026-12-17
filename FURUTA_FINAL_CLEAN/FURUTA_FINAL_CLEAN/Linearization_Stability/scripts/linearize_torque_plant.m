function plant = linearize_torque_plant
%LINEARIZE_TORQUE_PLANT Linearize tau_cmd through PWM, motor and measured joint torque.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
file = configure_linearization_model;
model = 'furuta_torque_linearization_plant';
load_system(file);
cleanup = onCleanup(@() close_system(model,0));

io(1)=linio([model '/TauCmd'],1,'input');
io(2)=linio([model '/PS-Simulink' newline 'Converter3'],1,'output');
io(3)=linio([model '/PS-Simulink' newline 'Converter'],1,'output');
io(4)=linio([model '/PS-Simulink' newline 'Converter2'],1,'output');
io(5)=linio([model '/PS-Simulink' newline 'Converter1'],1,'output');
io(6)=linio([model '/Motor Current PS'],1,'output');

plant.generated=datetime('now');
plant.input='desired_joint_torque_Nm_through_electrical_plant';
plant.stateOrder={'theta0','theta0_dot','alpha','alpha_dot','motor_current'};
plant.downward=onePoint(model,io,0,'downward');
plant.upright=onePoint(model,io,pi,'upright');
plant.upright.reduced=reduceElectrical(plant.upright.A,plant.upright.B);

folder=fullfile(root,'Linearization_Stability','data');
save(fullfile(folder,'torque_electromechanical_linearization.mat'),'plant');
writematrix(plant.upright.A,fullfile(folder,'upright_A_full.csv'));
writematrix(plant.upright.B,fullfile(folder,'upright_B_full.csv'));
writematrix(plant.upright.reduced.A,fullfile(folder,'upright_A_reduced.csv'));
writematrix(plant.upright.reduced.B,fullfile(folder,'upright_B_reduced.csv'));
writematrix(plant.upright.poles,fullfile(root,'Linearization_Stability','results','upright_poles.csv'));

assignin('base','CleanTorquePlant',plant);
fprintf('TORQUE_ELECTROMECHANICAL_LINEARIZATION_PASS\n');
fprintf('Full ranks: ctrb=%d obsv=%d; reduced ctrb=%d\n', ...
    plant.upright.controllabilityRank,plant.upright.observabilityRank, ...
    plant.upright.reduced.controllabilityRank);
clear cleanup
end

function result=onePoint(model,io,angle,label)
set_param([model '/arm_joint'],'PositionTargetSpecify','on', ...
    'PositionTargetPriority','High','PositionTargetValue','0', ...
    'PositionTargetValueUnits','rad');
set_param([model '/pendulum_joint'],'PositionTargetSpecify','on', ...
    'PositionTargetPriority','High','PositionTargetValue',sprintf('%.17g',angle), ...
    'PositionTargetValueUnits','rad');
set_param(model,'SimulationCommand','update');
op=operpoint(model);
raw=minreal(linearize(model,io,op),1e-9);
assert(size(raw.A,1)==5,'Expected five electromechanical states.');
T=raw.C;
assert(size(T,1)==5 && rank(T)==5,'Measured-state transform is singular.');
result.label=label;
result.A=real(T*raw.A/T);
result.B=real(T*raw.B);
result.C=eye(5);
result.D=real(raw.D);
result.poles=eig(result.A);
result.controllabilityRank=rank(ctrb(result.A,result.B));
result.observabilityRank=rank(obsv(result.A,result.C));
result.operatingPoint=op;
end

function reduced=reduceElectrical(A,B)
Amm=A(1:4,1:4); Ame=A(1:4,5); Aem=A(5,1:4); Aee=A(5,5);
Bm=B(1:4); Be=B(5);
assert(abs(Aee)>1e-6,'Electrical state cannot be quasi-statically eliminated.');
reduced.A=Amm-Ame*(Aem/Aee);
reduced.B=Bm-Ame*(Be/Aee);
reduced.C=eye(4); reduced.D=zeros(4,1);
reduced.poles=eig(reduced.A);
reduced.controllabilityRank=rank(ctrb(reduced.A,reduced.B));
end
