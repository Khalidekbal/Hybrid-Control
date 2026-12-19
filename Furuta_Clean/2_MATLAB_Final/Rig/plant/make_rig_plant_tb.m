function m = make_rig_plant_tb
%MAKE_RIG_PLANT_TB  Open-loop test bench for "Rig Plant": u from the workspace (timeseries uTS,
% held for each 5 ms tick), plant outputs sampled at the 5 ms ticks.
m = 'rig_plant_tb';
here = fileparts(mfilename('fullpath'));
file = fullfile(here,[m '.slx']);
if bdIsLoaded(m), close_system(m,0); end
if isfile(file), load_system(file); return; end
new_system(m); load_system('furuta_rig_plant_lib');
add_block('simulink/Sources/From Workspace',[m '/u'],'VariableName','uTS', ...
    'Interpolate','off','OutputAfterFinalValue','Holding final value','SampleTime','0.005', ...
    'Position',[20 100 90 130]);
add_block('furuta_rig_plant_lib/Rig Plant',[m '/Rig Plant'],'Position',[150 60 290 200]);
add_line(m,'u/1','Rig Plant/1');
add_block('simulink/Sources/Constant',[m '/no push'],'Value','0','Position',[20 160 60 180]);
add_line(m,'no push/1','Rig Plant/2');
n = {'th0','dth0','th1','dth1','i_mot'};
for k = 1:5
    add_block('simulink/Sinks/To Workspace',[m '/' n{k}],'VariableName',n{k}, ...
        'SaveFormat','Array','SampleTime','0.005','Position',[360 40+40*k 420 60+40*k]);
    add_line(m,['Rig Plant/' num2str(k)],[n{k} '/1']);
end
set_param(m,'Solver','daessc','MaxStep','1e-3','RelTol','1e-6','AbsTol','1e-7', ...
    'ReturnWorkspaceOutputs','on','StopTime','1');
try, set_param(m,'SimMechanicsOpenEditorOnUpdate','off'); catch, end
save_system(m,file);
end
