function files = build_torque_controller_models
%BUILD_TORQUE_CONTROLLER_MODELS Build PP/LQR with the shared series motor path.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
configure_base_model;
design=design_torque_controllers;
assignin('base','K_CleanPP',design.polePlacement.K);
assignin('base','K_CleanLQR',design.lqr.K);
source=fullfile(root,'Base_Model','models','furuta_electromechanical_base.slx');
spec={ ...
    'torque_pole_placement_electromechanical','K_CleanPP','Pole Placement'; ...
    'torque_lqr_electromechanical','K_CleanLQR','LQR'};
files=cell(2,1);
for k=1:2
    folder=fullfile(root,'Torque_Input_Controllers',strrep(spec{k,3},' ',''),'models');
    if k==1, folder=fullfile(root,'Torque_Input_Controllers','Pole_Placement','models'); end
    file=fullfile(folder,[spec{k,1} '.slx']);
    copyfile(source,file,'f');
    configureOne(file,spec{k,1},spec{k,2},spec{k,3});
    files{k}=file;
end
fprintf('TORQUE_CONTROLLER_MODELS_BUILD_PASS\n');
end

function configureOne(file,model,gainName,label)
load_system(file); cleanup=onCleanup(@() close_system(model,0));
cmd=[model '/TauCmd Test'];
if getSimulinkBlockHandle(cmd)>0
    ph=get_param(cmd,'PortHandles'); lh=get_param(ph.Outport(1),'Line');
    if lh>0, delete_line(lh); end
    delete_block(cmd);
end

add_block('simulink/Math Operations/Bias',[model '/Upright Error'], ...
    'Bias','-pi','Position',[-1030 370 -945 410]);
add_block('simulink/Signal Routing/Mux',[model '/State Vector'], ...
    'Inputs','4','Position',[-820 205 -790 365]);
add_block('simulink/Math Operations/Gain',[model '/State Feedback'], ...
    'Gain',['-' gainName],'Multiplication','Matrix(K*u)', ...
    'Position',[-710 240 -560 330]);
add_block('simulink/Discontinuities/Saturation',[model '/Torque Saturation'], ...
    'UpperLimit','Actuator.torqueLimit','LowerLimit','-Actuator.torqueLimit', ...
    'Position',[-485 250 -380 320]);

add_line(model,['PS-Simulink' newline 'Converter3/1'],'State Vector/1','autorouting','on');
add_line(model,['PS-Simulink' newline 'Converter/1'],'State Vector/2','autorouting','on');
add_line(model,['PS-Simulink' newline 'Converter2/1'],'Upright Error/1','autorouting','on');
add_line(model,'Upright Error/1','State Vector/3','autorouting','on');
add_line(model,['PS-Simulink' newline 'Converter1/1'],'State Vector/4','autorouting','on');
add_line(model,'State Vector/1','State Feedback/1');
add_line(model,'State Feedback/1','Torque Saturation/1');
add_line(model,'Torque Saturation/1','Torque to PWM/1','autorouting','on');
add_line(model,'Torque Saturation/1','Log TauCmd/1','autorouting','on');
set_param(model,'Description',[label ' controller: tau_cmd passes through ' ...
    'the shared torque-to-PWM function, H-bridge, DC motor and torque sensor.']);
install_model_autosetup(model);
set_param(model,'SimulationCommand','update');
save_system(model,file);
clear cleanup
end
