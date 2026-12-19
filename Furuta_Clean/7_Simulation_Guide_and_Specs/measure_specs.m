function measure_specs(part)
%MEASURE_SPECS  Measure the specs of LQR, PP and PID and save them in data/ and figures/.
%   measure_specs            everything (about 15 minutes)
%   measure_specs('alone')   SIMULATION, controller alone: pendulum starts 5 or 10 deg from upright
%   measure_specs('swingup') SIMULATION, swing-up + controller: 5 starts from hanging per controller
%   measure_specs('rig')     HARDWARE, from the saved runs of the ESP32 Simulink build
%   measure_specs('plots')   tables and figures from the saved data
% The model is changed in memory only and never saved.
if nargin < 1, for p = {'alone','swingup','rig','plots'}, measure_specs(p{1}); end, return, end
here = fileparts(mfilename('fullpath')); N = {'LQR','PP','PID'}; dd = fullfile(here,'data');
switch part
case 'alone'
    rows = {}; runs = {};
    for m = 1:3, for a = [5 10]
        [t,L] = run_model(here, m, [0 0 deg2rad(a) 0], 15);
        rows(end+1,:) = [{N{m}, a} metrics(t, L)]; runs(end+1,:) = {N{m}, a, t, L}; %#ok<AGROW>
        fprintf('alone %s %d deg done\n', N{m}, a);
    end, end
    save(fullfile(dd,'runs_alone.mat'),'runs'); writetable(tab(rows,'start_angle_deg'), fullfile(dd,'specs_controller_alone.csv'));
case 'swingup'
    rows = {}; runs = {};
    for m = 1:3, for a = [-2 -1 0 1 2]                    % small arm offsets, like placing the arm by hand
        [t,L] = run_model(here, m, [deg2rad(a) 0 pi 0], 41);
        rows(end+1,:) = [{N{m}, a} metrics(t, L)]; runs(end+1,:) = {N{m}, a, t, L}; %#ok<AGROW>
        fprintf('swing-up %s arm %+d deg done\n', N{m}, a);
    end, end
    save(fullfile(dd,'runs_swingup.mat'),'runs'); writetable(tab(rows,'arm_start_deg'), fullfile(dd,'specs_with_swingup.csv'));
case 'rig'
    h = fullfile(here,'..','2_MATLAB_Final','Rig','results','hw_session'); rows = {}; runs = {};
    for f = {'LQR','sl_lqi_r1';'LQR','sl_lqi_r2';'PP','sl_pp2b_r1';'PID','sl_pid_r2'}'
        d = load(fullfile(h,[f{2} '.mat'])); t = double(d.hwLogT(:)); L = double(d.hwLog);
        if size(L,1) == 11 && size(L,2) ~= 11, L = L.'; end
        st = L(:,10); k0 = find(st(1:end-1) == 0 & st(2:end) > 0, 1, 'last') + 1; if isempty(k0), k0 = 1; end
        k1 = k0; while k1 < numel(st) && st(k1+1) > 0, k1 = k1 + 1; end   % the last Go in the file = this run
        t = t(k0:k1) - t(k0); L = L(k0:k1,:);
        rows(end+1,:) = [f(1) f(2) metrics(t, L)]; runs(end+1,:) = {f{1}, f{2}, t, L}; %#ok<AGROW>
    end
    save(fullfile(dd,'runs_hardware.mat'),'runs'); writetable(tab(rows,'file'), fullfile(dd,'specs_hardware.csv'));
case 'plots'
    col = [0 .45 .74; .85 .33 .10; .2 .6 .2]; A = load(fullfile(dd,'runs_alone.mat')); B = load(fullfile(dd,'runs_hardware.mat')); C = load(fullfile(dd,'runs_swingup.mat'));
    f = figure('Visible','off','Theme','light','Position',[100 100 1100 700]); lab = {'\theta_1 pendulum [deg]','\theta_0 arm [deg]','u [V]'}; ci = [3 1 6];
    for k = 1:3, subplot(3,1,k); hold on; grid on; for m = 1:3, r = A.runs(strcmp(A.runs(:,1),N{m}) & [A.runs{:,2}]' == 10,:); plot(r{3}, r{4}(:,ci(k)),'Color',col(m,:)); end, xlim([0 6]); ylabel(lab{k}); end
    subplot(3,1,1); title('SIMULATION, controller alone: pendulum released 10 deg from upright'); legend(N); yline([-2 2],'k:','HandleVisibility','off'); subplot(3,1,3); xlabel('time after Go [s]');
    exportgraphics(f, fullfile(here,'figures','controller_alone.png'),'Resolution',130);
    f = figure('Visible','off','Theme','light','Position',[100 100 1250 800]); hw = {'sl_lqi_r2','sl_pp2b_r1','sl_pid_r2'};
    for m = 1:3
        rs = C.runs(strcmp(C.runs(:,1),N{m}) & [C.runs{:,2}]' == 0,:); rr = B.runs(strcmp(B.runs(:,2),hw{m}),:);
        for k = 1:3, subplot(3,3,3*(k-1)+m); hold on; grid on
            [ts,Ls] = aligned(rs{3},rs{4}); [tr,Lr] = aligned(rr{3},rr{4});
            plot(ts,Ls(:,ci(k)),'Color',col(m,:)); plot(tr,Lr(:,ci(k)),'k'); xlim([-1 8]);
            if k == 1, title(N{m}); ylim([-40 40]); if m == 1, legend('SIMULATION','HARDWARE'); end, end
            if m == 1, ylabel(lab{k}); end, if k == 3, xlabel('time after the catch [s]'); end
        end
    end
    exportgraphics(f, fullfile(here,'figures','simulation_vs_hardware.png'),'Resolution',130);
    f = figure('Visible','off','Theme','light','Position',[100 100 1100 650]); r = C.runs(strcmp(C.runs(:,1),'LQR') & [C.runs{:,2}]' == 0,:); cs = [3 1 10]; ll = {'\theta_1 [deg]','\theta_0 [deg]','state'};
    for k = 1:3, subplot(3,1,k); plot(r{3}, r{4}(:,cs(k)),'Color',col(1,:)); grid on; ylabel(ll{k}); xlim([0 20]); end
    yticks(0:3); ylim([-.2 3.2]); yticklabels({'IDLE','SWINGUP','STABILIZE','ESTOP'}); xlabel('time after Go [s]'); subplot(3,1,1); title('SIMULATION: one full run, swing-up then LQR');
    exportgraphics(f, fullfile(here,'figures','full_run_swingup_and_hold.png'),'Resolution',130);
end
end

function [t,L] = run_model(here, mode, ic, tEnd)
persistent work, if isempty(work), work = tempname; mkdir(work); end, old = cd(work); back = onCleanup(@() cd(old));
m = 'furuta_simple_sim_hbridge'; if bdIsLoaded(m), close_system(m,0); end
load_system(fullfile(here,'..','2_MATLAB_Final','Simple_Simulation',[m '.slx'])); shut = onCleanup(@() close_system(m,0));
set_param([m '/Controller: 1 LQR, 2 PP, 3 PID'],'Value',num2str(mode)); assignin(get_param(m,'ModelWorkspace'),'RigIC',ic);
s = [m '/1 Counts to angles and speeds/'];                % first speed sample starts from the real start angle
set_param([s 'Arm speed/previous angle'],'InitialCondition',num2str(ic(1),17));   % the pendulum filter reads RigIC itself
go = 1; if abs(ic(3)) < 1, go = 0.01; end                  % near upright: press Go at once
set_param([m '/Start (g)'],'Time',num2str(go));
so = sim(m,'StopTime',num2str(tEnd)); r = so.results.Data; if ndims(r) == 3, r = permute(r,[3 2 1]); end %#ok<ISMAT>
t = (0:size(r,1)-1)'*0.005 - go;                  % time from Go
L = nan(size(r,1),11); L(:,1:4) = r(:,1:4); L(:,6:7) = r(:,5:6); L(:,10) = r(:,7); L(:,11) = mode;
end

function c = metrics(t, L)
% the same code for SIMULATION and HARDWARE
st = L(:,10); kc = find([0; st(1:end-1)] ~= 2 & st == 2); c = [num2cell(nan(1,17))]; c{2} = 0; c{17} = sum(st(1:end-1) == 2 & st(2:end) ~= 2 & st(2:end) ~= 0);
if isempty(kc), return, end
best = -1; for i = kc', j = i; while j < numel(st) && st(j+1) == 2, j = j + 1; end, if t(j)-t(i) > best, best = t(j)-t(i); b0 = i; b1 = j; end, end
w = b0:b1; tt = t(w) - t(b0); th1 = L(w,3); th0 = L(w,1); u = L(w,6); w5 = tt <= 5; e0 = th1(1);
out = find(abs(th1(w5)) > 2, 1, 'last'); s2 = 0; if ~isempty(out), s2 = tt(min(out+1,end)); end
s3 = NaN; bad = abs(th1) >= 3; dt = median(diff(tt)); n1 = round(1/dt);
for i = 1:numel(bad)-n1+1, if ~any(bad(i:i+n1-1)), s3 = tt(i); break, end, end
rise = tt(find(abs(th1) <= 0.1*abs(e0),1)); if isempty(rise), rise = NaN; end
op = -sign(e0)*th1(w5); [pk,ip] = max(op); ss = tt >= 3 & tt <= 13; hd = tt >= 2;
c = {t(kc(1)), best, e0, rise, 100*max(pk,0)/abs(e0), tt(ip), s2, s3, mean(th1(ss)), mean(th0(ss)), sqrt(mean(th1(hd).^2)), ...
     sqrt(mean((th0(hd)-mean(th0(hd))).^2)), max(abs(th0)), max(abs(u(w5))), sqrt(mean(u(w5).^2)), 100*mean(abs(u(w5)) >= 11.9), c{17}};
end

function T = tab(rows, second)
T = cell2table(rows,'VariableNames',{'controller',second,'first_catch_s_after_go','longest_hold_s','theta1_at_takeover_deg','rise_90_s','overshoot_pct','peak_time_s', ...
    'settle_2deg_s','settle_3deg_for_1s_s','theta1_steady_deg','theta0_steady_deg','theta1_rms_deg','theta0_rms_deg','theta0_max_deg','u_peak_V','u_rms_V','saturated_pct','falls'});
disp(T)
end

function [tt,LL] = aligned(t, L)
st = L(:,10); kc = find([0; st(1:end-1)] ~= 2 & st == 2); best = -1;
for i = kc', j = i; while j < numel(st) && st(j+1) == 2, j = j + 1; end, if t(j)-t(i) > best, best = t(j)-t(i); b0 = i; end, end
w = t >= t(b0)-1 & t <= t(b0)+8; tt = t(w)-t(b0); LL = L(w,:);
end
