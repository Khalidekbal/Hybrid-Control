function export_dlog(S, file)
%EXPORT_DLOG  Write a simulated (or ESP32-Simulink) run as a main.c-style run log, so the rig tools
% (sim_test/push_stats.py, hold_stats.py, load_rig_log.m, rig_run_stats.m) read it unchanged.
%   S.t (s, 5 ms ticks), S.log (n x 11: th0deg dth0 th1deg dth1 refdeg u E pump refRawdeg state mode)
% Lines: "Hybrid control STARTED", 100 Hz "D,ms,..." while SWINGUP/STABILIZE (every 2nd tick, as
% main.c diagCounter), ">> CAPTURE t=..", ">> Transition: A -> B (..)", "SAFETY/E-STOP .. -> ESTOP".
% The first line says SIMULATION or the source, so a file is never mistaken for a rig log.
names = {'IDLE','SWINGUP','STABILIZE','ESTOP'}; ctrl = {'LQR','POLE','PID'};
lg = S.log; st = lg(:,10); n = size(lg,1);
fid = fopen(file,'w'); c = onCleanup(@() fclose(fid));
src = 'SIMULATION (MATLAB furuta_rig_sim)'; if isfield(S,'source'), src = S.source; end
fprintf(fid,'# %s, written %s\n', src, datestr(now,'yyyy-mm-dd HH:MM:SS')); %#ok<TNOW1,DATST>
cnt = 0; tSw = NaN; armMax = 0;
for k = 2:n
    ms = round(S.t(k)*1000);
    a = st(k-1); b = st(k);
    if a == 0 && (b == 1 || b == 2)
        fprintf(fid,'%s Hybrid control STARTED (%s)\n', ts(ms), names{b+1}); tSw = S.t(k); armMax = 0;
    end
    if b == 1, armMax = max(armMax, abs(lg(k,1))); end
    if a == 1 && b == 2
        fprintf(fid,'%s >> CAPTURE t=%.2fs th1=%.1f dth1=%.2f th0=%.1f dth0=%.2f armMax=%.0f\n', ts(ms), ...
            S.t(k) - tSw, lg(k,3), lg(k,4), lg(k,1), lg(k,2), armMax);
        fprintf(fid,'%s >> Transition: SWINGUP -> STABILIZE (%s)\n', ts(ms), ctrl{max(1,min(3,lg(k,11)))});
    elseif a == 2 && b == 1
        why = 'pendulum'; if abs(lg(k,3)) <= 35, why = 'arm'; end
        fprintf(fid,'%s >> Transition: STABILIZE -> SWINGUP (%s th0=%.1f th1=%.1f)\n', ts(ms), why, lg(k,1), lg(k,3));
    elseif b == 3 && a ~= 3
        fprintf(fid,'%s SAFETY/E-STOP: th0=%.1f deg -> ESTOP\n', ts(ms), lg(k,1));
    elseif b == 0 && a ~= 0
        fprintf(fid,'%s STOP -> IDLE\n', ts(ms));
    end
    if b == 1 || b == 2
        cnt = cnt + 1;
        if cnt >= 2
            cnt = 0;
            fprintf(fid,'%s D,%d,%.1f,%.2f,%.1f,%.2f,%.1f,%.1f,%.2f,%.2f,%.1f\n', ts(ms), ms, lg(k,1:9));
        end
    end
end
end

function s = ts(ms)
s = sprintf('%02d:%02d:%02d.%03d', floor(ms/3600000), mod(floor(ms/60000),60), mod(floor(ms/1000),60), mod(ms,1000));
end
