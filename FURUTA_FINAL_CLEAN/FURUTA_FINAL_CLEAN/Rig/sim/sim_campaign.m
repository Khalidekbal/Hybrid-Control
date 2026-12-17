function T = sim_campaign(delays, withPush)
%SIM_CAMPAIGN  SIMULATION runs of the three controllers on the Simscape rig plant (furuta_rig_sim):
% 'g' at 1 s, 60 s like the rig runs, nominal rig, coupling delay in DELAYS (ms).
% With withPush: the same run again with pushes at capture + 15 / 30 / 45 s
% (pendulum angular-acceleration pulses of 20 ms: 50, 100, 150 rad/s^2 = 1, 2, 3 rad/s kicks).
% Writes rig-style logs to results/sim_runs/ (first line says SIMULATION) and sim_runs.csv.
if nargin < 1, delays = [20 0]; end
if nargin < 2, withPush = true; end
here = fileparts(mfilename('fullpath')); out = fullfile(fileparts(here),'results','sim_runs');
if ~isfolder(out), mkdir(out); end
names = {'LQR','PP','PID'}; rows = {};
for d = delays
    P = furuta_rig_params().plant; P.delay = max(d,0.1)/1000;
    for mode = 1:3
        tag = sprintf('SIM_%s_d%02d', names{mode}, d);
        f = fullfile(out,[tag '.log']);
        S = run_rig_sim(mode, struct('P',P,'tEnd',61,'dlog',f));
        r = rig_run_stats(load_rig_log(f));
        fprintf('%s wall %.0f s: catch %.2f held %.1f settle %.2f pendRms %.2f armMean %.2f falls %d estop %d\n', ...
            tag, S.wall, r.catch, r.held, r.settle, r.pendRms, r.armMean, r.nFall, r.estop);
        rows(end+1,:) = {tag, names{mode}, d, 'none', r.catch, r.held, r.settle, r.pendRms, r.armMean, r.armRms, r.nCatch, r.nFall, r.estop}; %#ok<AGROW>
        if withPush && ~isnan(r.catch)
            tc = 1 + r.catch;                       % capture time on the sim clock ('g' at 1 s)
            pushes = [tc+15 50 0.02; tc+30 100 0.02; tc+45 150 0.02];
            fp = fullfile(out,[tag '_push.log']);
            S = run_rig_sim(mode, struct('P',P,'tEnd',61,'dlog',fp,'pushes',pushes));
            rp = rig_run_stats(load_rig_log(fp));
            fprintf('%s_push wall %.0f s: catch %.2f held %.1f falls %d estop %d\n', tag, S.wall, rp.catch, rp.held, rp.nFall, rp.estop);
            rows(end+1,:) = {[tag '_push'], names{mode}, d, '1/2/3 rad/s at +15/30/45 s', rp.catch, rp.held, rp.settle, rp.pendRms, rp.armMean, rp.armRms, rp.nCatch, rp.nFall, rp.estop}; %#ok<AGROW>
        end
    end
end
T = cell2table(rows,'VariableNames',{'run','ctrl','delay_ms','pushes','catch_s','held_s','settle_s','pendRms_deg','armMean_deg','armRms_deg','nCatch','nFall','estop'});
writetable(T, fullfile(fileparts(out),'sim_runs.csv'));
disp(T);
end
