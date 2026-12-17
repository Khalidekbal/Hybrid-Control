function S = run_rig_sim(mode, opt)
%RUN_RIG_SIM  One closed-loop SIMULATION run of furuta_rig_sim.slx.
%   S = run_rig_sim(mode, opt)   mode 1 LQR, 2 PP, 3 PID
%   opt.tEnd (s, default 61), opt.tGo (1), opt.P (plant struct, default nominal), opt.IC,
%   opt.pushes = [t1 a1 dur1; ...] pendulum pushes (s, rad/s^2, s), opt.estopT (1e6 = never),
%   opt.dlog = file name to write a rig-style D-line log (optional)
%   S.t, S.log (n x 11: th0deg dth0 th1deg dth1 refdeg u E pump refRawdeg state mode),
%   S.X (true plant states), S.u, S.wall (s)
d = struct('tEnd',61,'tGo',1,'P',[],'IC',[0 0 pi 0],'pushes',zeros(0,3),'estopT',1e6,'dlog','');
if nargin < 2, opt = struct; end
fn = fieldnames(d); for k = 1:numel(fn), if ~isfield(opt,fn{k}), opt.(fn{k}) = d.(fn{k}); end, end
R = furuta_rig_params;
if isempty(opt.P), opt.P = R.plant; end
R.plant = opt.P;
rig_plant_setup(R, opt.IC);
assignin('base','stabMode',mode);
assignin('base','simTGo',opt.tGo);
assignin('base','simEstopT',opt.estopT);
assignin('base','pushTS',push_ts(opt.pushes, opt.tEnd));
m = 'furuta_rig_sim'; load_system(m);
tic; so = sim(m,'StopTime',num2str(opt.tEnd)); S.wall = toc;
S.log = so.ctrlLog; if ndims(S.log) == 3, S.log = permute(S.log,[3 2 1]); end
S.X = so.plantX; S.u = so.uLog(:);
S.t = (0:size(S.log,1)-1)'*0.005;
S.mode = mode; S.opt = opt;
if ~isempty(opt.dlog), export_dlog(S, opt.dlog); end
end

function ts = push_ts(p, tEnd)
if isempty(p), ts = timeseries(0,0); return; end
t = (0:0.001:tEnd)'; a = zeros(size(t));
for k = 1:size(p,1), a(t >= p(k,1) & t < p(k,1) + p(k,3)) = p(k,2); end
ts = timeseries(a, t);
end
