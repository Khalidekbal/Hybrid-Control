function out = probe_rig_plant
%PROBE_RIG_PLANT  Find the CAD joint mapping (q1up, s1, sx) and check the motor numbers.
% 1) pendulum released at q = 0.3 rad with heavy damping, motor off -> hanging q
% 2) motor step +12 V from rest -> initial accel Bu*(12-Vd), final speed Bu*(12-Vd)/a
% 3) pendulum held near upright, +12 V step -> sign and size of the coupling
here = fileparts(mfilename('fullpath')); addpath(here, fullfile(fileparts(here),'params'));
R = furuta_rig_params;
m = 'probe_rig_plant_tb'; mk_tb(m);
RigP = rig_plant_setup(R,[0 0 0 0]);
RigP.q1up = 0; RigP.s1 = 1;                  % raw joint angle out
% --- 1: hanging position
P1 = RigP; P1.bp = 8; P1.Tp = 0; assignin('base','RigP',P1);
assignin('base','RigIC',[0 0 0.3 0]); assignin('base','uTest',0);
s = sim(m,'StopTime','4');
q = s.th1.Data(end); fprintf('PROBE hanging q = %.4f rad (%.1f deg)\n', q, q*180/pi);
out.qhang = q;
% --- 2: motor step
assignin('base','RigP',RigP); assignin('base','RigIC',[0 0 0 0]); assignin('base','uTest',12);
s = sim(m,'StopTime','0.5');
t = s.dth0.Time; w = s.dth0.Data;
k = find(t >= 0.01,1); fprintf('PROBE motor: accel(10 ms) %.1f (model %.1f), w(0.5 s) %.2f (model %.2f) rad/s\n', ...
    w(k)/t(k), R.plant.Bu*(12-R.plant.Vd), w(end), R.plant.Bu*(12*round(255)/255-R.plant.Vd)/R.plant.a);
out.motor = [w(k)/t(k) w(end)];
% --- 3: coupling near upright: q = qhang + pi, tiny damping, 12 V step for 60 ms
qup = q + pi;
P3 = RigP; P3.bp = 0; P3.Tp = 0; assignin('base','RigP',P3);
assignin('base','RigIC',[0 0 qup 0]); assignin('base','uTest',12);
s = sim(m,'StopTime','0.06');
t = s.th1.Time; q1 = s.th1.Data - qup; th0 = s.th0.Data;
% expected (rig model): dd(th1) = Kp * a0(t-20ms) ; a0 from the motor
k = find(t >= 0.05,1);
a0 = R.plant.Bu*(12-R.plant.Vd);  % initial accel, decays with a
fprintf('PROBE coupling: q-qup at 50 ms = %.5f rad; th0 at 30 ms = %.5f rad\n', q1(k), th0(find(t>=0.03,1)));
out.q50 = q1(k);
close_system(m,0);
end

function mk_tb(m)
if bdIsLoaded(m), close_system(m,0); end
new_system(m); load_system('furuta_rig_plant_lib');
add_block('simulink/Sources/Constant',[m '/u'],'Value','uTest','Position',[20 100 60 120]);
add_block('furuta_rig_plant_lib/Rig Plant',[m '/Rig Plant'],'Position',[120 60 260 200]);
add_line(m,'u/1','Rig Plant/1');
add_block('simulink/Sources/Constant',[m '/no push'],'Value','0','Position',[20 160 60 180]);
add_line(m,'no push/1','Rig Plant/2');
n = {'th0','dth0','th1','dth1','i_mot'};
for k = 1:5
    add_block('simulink/Sinks/To Workspace',[m '/' n{k}],'VariableName',n{k},'SaveFormat','Timeseries','Position',[340 40+40*k 400 60+40*k]);
    add_line(m,['Rig Plant/' num2str(k)],[n{k} '/1']);
end
set_param(m,'Solver','daessc','MaxStep','1e-3','RelTol','1e-6','AbsTol','1e-8','ReturnWorkspaceOutputs','on');
try, set_param(m,'SimMechanicsOpenEditorOnUpdate','off'); catch, end
end
