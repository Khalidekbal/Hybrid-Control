function build_hw_model(buildOnly)
%BUILD_HW_MODEL  Build Rig/hardware/furuta_esp32.slx: the rig controller on the ESP32 (Simulink
% Support Package for Arduino Hardware, external mode / Monitor & Tune, COM5).
%   build_hw_model        creates the model
%   build_hw_model(true)  also generates and compiles it WITHOUT loading it on the board (check)
%
% Same controller block as the simulation (furuta_ctrl_lib/Furuta Controller, library link).
% I/O exactly as main.c:
%   PWM ENA GPIO5 (5 kHz, 8 bit), IN1 GPIO19 (high for +volts), IN2 GPIO21
%   arm encoder A25/B26 (1496 CPR), pendulum encoder A32/B33 (2400 CPR, PEN_ENC_SIGN -1 inside
%   the controller), E-stop GPIO23 input with pull-up, HIGH = stop, debounced 20 ms inside.
% Encoders: src/furuta_enc.cpp, main.c's decoder (pull-ups + QTAB); hwArmCal / hwPenCal stay +1 (same table).
%   hwArmCal / hwPenCal (+1/-1) make the block counts equal to main.c's raw counts. They are set
%   by the motor-OFF check (hw_sign_check.m) before any closed loop.
% Tunable in Monitor & Tune (workspace, hw_params.m):
%   hwRun   0 -> 1 = 'g', 1 -> 0 = 's'      hwMode 1 LQR / 2 PP / 3 PID      hwZero change = 'z'
% Logs (100 Hz via Rate Transitions, single; also streamed to the SDI as hwLogSig/hwRawSig): hwLog = [th0deg dth0 th1deg dth1 refdeg u E pump refRawdeg state mode]
%                        hwRaw = [armCnt penCnt estopPin duty in1 in2]
if nargin < 1, buildOnly = false; end
here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(here));
m = 'furuta_esp32'; file = fullfile(here,[m '.slx']);
if bdIsLoaded(m), close_system(m,0); end
if isfile(file), delete(file); end
hw_params;
new_system(m);
load_system('furuta_ctrl_lib'); load_system('arduinolib'); load_system('arduinosensorlib');

% ---- configuration: start from the ESP32 config set of the old Hardware.slx (board, COM5, XCP)
old = fullfile(root,'Parameter-Estimation','Model','Hardware.slx');
load_system(old); [~,om] = fileparts(old);
ctdOld = get_param(om,'CoderTargetData');   % om stays loaded: its I/O blocks are copied below
set_param(m,'HardwareBoard','ESP32-WROOM (Arduino Compatible)');
ctd = get_param(m,'CoderTargetData');
ctd.ESP32 = ctdOld.ESP32; ctd.ExtMode = ctdOld.ExtMode;
ctd.HostBoardConnection = ctdOld.HostBoardConnection;
set_param(m,'CoderTargetData',ctd);
fprintf('board: %s (%s)\n', get_param(m,'HardwareBoard'), ctd.ESP32.ESP32_board);
set_param(m,'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','0.005', ...
    'StopTime','inf');
ctd = get_param(m,'CoderTargetData');
ctd.Runtime.BuildAction = 'Build, load and run';
ctd.HostBoardConnection.AppDownload_COMPort_select = 'COM5';
ctd.HostBoardConnection.ExternalMode_COMPort_select = 'COM5';
ctd.DetectTaskOverruns = 0;   % 1 needs the OverRunDetection pin option (link error)
ctd.ExtMode.COMPortBaud = '460800';                     % 115200 is too slow for the 100 Hz logs
ctd.HostBoardConnection.ExternalMode_baud = '460800';
set_param(m,'CoderTargetData',ctd);

% ---- inputs
% Encoders: main.c's own decoder (src/furuta_enc.cpp: internal pull-ups, any-edge interrupts, QTAB table).
% The Arduino Encoder block was used first (17:47 build): no pull-ups and no invalid-transition check; the
% open-collector pendulum encoder floated (phantom counts, then frozen) -> replaced, main.c wins.
srcDir = strrep(fullfile(here,'src'),'\','/');
add_block('simulink/User-Defined Functions/MATLAB Function',[m '/Encoders (main.c QTAB)'],'Position',[40 60 140 190]);
rt = sfroot; ch = rt.find('-isa','Stateflow.EMChart','Path',[m '/Encoders (main.c QTAB)']);
ch.Script = sprintf(['function [armCnt, penCnt] = encoders()\n' ...
    '%% raw quadrature counts as main.c (pins 25/26 arm, 32/33 pendulum), 0 in simulation\n' ...
    'persistent inited\n' ...
    'if isempty(inited), inited = false; end\n' ...
    'armCnt = int32(0); penCnt = int32(0);\n' ...
    'if coder.target(''Rtw'')\n' ...
    '    coder.cinclude(''furuta_enc.h'');\n' ...
    '    coder.updateBuildInfo(''addIncludePaths'',''%s'');\n' ...
    '    coder.updateBuildInfo(''addSourceFiles'',''furuta_enc.cpp'',''%s'');\n' ...
    '    if ~inited\n' ...
    '        coder.ceval(''furuta_enc_init''); inited = true;\n' ...
    '    end\n' ...
    '    coder.ceval(''furuta_enc_read'', coder.wref(armCnt), coder.wref(penCnt));\n' ...
    'end\n'], srcDir, srcDir);
ch.SampleTime = '0.005';
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/arm dbl'],'OutDataTypeStr','double','Position',[150 70 170 100]);
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/pen dbl'],'OutDataTypeStr','double','Position',[150 150 170 180]);
add_line(m,'Encoders (main.c QTAB)/1','arm dbl/1'); add_line(m,'Encoders (main.c QTAB)/2','pen dbl/1');
add_block('simulink/Math Operations/Gain',[m '/arm cal'],'Gain','hwArmCal', ...
    'OutDataTypeStr','double','Position',[180 70 220 100]);
add_block('simulink/Math Operations/Gain',[m '/pen cal'],'Gain','hwPenCal', ...
    'OutDataTypeStr','double','Position',[180 150 220 180]);
add_line(m,'arm dbl/1','arm cal/1'); add_line(m,'pen dbl/1','pen cal/1');
add_block('arduinolib/Digital Input',[m '/E-stop pin 23'],'pinNumber','23','mode','Input Pullup', ...
    'SampleTime','0.005','Position',[40 220 140 260]);
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/estop dbl'],'OutDataTypeStr','double', ...
    'Position',[180 225 220 255]);
add_line(m,'E-stop pin 23/1','estop dbl/1');
cst = {'runCmd (hwRun)','hwRun',300; 'stabMode (hwMode)','hwMode',350; 'zeroCmd (hwZero)','hwZero',400};
for k = 1:3
    add_block('simulink/Sources/Constant',[m '/' cst{k,1}],'Value',cst{k,2},'SampleTime','0.005', ...
        'Position',[40 cst{k,3} 120 cst{k,3}+30]);
end

% ---- the shared controller
add_block('furuta_ctrl_lib/Furuta Controller',[m '/Furuta Controller'],'Position',[300 60 460 420]);
add_line(m,'arm cal/1','Furuta Controller/1'); add_line(m,'pen cal/1','Furuta Controller/2');
add_line(m,'estop dbl/1','Furuta Controller/3');
for k = 1:3, add_line(m,[cst{k,1} '/1'],sprintf('Furuta Controller/%d',k+3)); end

% ---- outputs to the L298N
add_block('furuta_ctrl_lib/Motor Map',[m '/Motor Map'],'Position',[540 60 640 160]);
add_line(m,'Furuta Controller/1','Motor Map/1');
add_block([om '/PWM'],[m '/ENA PWM 5'],'Position',[720 50 800 80]);
set_param([m '/ENA PWM 5'],'frequencyType','Specify','desiredFrequency','5000');
add_block([om '/Digital Output'],[m '/IN1 19'],'Position',[720 100 800 130]);
add_block([om '/Digital Output1'],[m '/IN2 21'],'Position',[720 150 800 180]);
assert(strcmp(get_param([m '/ENA PWM 5'],'pinNumber'),'5') && strcmp(get_param([m '/IN1 19'],'pinNumber'),'19') ...
    && strcmp(get_param([m '/IN2 21'],'pinNumber'),'21'));
close_system(om,0);
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/in1 u8'],'OutDataTypeStr','uint8','Position',[670 100 700 130]);
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/in2 u8'],'OutDataTypeStr','uint8','Position',[670 150 700 180]);
add_line(m,'Motor Map/1','ENA PWM 5/1');
add_line(m,'Motor Map/2','in1 u8/1'); add_line(m,'in1 u8/1','IN1 19/1');
add_line(m,'Motor Map/3','in2 u8/1'); add_line(m,'in2 u8/1','IN2 21/1');

% ---- logging at 100 Hz (single precision keeps the serial link light)
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/log single'],'OutDataTypeStr','single','Position',[540 300 580 330]);
add_line(m,'Furuta Controller/2','log single/1');
add_block('simulink/Signal Attributes/Rate Transition',[m '/log 100Hz'],'OutPortSampleTime','0.01', ...
    'Position',[595 300 625 330]);
add_line(m,'log single/1','log 100Hz/1');
add_block('simulink/Sinks/To Workspace',[m '/hwLog'],'VariableName','hwLog','SaveFormat','Array', ...
    'Decimation','1','MaxDataPoints','inf','SampleTime','0.01','Position',[640 300 720 330]);
add_line(m,'log 100Hz/1','hwLog/1');
ph = get_param([m '/log 100Hz'],'PortHandles'); set_param(ph.Outport(1),'DataLogging','on','Name','hwLogSig');
add_block('simulink/Signal Routing/Mux',[m '/raw mux'],'Inputs','6','Position',[540 380 545 470]);
add_line(m,'arm cal/1','raw mux/1'); add_line(m,'pen cal/1','raw mux/2'); add_line(m,'estop dbl/1','raw mux/3');
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/duty dbl'],'OutDataTypeStr','double','Position',[480 470 510 490]);
add_line(m,'Motor Map/1','duty dbl/1'); add_line(m,'duty dbl/1','raw mux/4');
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/in1 dbl'],'OutDataTypeStr','double','Position',[480 500 510 520]);
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/in2 dbl'],'OutDataTypeStr','double','Position',[480 530 510 550]);
add_line(m,'Motor Map/2','in1 dbl/1'); add_line(m,'in1 dbl/1','raw mux/5');
add_line(m,'Motor Map/3','in2 dbl/1'); add_line(m,'in2 dbl/1','raw mux/6');
add_block('simulink/Signal Attributes/Data Type Conversion',[m '/raw single'],'OutDataTypeStr','single','Position',[580 410 620 440]);
add_line(m,'raw mux/1','raw single/1');
add_block('simulink/Signal Attributes/Rate Transition',[m '/raw 100Hz'],'OutPortSampleTime','0.01', ...
    'Position',[595 410 625 440]);
add_line(m,'raw single/1','raw 100Hz/1');
add_block('simulink/Sinks/To Workspace',[m '/hwRaw'],'VariableName','hwRaw','SaveFormat','Array', ...
    'Decimation','1','MaxDataPoints','inf','SampleTime','0.01','Position',[640 410 720 440]);
add_line(m,'raw 100Hz/1','hwRaw/1');
ph = get_param([m '/raw 100Hz'],'PortHandles'); set_param(ph.Outport(1),'DataLogging','on','Name','hwRawSig');

set_param(m,'InitFcn','hw_params;');
set_param(m,'Description',['Furuta rig controller on the ESP32 (Arduino support package). Same controller block as ' ...
    'furuta_rig_sim. Before a closed loop: hw_sign_check (motor OFF). Restore ESP-IDF firmware: see MATLAB_LOG.md.']);
save_system(m,file);
fprintf('HW_MODEL_BUILD_PASS %s\n',file);
if buildOnly
    ctd = get_param(m,'CoderTargetData'); ctd.Runtime.BuildAction = 'Build'; set_param(m,'CoderTargetData',ctd);
    slbuild(m);
    ctd.Runtime.BuildAction = 'Build, load and run'; set_param(m,'CoderTargetData',ctd);
    save_system(m,file);
    fprintf('HW_MODEL_COMPILE_PASS (not loaded on the board)\n');
end
close_system(m,0);
end
