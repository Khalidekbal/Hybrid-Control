function T = lqi_sim_study(mode, cand, tag)
%LQI_SIM_STUDY  SIMULATION: rig LQR (main.c gains) vs LQI (design_lqr, qi = 0.5) in furuta_rig_sim,
% nominal and with a 1 deg pendulum imbalance (constant 1.88 rad/s^2, = the zero error seen on the rig),
% plus two 1 rad/s pendulum kicks at 30 s and 45 s. SIMULATION ONLY.
if nargin < 1, mode = 1; end
if nargin < 3, tag = 'lqi'; end
D  = design_lqr([2.887 0.1969 2.5e-11 1e-12 0.5], 1);
D2 = design_lqr([2.887 0.8    2.5e-11 1e-12 0.5], 1);    % more arm-velocity weight (damping)
if nargin < 2 || isempty(cand)
cand = {'LQR main.c', struct('K_LQR',[-1.5 -1.2 22.0 2.2],'KI_LQR',0); ...
        'LQI qi0.5',  struct('K_LQR',round(D.K,3),'KI_LQR',round(D.Ki,3)); ...
        'LQI damped', struct('K_LQR',round(D2.K,3),'KI_LQR',round(D2.Ki,3))};
end
for c = 1:size(cand,1), fprintf('%s: K = %s, Ki = %.3f\n', cand{c,1}, mat2str(cand{c,2}.(firstK(cand{c,2}))), cand{c,2}.(firstKI(cand{c,2}))); end
imb = [0 1.88];
rows = {};
outDir = fullfile(fileparts(mfilename('fullpath')),'..','results','lqi_study'); if ~exist(outDir,'dir'), mkdir(outDir); end
for c = 1:size(cand,1)
    for d = imb
        setappdata(0,'furutaCtrlOverride',cand{c,2});
        touch_files();
        pushes = [0 d 61; 30 20 0.05; 45 -20 0.05];   % 1 rad/s kicks
        f = fullfile(outDir, sprintf('%s_%d_%g.log', tag, c, d));
        S = run_rig_sim(mode, struct('tEnd',61,'pushes',pushes,'dlog',f));
        r = rig_run_stats(load_rig_log(f));
        fprintf('%-11s imb %.2f: catch %.2f held %.1f pendRms %.2f armMean %.2f armRms %.2f falls %d (wall %.0f s)\n', ...
            cand{c,1}, d, r.catch, r.held, r.pendRms, r.armMean, r.armRms, r.nFall, S.wall);
        rows(end+1,:) = {cand{c,1}, d, r.catch, r.held, r.pendRms, r.armMean, r.armRms, r.nFall}; %#ok<AGROW>
    end
end
rmappdata(0,'furutaCtrlOverride'); touch_files();
T = cell2table(rows,'VariableNames',{'controller','imbalance_radps2','catch_s','held_s','pendRms_deg','armMean_deg','armRms_deg','falls'});
writetable(T, fullfile(outDir,[tag '_sim_study.csv']));
end

function n = firstK(s), f = fieldnames(s); n = f{startsWith(f,'K_')}; end
function n = firstKI(s), f = fieldnames(s); n = f{startsWith(f,'KI_')}; end

function touch_files()
% make Simulink see the changed constants (MATLAB Function dependency timestamps)
f = which('furuta_ctrl_params_host'); s = fileread(f);
fid = fopen(f,'w'); fwrite(fid, s); fclose(fid); pause(1.1);
end
