function build_rig_plant
%BUILD_RIG_PLANT  Build Rig/plant/furuta_rig_plant_lib.slx, block "Rig Plant".
%
% Input  u   : motor command in volts (what main.c's setMotorVolts receives)
%        push: external push on the pendulum, rad/s^2 on th1 (rig sign); 0 for none
% Outputs th0, dth0 : motor-shaft arm angle/velocity (what the arm encoder sees), rad, rad/s
%         th1, dth1 : pendulum angle (0 = upright, rig sign), continuous (not wrapped), rad, rad/s
%         i_mot     : motor current, A
%
% Structure (fixes HANDOFF_SESSION7 review items A1-A4):
%  Drive : PWM quantisation round(255*|u|/12), |u| < 0.25 V -> 0 (main.c:440-453),
%          then the fitted drive dead band Vd (5.7 V) -> Controlled Voltage Source.
%  Motor : Simscape Electrical DC Motor, parameters reflected to the gearbox output so that
%          ddth0 = Bu*dz(u) - a*dth0 (Bu 78.3, a 19.9). The rotor really moves: inertia,
%          friction and back-EMF act (no locked rotor, no Ideal Torque Sensor to ground).
%  Backlash: the Multibody arm joint follows the motor shaft 20 ms late (angle, velocity and
%          acceleration through Transport Delays) -> the pendulum feels the arm 20 ms late.
%  Multibody: CAD bodies from the base model (STEP visuals). Pendulum mass/COM/inertia are set
%          so that w0sq = 107.6 and coupling = 0.70 (see furuta_rig_params). Pendulum viscous +
%          dry friction as a joint torque.
% The arm does not feel the pendulum reaction (34:1 gearbox; the rig fit found Kc ~ 0).
%
% Workspace variables used by the block (set by rig_plant_setup):
%   RigP  = furuta_rig_params().plant plus q1up, s1 (joint mapping)
%   RigIC = [th0 dth0 th1 dth1] initial state, rig convention

here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
base = fullfile(root,'Base_Model','models','furuta_electromechanical_base.slx');
lib  = 'furuta_rig_plant_lib';
file = fullfile(here,[lib '.slx']);

if bdIsLoaded(lib), close_system(lib,0); end
if isfile(file), delete(file); end
load_system(base); [~,bm] = fileparts(base);
cl = onCleanup(@() close_system(bm,0));
load_system('fl_lib'); load_system('ee_lib'); load_system('nesl_utility'); load_system('sm_lib');

new_system(lib,'Library');
S = [lib '/Rig Plant'];
add_block('built-in/Subsystem',S,'Position',[100 100 300 260]);

%% ---- Multibody part copied from the base model (keeps the CAD) ----
mb = {'World','MechanismConfiguration','Solver Configuration','base_link','arm_link', ...
      'pendulum_link','arm_joint','pendulum_joint'};
pos = [ 40 400; 40 480; 40 560; 160 420; 420 420; 680 420; 300 420; 560 420];
for k = 1:numel(mb)
    add_block([bm '/' mb{k}],[S '/' mb{k}],'Position',[pos(k,:) pos(k,:)+[70 50]]);
end
set_param([S '/Solver Configuration'],'Name','Solver MB');
set_param([S '/MechanismConfiguration'],'GravityVector','[0 -RigP.g 0]');
pc(S,'World',1,'R','base_link',1,'L');
pc(S,'MechanismConfiguration',1,'R','base_link',1,'L');
pc(S,'Solver MB',1,'R','base_link',1,'L');
pc(S,'base_link',1,'R','arm_joint',1,'L');
pc(S,'arm_joint',1,'R','arm_link',1,'L');
pc(S,'arm_link',1,'R','pendulum_joint',1,'L');
pc(S,'pendulum_joint',1,'R','pendulum_link',1,'L');

% Arm joint: motion from the (delayed) motor shaft
aj = [S '/arm_joint'];
set_param(aj,'TorqueActuationMode','ComputedTorque','MotionActuationMode','InputMotion', ...
    'SensePosition','off','SenseVelocity','off','PositionTargetSpecify','off', ...
    'DampingCoefficient','0');
% Pendulum joint: free, friction torque input, sense q and w
pj = [S '/pendulum_joint'];
set_param(pj,'TorqueActuationMode','InputTorque','MotionActuationMode','ComputedMotion', ...
    'SensePosition','on','SenseVelocity','on', ...
    'PositionTargetSpecify','on','PositionTargetPriority','High', ...
    'PositionTargetValue','RigP.q1up + RigP.s1*RigIC(3)','PositionTargetValueUnits','rad', ...
    'VelocityTargetSpecify','on','VelocityTargetPriority','High', ...
    'VelocityTargetValue','RigP.s1*RigIC(4)','VelocityTargetValueUnits','rad/s', ...
    'DampingCoefficient','0');

% Pendulum inertia: rig-equivalent rod in the CAD frame of Pendulum.STEP
% (rod points along -Y rotated by the CAD roll about X; X = pendulum axis, outward).
ps = [S '/pendulum_link/Visual'];
set_param(ps,'InertiaType','Custom', ...
    'Mass','RigP.pend.m','MassUnits','kg', ...
    'CenterOfMass','RigP.pendCOM','CenterOfMassUnits','m', ...
    'MomentsOfInertia','RigP.pendMoI','MomentsOfInertiaUnits','kg*m^2', ...
    'ProductsOfInertia','RigP.pendPoI','ProductsOfInertiaUnits','kg*m^2');

%% ---- Drive + DC motor (own physical network) ----
add_block('simulink/Sources/In1',[S '/u'],'Position',[-560 103 -530 117]);
add_block('simulink/User-Defined Functions/MATLAB Function',[S '/Drive (L298N)'],'Position',[-480 85 -380 135]);
setMF([S '/Drive (L298N)'], [ ...
 'function v = drive(u, Vsup, minV, Vd)\n' ...
 '%%#codegen\n' ...
 '%% main.c setMotorVolts: clamp, |u|<0.25 V -> 0, PWM = round(255*u/12) (8 bit)\n' ...
 'u = min(max(u,-Vsup),Vsup);\n' ...
 'if abs(u) < minV\n  pwm = 0;\nelse\n  pwm = round(u/Vsup*255);\nend\n' ...
 'va = Vsup*pwm/256;               %% average bridge voltage (ESP32 LEDC 8 bit: duty/256, as sim_rig.c)\n' ...
 '%% fitted drive dead band (L298N drop + gearbox stiction lumped, rig fit)\n' ...
 'if abs(va) > Vd\n  v = va - sign(va)*Vd;\nelse\n  v = 0;\nend\n']);
addC(S,'Vsup','12',[-560 140]); addC(S,'minV','0.25',[-560 170]); addC(S,'Vd','RigP.Vd',[-560 200]);
add_line(S,'u/1','Drive (L298N)/1'); add_line(S,'Vsup/1','Drive (L298N)/2');
add_line(S,'minV/1','Drive (L298N)/3'); add_line(S,'Vd/1','Drive (L298N)/4');

add_block(sprintf('nesl_utility/Simulink-PS\nConverter'),[S '/V2PS'],'Unit','V','Position',[-340 95 -310 125]);
add_line(S,'Drive (L298N)/1','V2PS/1');
add_block(sprintf('fl_lib/Electrical/Electrical Sources/Controlled Voltage\nSource'),[S '/Drive voltage'],'Position',[-260 80 -220 140]);
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[S '/Current'],'Position',[-170 30 -130 70]);
add_block('ee_lib/Electromechanical/Brushed Motors/DC Motor',[S '/DC Motor'],'Position',[-80 80 -20 140]);
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference',[S '/Gnd'],'Position',[-260 190 -220 220]);
add_block(sprintf('fl_lib/Mechanical/Rotational Elements/Mechanical\nRotational Reference'),[S '/Case'],'Position',[0 190 40 220]);
add_block(sprintf('fl_lib/Mechanical/Mechanical Sensors/Ideal Rotational\nMotion Sensor'),[S '/Shaft sensor'],'Position',[60 80 110 140]);
add_block(sprintf('nesl_utility/Solver\nConfiguration'),[S '/Solver Motor'],'Position',[-170 190 -130 220]);

set_param([S '/DC Motor'], ...
    'parameterization','ee.enum.dcparam_option.circuit_param', ...
    'Ra','RigP.motor.Ra','Ra_unit','Ohm','La','RigP.motor.La','La_unit','H', ...
    'emf_or_torque','ee.enum.emf_or_torque.ki','Ki','RigP.motor.Kt','Ki_unit','N*m/A', ...
    'J','RigP.motor.J','J_unit','kg*m^2','lam','RigP.motor.b','lam_unit','N*m*s/rad', ...
    'speed0','RigIC(2)','speed0_unit','rad/s');
set_param([S '/Shaft sensor'],'reference','foundation.enum.MeasurementReference.absolute', ...
    'acceleration_port','true','velocity_port','true','position_port','true', ...
    'offset','RigIC(1)','offset_unit','rad');

% CVS: input vT, + p, - n ; Current: + left, - right, I ; DC Motor: L1 +, L2 R(rotor), R1 -, R2 C
% port domains checked by trial connection (probe5): CVS RConn1 = vT (PS), Current RConn1 = I (PS)
pc(S,'V2PS',1,'R','Drive voltage',1,'R');           % vT
pc(S,'Drive voltage',1,'L','Current',1,'L');         % p -> sensor +
pc(S,'Current',2,'R','DC Motor',1,'L');              % sensor - -> motor +
pc(S,'DC Motor',1,'R','Gnd',1,'L');                  % motor -
pc(S,'Drive voltage',2,'R','Gnd',1,'L');             % n
pc(S,'Solver Motor',1,'R','Gnd',1,'L');
pc(S,'DC Motor',2,'R','Case',1,'L');                 % case
pc(S,'DC Motor',2,'L','Shaft sensor',1,'L');         % rotor -> sensor R

% sensor outputs: alpha, W, A
cvt(S,'Shaft sensor',1,'acc','rad/s^2',[160 60]);
cvt(S,'Shaft sensor',2,'vel','rad/s',[160 110]);
cvt(S,'Shaft sensor',3,'ang','rad',[160 160]);
add_block(sprintf('nesl_utility/PS-Simulink\nConverter'),[S '/PS cur'],'Unit','A','Position',[-120 -20 -90 0]);
pc(S,'Current',1,'R','PS cur',1,'L');

%% ---- 20 ms coupling delay (gearbox backlash) -> Multibody arm motion ----
dl = {'acc','0';'vel','RigIC(2)';'ang','RigIC(1)'};
for k = 1:3
    add_block('simulink/Continuous/Transport Delay',[S '/delay ' dl{k,1}], ...
        'DelayTime','RigP.delay','InitialOutput',dl{k,2},'BufferSize','4096', ...
        'Position',[240 35+50*k 290 65+50*k]);
    add_line(S,['PS ' dl{k,1} '/1'],['delay ' dl{k,1} '/1']);
end
add_block(sprintf('nesl_utility/Simulink-PS\nConverter'),[S '/arm motion'], ...
    'Unit','rad','FilteringAndDerivatives','provide','UdotUserProvided','2', ...
    'Position',[340 90 380 200]);
add_line(S,'delay ang/1','arm motion/1');
add_line(S,'delay vel/1','arm motion/2');
add_line(S,'delay acc/1','arm motion/3');
pc(S,'arm motion',1,'R','arm_joint',2,'L');

%% ---- Pendulum friction torque and outputs ----
cvt2(S,'pendulum_joint',2,'q1','rad',[780 300]);
cvt2(S,'pendulum_joint',3,'w1','rad/s',[780 350]);
add_block('simulink/User-Defined Functions/MATLAB Function',[S '/Pendulum friction'],'Position',[620 260 700 300]);
setMF([S '/Pendulum friction'], [ ...
 'function tau = pfric(w, J1, bp, Tp, TpVel, push, s1)\n%%#codegen\n' ...
 '%% viscous bp (1/s) and dry Tp (rad/s^2) of the rig fit, as torque on the joint,\n' ...
 '%% plus an external push given as pendulum angular acceleration (rad/s^2, rig th1 sign)\n' ...
 'tau = -J1*(bp*w + Tp*tanh(w/TpVel)) + s1*J1*push;\n']);
addC(S,'J1','RigP.pend.J1',[540 250]); addC(S,'bp','RigP.bp',[540 280]);
addC(S,'Tp','RigP.Tp',[540 310]); addC(S,'TpVel','RigP.TpVel',[540 340]);
add_line(S,'PS w1/1','Pendulum friction/1');
add_line(S,'J1/1','Pendulum friction/2'); add_line(S,'bp/1','Pendulum friction/3');
add_line(S,'Tp/1','Pendulum friction/4'); add_line(S,'TpVel/1','Pendulum friction/5');
add_block('simulink/Sources/In1',[S '/push'],'Position',[540 380 570 394]);   % input 2
add_line(S,'push/1','Pendulum friction/6');
add_block(sprintf('nesl_utility/Simulink-PS\nConverter'),[S '/tau1'],'Unit','N*m','Position',[720 265 750 295]);
add_line(S,'Pendulum friction/1','tau1/1');
pc(S,'tau1',1,'R','pendulum_joint',2,'L');

% th1 = s1*(q - q1up), dth1 = s1*w (continuous)
add_block('simulink/User-Defined Functions/MATLAB Function',[S '/to rig convention'],'Position',[880 300 980 360]);
setMF([S '/to rig convention'], [ ...
 'function [th1, dth1] = conv(q, w, q1up, s1)\n%%#codegen\n' ...
 'th1 = s1*(q - q1up);\ndth1 = s1*w;\n']);
addC(S,'q1up','RigP.q1up',[800 400]); addC(S,'s1','RigP.s1',[800 430]);
add_line(S,'PS q1/1','to rig convention/1'); add_line(S,'PS w1/1','to rig convention/2');
add_line(S,'q1up/1','to rig convention/3'); add_line(S,'s1/1','to rig convention/4');
add_line(S,'s1/1','Pendulum friction/7');

outs = {'th0','PS ang/1'; 'dth0','PS vel/1'; 'th1','to rig convention/1'; 'dth1','to rig convention/2'; 'i_mot','PS cur/1'};
for k = 1:size(outs,1)
    add_block('simulink/Sinks/Out1',[S '/' outs{k,1}],'Position',[1060 40+60*k 1090 54+60*k]);
    add_line(S,outs{k,2},[outs{k,1} '/1']);
end
set_param(S,'Description',sprintf(['Furuta rig plant (Simscape Multibody + Simscape Electrical), fitted to the ' ...
    'rig logs. In: u [V]. Out: th0, dth0 (motor shaft), th1, dth1 (0 = upright), i_mot. Needs RigP, RigIC ' ...
    '(rig_plant_setup).']));
save_system(lib,file);
close_system(lib,0);
fprintf('RIG_PLANT_BUILD_PASS %s\n',file);
end

% ------------------------------------------------------------------------
function pc(S,a,ia,sa,b,ib,sb)
% physical connection a.(L|R)Conn(ia) -> b.(L|R)Conn(ib)
pa = get_param([S '/' a],'PortHandles'); pb = get_param([S '/' b],'PortHandles');
ha = pa.([sa 'Conn']); hb = pb.([sb 'Conn']);
add_line(S,ha(ia),hb(ib),'autorouting','on');
end
function cvt(S,blk,ri,name,unit,p)
add_block(sprintf('nesl_utility/PS-Simulink\nConverter'),[S '/PS ' name],'Unit',unit,'Position',[p p+[30 20]]);
pc(S,blk,ri,'R',['PS ' name],1,'L');
end
function cvt2(S,blk,ri,name,unit,p)
cvt(S,blk,ri,name,unit,p);
end
function addC(S,name,val,p)
add_block('simulink/Sources/Constant',[S '/' name],'Value',val,'Position',[p p+[50 20]]);
end
function setMF(blk,code)
rt = sfroot; ch = rt.find('-isa','Stateflow.EMChart','Path',blk);
ch.Script = sprintf(code);
end
