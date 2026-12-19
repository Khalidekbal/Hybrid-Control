function S = run_simple_sim(mode, opt)
%RUN_SIMPLE_SIM  One SIMULATION run of Simple_Simulation/furuta_simple_sim_hbridge.slx for the report.
%   S = run_simple_sim(mode, opt)   mode 1 LQR, 2 PP, 3 PID
%   opt.tEnd (s), opt.P (plant struct for the robustness runs), opt.arm0 (start angle of the arm, rad; needs opt.P),
%   opt.pushes = [t a dur; ...]
%   (pendulum pushes: s, rad/s^2, s; at most two).
%   S.t, S.log with the columns of the rig log: th0deg dth0 th1deg dth1 - u E - - state mode
% All changes are made in memory. The model file is never saved.
persistent work
d = struct('tEnd',31,'P',[],'arm0',0,'pushes',zeros(0,3)); if nargin < 2, opt = struct; end
for f = fieldnames(opt)', d.(f{1}) = opt.(f{1}); end
root = fileparts(fileparts(mfilename('fullpath')));
if isempty(work), work = tempname; mkdir(work); end
old = cd(work); back = onCleanup(@() cd(old));
m = 'furuta_simple_sim_hbridge'; if bdIsLoaded(m), assert(strcmp(get_param(m,'Dirty'),'off'),'Save or close the modified model before running this test.'); close_system(m,0); end
load_system(fullfile(root,'Simple_Simulation',[m '.slx'])); shut = onCleanup(@() close_system(m,0));
set_param([m '/Controller: 1 LQR, 2 PP, 3 PID'],'Value',num2str(mode));
if ~isempty(d.P)                                  % plant with one parameter changed
    R = furuta_rig_params; R.plant = d.P; P = rig_plant_setup(R,[d.arm0 0 pi 0]); evalin('base','clear RigP RigIC');
    assignin(get_param(m,'ModelWorkspace'),'RigP',P); assignin(get_param(m,'ModelWorkspace'),'RigIC',[d.arm0 0 pi 0]);
    q = find_system(m,'LookUnderMasks','all','Name','Arm speed'); set_param([q{1} '/previous angle'],'InitialCondition',num2str(d.arm0,17));
    set_param([m '/5 Motor and pendulum (Simscape)/PWM and direction/dead band 5.7 V'],'LowerValue',num2str(-P.Vd,17),'UpperValue',num2str(P.Vd,17));
end
J = [m '/Push test (off)'];
for k = 1:size(d.pushes,1)
    p = d.pushes(k,:); n = {'push starts','push ends'};
    if k == 2                                     % second push: two more steps into the sum
        for q = 1:2, add_block([J '/' n{q}],[J '/' n{q} ' 2']); n{q} = [n{q} ' 2']; end
        set_param([J '/add'],'Inputs','+-+-'); add_line(J,[n{1} '/1'],'add/3'); add_line(J,[n{2} '/1'],'add/4');
    end
    set_param([J '/' n{1}],'Time',num2str(p(1),17),'After',num2str(p(2))); set_param([J '/' n{2}],'Time',num2str(p(1)+p(3),17),'After',num2str(p(2)));
end
so = sim(m,'StopTime',num2str(d.tEnd)); r = so.results.Data; if ndims(r) == 3, r = permute(r,[3 2 1]); end
S.t = (0:size(r,1)-1)'*0.005; z = nan(size(r,1),1);
S.log = [r(:,1:4) z r(:,5:6) z z r(:,7) 0*z + mode]; S.log(:,11) = mode;
S.mode = mode; S.opt = d;
end
