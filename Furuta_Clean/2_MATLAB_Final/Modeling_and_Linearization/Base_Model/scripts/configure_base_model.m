function file = configure_base_model
%CONFIGURE_BASE_MODEL Install the shared torque-to-PWM MATLAB Function path.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
file = fullfile(root,'Base_Model','models','furuta_electromechanical_base.slx');
model = 'furuta_electromechanical_base';
load_system(file);
cleanup = onCleanup(@() close_system(model,0));

old = [model '/MATLAB Function2'];
fun = [model '/Torque to PWM'];
if getSimulinkBlockHandle(old) > 0
    set_param(old,'Name','Torque to PWM');
end
assert(getSimulinkBlockHandle(fun)>0,'Torque-to-PWM block is missing.');
chart = find(sfroot,'-isa','Stateflow.EMChart','Path',fun);
chart.Script = sprintf([ ...
    'function [pwm,Vcmd,Icmd] = torque_to_pwm(tau,omega,Kt,R)\n' ...
    '%% Desired torque to protected signed 8-bit PWM.\n' ...
    'Vdc = 12; pwmMax = 180; Ke = Kt;\n' ...
    'omegaMotor = -omega; %% imported shaft orientation is opposite arm qdot\n' ...
    'Icmd = tau/Kt;\n' ...
    'Vcmd = R*Icmd + Ke*omegaMotor;\n' ...
    'Vlim = Vdc*pwmMax/255;\n' ...
    'Vcmd = max(min(Vcmd,Vlim),-Vlim);\n' ...
    'pwm = 255*Vcmd/Vdc;\n' ...
    'end\n']);

cmd = [model '/Torque Command'];
if getSimulinkBlockHandle(cmd)>0
    set_param(cmd,'Name','TauCmd Test','Value','0');
end

if getSimulinkBlockHandle([model '/Emergency PWM Cut']) < 0
    ph = get_param(fun,'PortHandles');
    line = get_param(ph.Outport(1),'Line');
    if line > 0, delete_line(line); end
    add_block('simulink/Sources/Constant',[model '/EStop Test'], ...
        'Value','0','Position',[-45 295 5 325]);
    add_block('simulink/Sources/Constant',[model '/Zero PWM'], ...
        'Value','0','Position',[115 250 155 280]);
    add_block('simulink/Signal Routing/Switch',[model '/Emergency PWM Cut'], ...
        'Criteria','u2 >= Threshold','Threshold','0.5', ...
        'Position',[205 190 270 265]);
    add_line(model,'Zero PWM/1','Emergency PWM Cut/1','autorouting','on');
    add_line(model,'EStop Test/1','Emergency PWM Cut/2','autorouting','on');
    add_line(model,'Torque to PWM/1','Emergency PWM Cut/3','autorouting','on');
    add_line(model,'Emergency PWM Cut/1','Data Type Conversion/1','autorouting','on');
    add_line(model,'Emergency PWM Cut/1','Switch/2','autorouting','on');
end

addLogIfMissing(model,'Log TauCmd','TauCmdCommand',[-100 355 15 380]);
addLogIfMissing(model,'Log PWM','PWMCommand',[315 240 425 265]);
addLogIfMissing(model,'Log Voltage Command','VoltageCommand',[315 285 455 310]);
addLogIfMissing(model,'Log Current Command','CurrentCommand',[315 330 455 355]);
connectIfFree(model,'TauCmd Test/1','Log TauCmd/1');
connectIfFree(model,'Emergency PWM Cut/1','Log PWM/1');
connectIfFree(model,'Torque to PWM/2','Log Voltage Command/1');
connectIfFree(model,'Torque to PWM/3','Log Current Command/1');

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
fprintf('BASE_ELECTROMECHANICAL_MODEL_PASS\n');
clear cleanup
end

function addLogIfMissing(model,name,var,pos)
if getSimulinkBlockHandle([model '/' name]) < 0
    add_block('simulink/Sinks/To Workspace',[model '/' name], ...
        'VariableName',var,'SaveFormat','Timeseries','Position',pos);
end
end

function connectIfFree(model,src,dst)
ph = get_param([model '/' extractBefore(dst,'/')],'PortHandles');
if get_param(ph.Inport(str2double(extractAfter(dst,'/'))),'Line') < 0
    add_line(model,src,dst,'autorouting','on');
end
end

function addActualTorqueLog(model)
conv = [model '/Actual Torque PS'];
if getSimulinkBlockHandle(conv) < 0
    add_block(sprintf('nesl_utility/PS-Simulink\nConverter'),conv, ...
        'Position',[720 460 790 510]);
    add_block('simulink/Sinks/To Workspace',[model '/Log Actual Motor Torque'], ...
        'VariableName','ActualMotorTorque','SaveFormat','Timeseries', ...
        'Position',[840 470 985 495]);
    sensor = get_param([model '/Ideal Torque Sensor'],'PortHandles');
    target = get_param(conv,'PortHandles');
    add_line(model,sensor.RConn(2),target.LConn(1),'autorouting','on');
    add_line(model,'Actual Torque PS/1','Log Actual Motor Torque/1');
end
end
