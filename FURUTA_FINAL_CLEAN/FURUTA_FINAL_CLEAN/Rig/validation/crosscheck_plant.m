function res = crosscheck_plant(logfile, t0, dur)
%CROSSCHECK_PLANT  Same input -> same output: Simscape "Rig Plant" vs rig_ref_sim (= sim_rig.c
% equations), driven open loop by the u recorded in a rig log. SIMULATION vs SIMULATION.
%   res = crosscheck_plant(logfile, t0, dur)
R = furuta_rig_params; P = R.plant;
L = load_rig_log(logfile);
seg = L.seg{1};
i0 = seg(1) + max(1, round(t0/0.01)); n = round(dur/0.01);
idx = i0:i0+n-1;
u5 = kron(L.u(idx), [1;1]);                         % 100 Hz log -> 5 ms ticks
IC = ic_from_log(L, i0);
Xr = rig_ref_sim(u5, IC, P);
m = make_rig_plant_tb; rig_plant_setup(R, IC);
assignin('base','uTS', timeseries(u5, (0:numel(u5)-1)'*0.005));
tic; s = sim(m,'StopTime',num2str(numel(u5)*0.005)); tsim = toc;
Xs = [s.th0 s.dth0 s.th1 s.dth1]; Xs = Xs(1:numel(u5)+1,:);
d = Xs - Xr;
res.maxd = max(abs(d));                              % per state
res.tsim = tsim;
% compare with the log (100 Hz, every 2nd tick)
k = 1:2:size(Xs,1); k = k(1:min(numel(k),n));
res.rmsLog_sims = sqrt(mean((Xs(k,[1 3]) - [L.th0(idx(1:numel(k))) unwrap(L.th1(idx(1:numel(k))))]).^2));
fprintf('CROSSCHECK %s t0 %.1f s, %.1f s: max|Simscape-ref| th0 %.2e dth0 %.2e th1 %.2e dth1 %.2e (sim %.1f s wall)\n', ...
    shortname(logfile), t0, dur, res.maxd, tsim);
res.t = (0:size(Xs,1)-1)'*0.005; res.Xs = Xs; res.Xr = Xr; res.L = L; res.idx = idx;
end

function IC = ic_from_log(L, i)
% state at sample i: angles from the log, velocities by central difference (no filter lag)
th1u = unwrap(L.th1);
IC = [L.th0(i), (L.th0(i+1)-L.th0(i-1))/0.02, L.th1(i), (th1u(i+1)-th1u(i-1))/0.02];
end
function s = shortname(f), [~,s] = fileparts(f); end
