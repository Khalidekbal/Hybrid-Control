function file = configure_hybrid_model
%CONFIGURE_HYBRID_MODEL Install shared function/electrical path and PP/LQR selection.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
design=design_torque_controllers;
assignin('base','K_CleanPP',design.polePlacement.K);
assignin('base','K_CleanLQR',design.lqr.K);
assignin('base','K_TorqueLQR',design.lqr.K); % compatibility inside copied subsystem
assignin('base','TorqueActuator',Actuator);
assignin('base','HybridStabilizerSelect',0);

file=fullfile(root,'Hybrid_Stateflow','models','furuta_hybrid_stateflow.slx');
model='furuta_hybrid_stateflow';
load_system(file); cleanup=onCleanup(@() close_system(model,0));

old=[model '/Actuator Interface'];
if getSimulinkBlockHandle(old)>0, delete_block(old); end

fun=[model '/Torque to PWM'];
if getSimulinkBlockHandle(fun)<0
    add_block('simulink/User-Defined Functions/MATLAB Function',fun, ...
        'Position',[-470 100 -315 205]);
    chart=find(sfroot,'-isa','Stateflow.EMChart','Path',fun);
    chart.Script=sprintf([ ...
        'function [pwm,Vcmd,Icmd] = torque_to_pwm(tau,omega,Kt,R)\n' ...
        'Vdc=12; pwmMax=180; Ke=Kt;\n' ...
        'omegaMotor=-omega; %% imported shaft orientation is opposite arm qdot\n' ...
        'Icmd=tau/Kt;\n' ...
        'Vcmd=R*Icmd+Ke*omegaMotor;\n' ...
        'Vlim=Vdc*pwmMax/255;\n' ...
        'Vcmd=max(min(Vcmd,Vlim),-Vlim);\n' ...
        'pwm=255*Vcmd/Vdc;\n' ...
        'end\n']);
    add_block('simulink/Sources/Constant',[model '/Motor K'], ...
        'Value','motor_K','Position',[-555 225 -500 250]);
    add_block('simulink/Sources/Constant',[model '/Motor R'], ...
        'Value','motor_R','Position',[-555 265 -500 290]);
    add_block('simulink/Sources/Constant',[model '/Zero PWM'], ...
        'Value','0','Position',[-270 245 -230 270]);
    add_block('simulink/Signal Routing/Switch',[model '/Emergency PWM Cut'], ...
        'Criteria','u2 >= Threshold','Threshold','0.5', ...
        'Position',[-175 135 -105 215]);
    add_block('simulink/Math Operations/Gain',[model '/PWM to Duty Log'], ...
        'Gain','1/255','Position',[-65 245 25 275]);
    add_line(model,'Hybrid Torque Saturation/1','Torque to PWM/1','autorouting','on');
    add_line(model,'From_Act_Theta0Dot/1','Torque to PWM/2','autorouting','on');
    add_line(model,'Motor K/1','Torque to PWM/3','autorouting','on');
    add_line(model,'Motor R/1','Torque to PWM/4','autorouting','on');
    add_line(model,'Zero PWM/1','Emergency PWM Cut/1','autorouting','on');
    add_line(model,'ESP Emergency Stop Placeholder/1','Emergency PWM Cut/2','autorouting','on');
    add_line(model,'Torque to PWM/1','Emergency PWM Cut/3','autorouting','on');
    disconnectInput([model '/Data Type Conversion'],1);
    disconnectInput([model '/Switch'],2);
    add_line(model,'Emergency PWM Cut/1','Data Type Conversion/1','autorouting','on');
    add_line(model,'Emergency PWM Cut/1','Switch/2','autorouting','on');
    add_line(model,'Emergency PWM Cut/1','PWM to Duty Log/1','autorouting','on');
end

chart=find(sfroot,'-isa','Stateflow.EMChart','Path',fun);
chart.Script=sprintf([ ...
    'function [pwm,Vcmd,Icmd] = torque_to_pwm(tau,omega,Kt,R)\n' ...
    'Vdc=12; pwmMax=180; Ke=Kt;\n' ...
    'omegaMotor=-omega; %% imported shaft orientation is opposite arm qdot\n' ...
    'Icmd=tau/Kt;\n' ...
    'Vcmd=R*Icmd+Ke*omegaMotor;\n' ...
    'Vlim=Vdc*pwmMax/255;\n' ...
    'Vcmd=max(min(Vcmd,Vlim),-Vlim);\n' ...
    'pwm=255*Vcmd/Vdc;\n' ...
    'end\n']);

reconnectLog(model,'Log_ControllerVoltage','Torque to PWM/2');
reconnectLog(model,'Log_ControllerDuty','PWM to Duty Log/1');
set_param([model '/Log_ControllerDuty'],'VariableName','ControllerDuty');
enforceReferenceEnergyDirection(model);

set_param([model '/LQR Upright Stabilizer/LQR Gain'],'Gain','-K_CleanLQR');
pp=[model '/Pole Placement Stabilizer'];
if getSimulinkBlockHandle(pp)<0
    add_block([model '/LQR Upright Stabilizer'],pp, ...
        'Position',[-1050 250 -850 390]);
    set_param([pp '/LQR Gain'],'Gain','-K_CleanPP');
    add_block('simulink/Sources/Constant',[model '/Stabilizer Select'], ...
        'Value','HybridStabilizerSelect','Position',[-815 360 -745 390]);
    add_block('simulink/Signal Routing/Switch',[model '/Stabilizer Selector'], ...
        'Criteria','u2 >= Threshold','Threshold','0.5', ...
        'Position',[-705 250 -625 335]);
    tags={'Theta0','Theta0Dot','Alpha','AlphaDot'};
    for k=1:4
        add_block('simulink/Signal Routing/From', ...
            [model '/From_PP_' tags{k}],'GotoTag',tags{k}, ...
            'Position',[-1190 250+35*(k-1) -1110 275+35*(k-1)]);
        add_line(model,['From_PP_' tags{k} '/1'], ...
            ['Pole Placement Stabilizer/' num2str(k)],'autorouting','on');
    end
    supervisor=get_param([model '/Hybrid Supervisor'],'PortHandles');
    line=get_param(supervisor.Inport(4),'Line'); if line>0, delete_line(line); end
    add_line(model,'Pole Placement Stabilizer/1','Stabilizer Selector/1','autorouting','on');
    add_line(model,'Stabilizer Select/1','Stabilizer Selector/2','autorouting','on');
    add_line(model,'LQR Upright Stabilizer/1','Stabilizer Selector/3','autorouting','on');
    add_line(model,'Stabilizer Selector/1','Hybrid Supervisor/4','autorouting','on');
end

addActualTorqueLog(model);
cad = '';   % file names only: Arm, Base and Pendulum.STEP are in Simple_Simulation (on the path after setup_project)
set_param([model '/arm_link/Visual'],'ExtGeomFileName',fullfile(cad,'Arm.STEP'));
set_param([model '/base_link/Visual'],'ExtGeomFileName',fullfile(cad,'Base.STEP'));
set_param([model '/pendulum_link/Visual'],'ExtGeomFileName',fullfile(cad,'Pendulum.STEP'));
set_param(model,'Solver',P.simulation.solver,'MaxStep',num2str(P.simulation.maxStep));
set_param(model,'SimMechanicsOpenEditorOnUpdate','on');
install_model_autosetup(model);
set_param(model,'SimulationCommand','update');
save_system(model,file);
fprintf('HYBRID_ELECTROMECHANICAL_MODEL_BUILD_PASS\n');
clear cleanup
end

function disconnectInput(block,index)
ph=get_param(block,'PortHandles'); line=get_param(ph.Inport(index),'Line');
if line>0, delete_line(line); end
end

function enforceReferenceEnergyDirection(model)
sub=[model '/Energy Swing-Up Controller'];
signBlock=[sub '/Direction Sign'];
if getSimulinkBlockHandle(signBlock)>0
    delete_block(signBlock);
end
pump=[sub '/Energy Pump']; ph=get_param(pump,'PortHandles');
line=get_param(ph.Inport(2),'Line'); if line>0, delete_line(line); end
add_line(sub,'Velocity Direction/1','Energy Pump/2','autorouting','on');
end

function reconnectLog(model,name,src)
p=[model '/' name];
if getSimulinkBlockHandle(p)<0, return; end
ph=get_param(p,'PortHandles'); line=get_param(ph.Inport(1),'Line');
if line>0, delete_line(line); end
add_line(model,src,[name '/1'],'autorouting','on');
end

function addActualTorqueLog(model)
conv=[model '/Actual Torque PS'];
if getSimulinkBlockHandle(conv)<0
    add_block(sprintf('nesl_utility/PS-Simulink\nConverter'),conv, ...
        'Position',[640 450 715 500]);
    add_block('simulink/Sinks/To Workspace',[model '/Log Actual Motor Torque'], ...
        'VariableName','ActualMotorTorque','SaveFormat','Timeseries', ...
        'Position',[765 460 915 485]);
    sensor=get_param([model '/Ideal Torque Sensor'],'PortHandles');
    target=get_param(conv,'PortHandles');
    add_line(model,sensor.RConn(2),target.LConn(1),'autorouting','on');
    add_line(model,'Actual Torque PS/1','Log Actual Motor Torque/1');
end
end
