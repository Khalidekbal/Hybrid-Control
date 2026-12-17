function build_rig_sim
%BUILD_RIG_SIM  Build Rig/sim/furuta_rig_sim.slx: closed loop SIMULATION of the rig.
%   Rig Plant (Simscape, furuta_rig_plant_lib) -> encoder model (counts, 5 ms) ->
%   Furuta Controller (furuta_ctrl_lib, the same block as on the ESP32) -> u -> Rig Plant.
% Workspace (furuta_sim_defaults fills what is missing):
%   RigP, RigIC      plant parameters / initial state (rig_plant_setup)
%   stabMode         1 LQR, 2 PP, 3 PID
%   simTGo           time of key 'g' (runCmd 0 -> 1), s
%   simEstopT        time the E-stop pin goes HIGH (inf = never), s
%   pushTS           timeseries of pendulum pushes, rad/s^2 on th1
% Logs (5 ms): ctrlLog = controller log vector (11 columns, see build_ctrl_lib), plantX = true
%   [th0 dth0 th1 dth1], uLog.
here = fileparts(mfilename('fullpath'));
m = 'furuta_rig_sim'; file = fullfile(here,[m '.slx']);
if bdIsLoaded(m), close_system(m,0); end
if isfile(file), delete(file); end
new_system(m); load_system('furuta_rig_plant_lib'); load_system('furuta_ctrl_lib');

add_block('furuta_rig_plant_lib/Rig Plant',[m '/Rig Plant'],'Position',[620 120 780 300]);
add_block('furuta_ctrl_lib/Furuta Controller',[m '/Furuta Controller'],'Position',[300 100 460 320]);

% encoder model: whole counts at the 5 ms ticks (sim_rig.c: floor(x + 0.5)), raw ESP-IDF direction
add_block('simulink/Discrete/Zero-Order Hold',[m '/ZOH th0'],'SampleTime','0.005','Position',[860 130 890 160]);
add_block('simulink/Discrete/Zero-Order Hold',[m '/ZOH th1'],'SampleTime','0.005','Position',[860 200 890 230]);
add_line(m,'Rig Plant/1','ZOH th0/1'); add_line(m,'Rig Plant/3','ZOH th1/1');
add_block('simulink/User-Defined Functions/MATLAB Function',[m '/Encoders'],'Position',[930 130 1050 230]);
c = sfroot().find('-isa','Stateflow.EMChart','Path',[m '/Encoders']);
c.Script = sprintf([ ...
 'function [armCnt, penCnt] = Encoders(th0, th1)\n' ...
 '%% quadrature x4 counts in the ESP-IDF decoding direction (before ARM/PEN_ENC_SIGN):\n' ...
 '%% arm 1496 CPR sign +1, pendulum 2400 CPR sign -1, pendulum zeroed hanging (as sim_rig.c)\n' ...
 'armCnt = floor(th0/(2*pi)*1496 + 0.5);\n' ...
 'penCnt = floor(-(th1 - pi)/(2*pi)*2400 + 0.5);\n']);
add_line(m,'ZOH th0/1','Encoders/1'); add_line(m,'ZOH th1/1','Encoders/2');
% feed back to the controller (lines go right -> left)
add_line(m,'Encoders/1','Furuta Controller/1','autorouting','on');
add_line(m,'Encoders/2','Furuta Controller/2','autorouting','on');

add_block('simulink/Sources/Step',[m '/E-stop pin'],'Time','simEstopT','Before','0','After','1', ...
    'SampleTime','0.005','Position',[60 190 100 220]);
add_block('simulink/Sources/Step',[m '/runCmd (g)'],'Time','simTGo','Before','0','After','1', ...
    'SampleTime','0.005','Position',[60 240 100 270]);
add_block('simulink/Sources/Constant',[m '/stabMode'],'Value','stabMode','SampleTime','0.005','Position',[60 290 100 320]);
add_block('simulink/Sources/Constant',[m '/zeroCmd'],'Value','0','SampleTime','0.005','Position',[60 340 100 370]);
add_line(m,'E-stop pin/1','Furuta Controller/3'); add_line(m,'runCmd (g)/1','Furuta Controller/4');
add_line(m,'stabMode/1','Furuta Controller/5'); add_line(m,'zeroCmd/1','Furuta Controller/6');

add_line(m,'Furuta Controller/1','Rig Plant/1');
add_block('simulink/Sources/From Workspace',[m '/push'],'VariableName','pushTS','Interpolate','off', ...
    'OutputAfterFinalValue','Setting to zero','Position',[500 250 570 280]);
add_line(m,'push/1','Rig Plant/2');

add_block('simulink/Sinks/To Workspace',[m '/ctrlLog'],'VariableName','ctrlLog','SaveFormat','Array', ...
    'SampleTime','0.005','Position',[560 360 640 390]);
add_line(m,'Furuta Controller/2','ctrlLog/1');
add_block('simulink/Sinks/To Workspace',[m '/uLog'],'VariableName','uLog','SaveFormat','Array', ...
    'SampleTime','0.005','Position',[560 40 640 70]);
add_line(m,'Furuta Controller/1','uLog/1');
add_block('simulink/Signal Routing/Mux',[m '/mux'],'Inputs','4','Position',[860 300 865 380]);
for k = 1:4, add_line(m,sprintf('Rig Plant/%d',k),sprintf('mux/%d',k)); end
add_block('simulink/Sinks/To Workspace',[m '/plantX'],'VariableName','plantX','SaveFormat','Array', ...
    'SampleTime','0.005','Position',[920 320 1000 350]);
add_line(m,'mux/1','plantX/1');
add_block('simulink/Sinks/Terminator',[m '/t5'],'Position',[860 420 880 440]);
add_line(m,'Rig Plant/5','t5/1');

set_param(m,'Solver','daessc','MaxStep','1e-3','RelTol','1e-5','AbsTol','1e-6', ...
    'StopTime','60','ReturnWorkspaceOutputs','on','InitFcn','furuta_sim_defaults(false);');
try, set_param(m,'SimMechanicsOpenEditorOnUpdate','off'); catch, end
save_system(m,file); close_system(m,0);
fprintf('RIG_SIM_BUILD_PASS %s\n',file);
end
