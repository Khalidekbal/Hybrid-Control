function r = rig_run_stats(L)
%RIG_RUN_STATS  Run statistics with the definitions of the release README, for RIG logs and for
% SIMULATION logs written by export_dlog (same code for both):
%   catch   = first '>> CAPTURE t=..' (s after g)
%   held    = time from that capture to the next STABILIZE -> SWINGUP or the end of the log
%   settle  = time after the capture until |th1| < 3 deg and |th0| < 15 deg hold for 1 s
%   pendRms = rms th1 (deg), armMean = mean th0 (deg), over the first hold after its first 2 s
%   nCatch, nFall, estop
%   L = load_rig_log(file)
r = struct('file',string(L.file),'catch',NaN,'held',NaN,'settle',NaN,'pendRms',NaN,'armMean',NaN, ...
    'armRms',NaN,'nCatch',0,'nFall',0,'estop',false);
ev = L.events; txt = ev.text;
ic = find(startsWith(txt,"CAPTURE"));
r.nCatch = numel(ic);
r.nFall = nnz(contains(txt,"STABILIZE -> SWINGUP"));
r.estop = any(contains(txt,["ESTOP","E-STOP","SAFETY"]));
if isempty(ic), return; end
tk = regexp(txt(ic(1)),'t=([\d.]+)s','tokens','once');
r.catch = str2double(tk{1});
tc = ev.t(ic(1));                                       % log clock of the capture
fall = ev.t(contains(txt,"STABILIZE -> SWINGUP") & ev.t > tc);
tEnd = L.t(end); if ~isempty(fall), tEnd = fall(1); end
r.held = tEnd - tc;
k = L.t > tc & L.t <= tEnd;
th1 = rad2deg(L.th1(k)); th0 = rad2deg(L.th0(k)); t = L.t(k);
ok = abs(th1) < 3 & abs(th0) < 15;
% settle: first sample from which ok holds for 1 s
n1 = round(1/0.01);
for i = 1:numel(ok)-n1+1
    if all(ok(i:i+n1-1)), r.settle = t(i) - tc; break; end
end
kk = t > tc + 2;
if nnz(kk) > 10
    r.pendRms = sqrt(mean(th1(kk).^2));
    r.armMean = mean(th0(kk));
    r.armRms  = sqrt(mean(th0(kk).^2));
end
end
