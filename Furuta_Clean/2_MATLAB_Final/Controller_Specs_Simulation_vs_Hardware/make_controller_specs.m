function make_controller_specs
%MAKE_CONTROLLER_SPECS  Settling time and all specs of LQR, PP and PID, from the recorded runs.
%   SIMULATION alone:       data/runs_simulation_alone.mat    (pendulum starts 5 or 10 deg from upright)
%   SIMULATION + swing-up:  data/runs_simulation_swingup.mat  (5 starts from hanging per controller)
%   HARDWARE + swing-up:    ../Rig/results/hw_session/*.mat   (real rig, ESP32 Simulink build)
% The same function (metrics) measures every run. Results go to data/*.csv and figures/*.png.
% To simulate again: measure_specs in Furuta_Clean/7_Simulation_Guide_and_Specs.
here = fileparts(mfilename('fullpath')); dd = fullfile(here,'data');
A = load(fullfile(dd,'runs_simulation_alone.mat')); S = load(fullfile(dd,'runs_simulation_swingup.mat'));
files = {'LQR','sl_lqi_r1';'LQR','sl_lqi_r2';'LQR','onefile_lqr_r1';'PP','sl_pp2b_r1';'PP','onefile_pp_r1';'PID','sl_pid_r2';'PID','onefile_pid_r1'};
H = cell(0,4); for i = 1:size(files,1), [t,L] = load_rig(fullfile(here,'..','Rig','results','hw_session',[files{i,2} '.mat'])); H(i,:) = {files{i,1}, files{i,2}, t, L}; end
write(A.runs,'start_angle_deg','specs_1_simulation_alone.csv',dd); write(S.runs,'arm_start_deg','specs_2_simulation_with_swingup.csv',dd); write(H,'file','specs_3_hardware_with_swingup.csv',dd);

N = {'LQR','PP','PID'}; col = [0 .45 .74; .85 .33 .10; .2 .6 .2];
f = figure('Visible','off','Theme','light','Position',[50 50 1300 850]);                  % 1: settling
src = {A.runs([A.runs{:,2}]' == 10,:), S.runs, H}; nm = {'SIMULATION, alone (10 deg start)','SIMULATION, after the swing-up','HARDWARE, after the swing-up'};
for r = 1:3, for m = 1:3
    subplot(3,3,3*(r-1)+m); hold on; grid on; patch([0 4 4 0],[-3 -3 3 3],[.8 .8 .8],'EdgeColor','none','FaceAlpha',.5); q = src{r}(strcmp(src{r}(:,1),N{m}),:);
    for i = 1:size(q,1), [b0,b1] = hold_window(q{i,3},q{i,4}); w = b0:b1; s = sign(q{i,4}(b0,3)); plot(q{i,3}(w)-q{i,3}(b0), s*q{i,4}(w,3),'Color',col(m,:)); end
    xlim([0 4]); ylim([-13 13]); title(sprintf('%s: %s (%d)',N{m},nm{r},size(q,1)),'FontSize',9); if m == 1, ylabel('\theta_1 [deg]'); end, if r == 3, xlabel('time after the controller takes over [s]'); end
end, end
exportgraphics(f,fullfile(here,'figures','1_settling_all_runs.png'),'Resolution',140);
f = figure('Visible','off','Theme','light','Position',[50 50 1300 800]); lab = {'\theta_1 pendulum [deg]','\theta_0 arm [deg]','u [V]'}; ci = [3 1 6];
for m = 1:3, q = H(strcmp(H(:,2),['onefile_' lower(N{m}) '_r1']),:);                        % 2: runs of 19 Dec 2026
    for k = 1:3, subplot(3,3,3*(k-1)+m); y = q{4}(:,ci(k)); if k == 1, y(find(abs(diff(y)) > 180)+1) = NaN; end
        plot(q{3},y,'Color',col(m,:)); grid on; xlim([0 60]); if k == 1, title(['HARDWARE, 19 Dec 2026: ' N{m}]); ylim([-190 190]); yticks(-180:90:180); elseif k == 2, ylim([-40 40]); else, ylim([-13 13]); end
        if m == 1, ylabel(lab{k}); end, if k == 3, xlabel('time after Go [s]'); end, end
end
exportgraphics(f,fullfile(here,'figures','2_hardware_runs_19_Dec_2026.png'),'Resolution',140);
end

function [t,L] = load_rig(file)
d = load(file); t = double(d.hwLogT(:)); L = double(d.hwLog); if size(L,1) == 11 && size(L,2) ~= 11, L = L.'; end
st = L(:,10); k0 = find(st(1:end-1) == 0 & st(2:end) > 0,1,'last') + 1; if isempty(k0), k0 = 1; end
k1 = k0; while k1 < numel(st) && st(k1+1) > 0, k1 = k1 + 1; end                             % the last Go in the file is this run
t = t(k0:k1) - t(k0); L = L(k0:k1,:); fprintf('%s: %.1f s, sample %.3f s, largest gap %.3f s\n',file,t(end),median(diff(t)),max(diff(t)));
end

function [b0,b1,first] = hold_window(t,L)                                                  % the longest hold of the run
st = L(:,10); kc = find([0; st(1:end-1)] ~= 2 & st == 2); first = kc(1); best = -1;
for i = kc', j = i; while j < numel(st) && st(j+1) == 2, j = j + 1; end, if t(j)-t(i) > best, best = t(j)-t(i); b0 = i; b1 = j; end, end
end

function c = metrics(t,L)
[b0,b1,first] = hold_window(t,L); w = b0:b1; tt = t(w)-t(b0); th1 = L(w,3); th0 = L(w,1); u = L(w,6); st = L(:,10); w5 = tt <= 5; e0 = th1(1); n1 = round(1/median(diff(tt)));
bad = abs(th1) >= 3; s3 = NaN; is = numel(tt); for i = 1:numel(bad)-n1+1, if ~any(bad(i:i+n1-1)), s3 = tt(i); is = i; break, end, end
o = find(abs(th1(w5)) > 2,1,'last'); s2 = 0; if ~isempty(o), s2 = tt(min(o+1,end)); end; if s2 > 4.5, s2 = NaN; end   % NaN = touched 2 deg again at the end of the 5 s
rise = tt(find(abs(th1) <= 0.1*abs(e0),1)); if isempty(rise), rise = NaN; end
[pk,ip] = max(-sign(e0)*th1(w5)); pk = max(pk,0); hd = tt >= 2;
c = {t(first), t(b0), e0, s3, t(b0)+s3, s2, rise, pk, 100*pk/abs(e0), tt(ip), mean(th1(hd)), mean(th0(hd)), rms(th1(hd)), std(th0(hd),1), max(abs(th1(is:end))), max(abs(th0)), ...
     max(abs(u(w5))), rms(u(hd)), tt(end), sum(st(1:end-1) == 2 & st(2:end) == 1)};
end

function write(runs,second,file,dd)
rows = cell(0,22); for i = 1:size(runs,1), rows(i,:) = [runs(i,1:2) metrics(runs{i,3},runs{i,4})]; end
T = cell2table(rows,'VariableNames',{'controller',second,'first_catch_s','hold_start_s','takeover_angle_deg','settling_3deg_s','go_to_settled_s','settling_2deg_s','rise_s','overshoot_deg','overshoot_pct','peak_time_s', ...
    'pend_mean_deg','arm_mean_deg','pend_rms_deg','arm_rms_deg','pend_max_after_settling_deg','arm_max_deg','u_peak_V','u_rms_V','hold_s','falls'});
writetable(T,fullfile(dd,file)); disp(T(:,1:13)); disp(T(:,[1 2 14:22]));
end
