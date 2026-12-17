function build_ctrl_lib
%BUILD_CTRL_LIB  Build Rig/controller/furuta_ctrl_lib.slx: the ONE controller used by the
% simulation model and the ESP32 model (library links, no copies).
%
% Block "Furuta Controller" (atomic, 5 ms):
%   in : armCnt, penCnt   raw encoder counts (ESP-IDF decoding direction, before ARM/PEN_ENC_SIGN)
%        estopPin         1 = E-stop pin HIGH = stop (debounced 20 ms inside)
%        runCmd           0 -> 1 = key 'g', 1 -> 0 = key 's'   (tunable in Monitor & Tune)
%        stabMode         1 LQR, 2 PP, 3 PID                   (tunable)
%        zeroCmd          any change = key 'z' (zero encoders, -> IDLE)
%   out: u                motor volts (main.c lastCmdVolts)
%        log              [th0deg dth0 th1deg dth1 refdeg u E pumpScale refRawdeg state mode]
%                         (= D-line columns 2-10 of main.c:1051, plus state 0..3 and mode)
% Inside: "Sense" (MATLAB Function: furuta_sense_step + command edges) and "Supervisor"
% (Stateflow: IDLE / SWINGUP / STABILIZE / ESTOP; actions call furuta_swingup_volts,
% furuta_stabilize_volts, furuta_capture_ready). All numbers come from furuta_rig_params.
%
% Block "Motor Map" : u -> PWM duty 0..255, IN1, IN2 (main.c setMotorVolts / setMotorPwm).
here = fileparts(mfilename('fullpath'));
lib = 'furuta_ctrl_lib'; file = fullfile(here,[lib '.slx']);
if bdIsLoaded(lib), close_system(lib,0); end
if isfile(file), delete(file); end
new_system(lib,'Library'); load_system('sflib');
B = [lib '/Furuta Controller'];
add_block('built-in/Subsystem',B,'Position',[100 80 300 280],'TreatAsAtomicUnit','on', ...
    'SystemSampleTime','0.005');
ins = {'armCnt','penCnt','estopPin','runCmd','stabMode','zeroCmd'};
for k = 1:numel(ins)
    add_block('simulink/Sources/In1',[B '/' ins{k}],'Position',[20 40+50*k 50 54+50*k]);
end

% ---------------- Sense ----------------
add_block('simulink/User-Defined Functions/MATLAB Function',[B '/Sense'],'Position',[120 60 260 360]);
setMF([B '/Sense'], [ ...
'function [x, hist, estop, E, go, stop, zero, mchg] = Sense(armCnt, penCnt, estopPin, runCmd, stabMode, zeroCmd)\n' ...
'%% main.c:744-775 + keys g/s/z/1/2/3 as edges of tunable inputs. Shared by simulation and ESP32.\n' ...
'persistent Z prevRun prevZero prevMode\n' ...
'if isempty(Z)\n' ...
'    Z = furuta_sense_init; prevRun = 0; prevZero = zeroCmd; prevMode = stabMode;\n' ...
'end\n' ...
'zero = double(zeroCmd ~= prevZero);  prevZero = zeroCmd;\n' ...
'go   = double(runCmd > 0.5 && prevRun <= 0.5);\n' ...
'stop = double(runCmd <= 0.5 && prevRun > 0.5);  prevRun = runCmd;\n' ...
'mchg = double(stabMode ~= prevMode);  prevMode = stabMode;\n' ...
'[y, Z] = furuta_sense_step(double(armCnt), double(penCnt), double(estopPin), zero, Z);\n' ...
'x = y(1:4); hist = y(5:6); estop = y(7); E = y(8);\n']);
for k = 1:numel(ins), add_line(B,[ins{k} '/1'],['Sense/' num2str(k)]); end

% ---------------- Supervisor (Stateflow) ----------------
SV = [B '/Supervisor'];
add_block('sflib/Chart',SV,'Position',[340 60 520 360]);
rt = sfroot; ch = rt.find('-isa','Stateflow.Chart','Path',SV);
ch.ActionLanguage = 'MATLAB';
ch.ChartUpdate = 'DISCRETE'; ch.SampleTime = '0.005';
inD = {'x',4; 'hist',2; 'estop',1; 'go',1; 'stop',1; 'zero',1; 'mchg',1; 'mode',1};
for k = 1:size(inD,1), mkData(ch,inD{k,1},'Input',inD{k,2},''); end
outD = {'u','0'; 'ref','0'; 'refRaw','0'; 'pumpScale','1'; 'st','0'; 'xiOut','0'};
for k = 1:size(outD,1), mkData(ch,outD{k,1},'Output',1,outD{k,2}); end
mkData(ch,'S','Local',8,'[-2 0 pi 1 0 0 0 1]');
mkData(ch,'xi','Local',1,'0');

idle  = mkState(ch,'IDLE',   [40 40 220 90], sprintf('IDLE\nentry: u = 0; st = 0;\nduring: u = 0;'));
act   = mkState(ch,'ACTIVE', [330 20 520 330], sprintf('ACTIVE'));
swing = mkState(act,'SWINGUP',[360 70 460 110], sprintf([ ...
    'SWINGUP\nentry, during:\n st = 1;\n [u, S, ref, refRaw] = furuta_swingup_volts(x, S);\n pumpScale = S(8);']));
stab  = mkState(act,'STABILIZE',[360 220 460 110], sprintf([ ...
    'STABILIZE\nentry:\n st = 2;\n [u, xi] = furuta_stabilize_volts(x, hist, xi, mode);\n xiOut = xi;\n' ...
    'during:\n st = 2;\n if mchg > 0.5\n  xi = 0;\n end\n [u, xi] = furuta_stabilize_volts(x, hist, xi, mode);\n xiOut = xi;']));
est   = mkState(ch,'ESTOP',  [40 260 220 80], sprintf('ESTOP\nentry: u = 0; st = 3;\nduring: u = 0;'));

t = Stateflow.Transition(ch); t.Destination = idle; t.DestinationOClock = 0;
t.SourceEndpoint = t.DestinationEndpoint - [0 30]; t.MidPoint = t.DestinationEndpoint - [0 15];
% IDLE -> ACTIVE (key g): refused when the E-stop is held or |th0| > 70 deg (main.c:805-816)
mkTr(ch, idle, swing, '[go > 0.5 && furuta_go_ok(x, estop) && abs(x(3)) >= furuta_capture_angle()]{S = furuta_swingup_start(S); xi = 0;}', 1);
mkTr(ch, idle, stab,  '[go > 0.5 && furuta_go_ok(x, estop) && abs(x(3)) < furuta_capture_angle()]{S = furuta_swingup_start(S); xi = 0;}', 2);
% ACTIVE outer transitions, checked before the inner ones (main.c: keys, then safety, then state)
mkTr(ch, act, idle, '[stop > 0.5 || zero > 0.5]{u = 0;}', 1);
mkTr(ch, act, est,  '[estop > 0.5]', 2);                        % debounced E-stop pin
mkTr(ch, act, est,  '[abs(x(1)) > furuta_arm_hard_limit()]', 3); % 85 deg cutoff (never loosen)
% capture and fallback (main.c:993-1043)
mkTr(act, swing, stab, '[furuta_capture_ready(x)]{xi = 0;}', 1);
mkTr(act, stab, swing, '[furuta_stab_fallback(x)]', 1);           % |th1| > 35 deg or |th0| > 50 deg
mkTr(ch, est, idle, '[stop > 0.5 || zero > 0.5]', 1);

% Sense outputs: 1 x, 2 hist, 3 estop, 4 E, 5 go, 6 stop, 7 zero, 8 mchg
% chart inputs : 1 x, 2 hist, 3 estop, 4 go, 5 stop, 6 zero, 7 mchg, 8 mode
w = [1 1; 2 2; 3 3; 5 4; 6 5; 7 6; 8 7];
for k = 1:size(w,1), add_line(B,sprintf('Sense/%d',w(k,1)),sprintf('Supervisor/%d',w(k,2))); end
add_line(B,'stabMode/1','Supervisor/8');

% ---------------- outputs: u and the 100 Hz log vector ----------------
add_block('simulink/Sinks/Out1',[B '/u'],'Position',[900 70 930 84]);
add_line(B,'Supervisor/1','u/1');
add_block('simulink/User-Defined Functions/MATLAB Function',[B '/Log'],'Position',[640 160 760 330]);
setMF([B '/Log'], [ ...
'function log = Log(x, E, ref, u, pumpScale, refRaw, st, mode)\n' ...
'%% D-line content (main.c:1051): th0 deg, dth0, th1 deg, dth1, ref deg, u, E, pumpScale, refRaw deg\n' ...
'r2d = 180/pi;\n' ...
'log = [x(1)*r2d, x(2), x(3)*r2d, x(4), ref*r2d, u, E, pumpScale, refRaw*r2d, st, mode];\n']);
add_line(B,'Sense/1','Log/1'); add_line(B,'Sense/4','Log/2');
add_line(B,'Supervisor/2','Log/3'); add_line(B,'Supervisor/1','Log/4');
add_line(B,'Supervisor/4','Log/5'); add_line(B,'Supervisor/3','Log/6');
add_line(B,'Supervisor/5','Log/7'); add_line(B,'stabMode/1','Log/8');
add_block('simulink/Sinks/Out1',[B '/log'],'Position',[900 230 930 244]);
add_line(B,'Log/1','log/1');
add_block('simulink/Sinks/Terminator',[B '/t6'],'Position',[640 360 660 380]);
add_line(B,'Supervisor/6','t6/1');
set_param(B,'Description', ['Furuta hybrid controller = main.c (change 32). Inputs: armCnt, penCnt (raw), estopPin, ' ...
    'runCmd (0->1 g, 1->0 s), stabMode (1 LQR 2 PP 3 PID), zeroCmd (change = z). Outputs: u [V], log.']);

% ---------------- Motor Map ----------------
M = [lib '/Motor Map'];
add_block('built-in/Subsystem',M,'Position',[100 360 300 460]);
add_block('simulink/Sources/In1',[M '/u'],'Position',[20 50 50 64]);
add_block('simulink/User-Defined Functions/MATLAB Function',[M '/map'],'Position',[100 30 240 120]);
setMF([M '/map'], [ ...
'function [duty, in1, in2] = map(u)\n' ...
'%% main.c setMotorVolts + setMotorPwm: clamp 12 V, |u| < 0.25 V -> 0, PWM = round(255*u/12),\n' ...
'%% +volts: IN1 (GPIO19) high, IN2 (GPIO21) low; ENA duty = |PWM| (8 bit)\n' ...
'C = furuta_ctrl_const;\n' ...
'u = min(max(u, -C.supplyV), C.supplyV);\n' ...
'if abs(u) < C.minV\n    d = 0;\nelse\n    d = round(u/C.supplyV*255);\nend\n' ...
'd = min(max(d, -255), 255);\n' ...
'duty = uint8(abs(d));\nin1 = boolean(d > 0);\nin2 = boolean(d < 0);\n']);
add_line(M,'u/1','map/1');
on = {'duty','in1','in2'};
for k = 1:3
    add_block('simulink/Sinks/Out1',[M '/' on{k}],'Position',[300 20+40*k 330 34+40*k]);
    add_line(M,['map/' num2str(k)],[on{k} '/1']);
end
save_system(lib,file); close_system(lib,0);
fprintf('CTRL_LIB_BUILD_PASS %s\n',file);
end

% ------------------------------------------------------------------------
function setMF(blk,code)
rt = sfroot; c = rt.find('-isa','Stateflow.EMChart','Path',blk);
c.Script = sprintf(code);
end
function d = mkData(ch,name,scope,n,init)
d = Stateflow.Data(ch); d.Name = name; d.Scope = scope;
d.DataType = 'double';
if n > 1, d.Props.Array.Size = sprintf('[1 %d]', n); end
if ~isempty(init), d.Props.InitialValue = init; end
end
function s = mkState(parent,name,pos,label)
s = Stateflow.State(parent); s.Name = name; s.Position = pos; s.LabelString = label;
end
function t = mkTr(ch,src,dst,label,order)
t = Stateflow.Transition(ch); t.Source = src; t.Destination = dst; t.LabelString = label;
t.ExecutionOrder = order;
if ~isa(ch,'Stateflow.Chart')   % inner transition: keep the drawing inside the parent state
    a = src.Position; b = dst.Position;
    t.MidPoint = [a(1) + a(3)*0.75, (a(2) + a(4) + b(2))/2];
end
end
