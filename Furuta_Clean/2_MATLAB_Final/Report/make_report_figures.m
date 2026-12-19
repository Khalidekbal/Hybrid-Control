function make_report_figures(parts)
%MAKE_REPORT_FIGURES  Every figure and metric table used in the final technical report.
%   make_report_figures            all parts
%   make_report_figures({'sim'})   one or more of: models, cad, plant, stability, design, sim, rig,
%                                  compare, push
% Output: Report/figures/*.png and Report/data/*.csv. Every plot is labelled SIMULATION or RIG.
root = fileparts(fileparts(mfilename('fullpath')));
rig  = fullfile(root,'Rig');
cd(rig); rig_startup; addpath(fileparts(mfilename('fullpath')));
F = fullfile(root,'Report','figures'); Dd = fullfile(root,'Report','data');
if ~exist(F,'dir'), mkdir(F); end
if ~exist(Dd,'dir'), mkdir(Dd); end
all = {'models','plant','stability','design','sim','robust','rig','compare','push'};
if nargin < 1, parts = all; end
set(groot,'defaultAxesFontSize',10,'defaultLineLineWidth',1.1,'defaultFigureColor','w');
for k = 1:numel(parts)
    t0 = tic; fprintf('== %s\n', parts{k});
    try
        feval(['part_' parts{k}], root, rig, F, Dd);
        fprintf('   done in %.0f s\n', toc(t0));
    catch e
        fprintf('   FAILED: %s\n', getReport(e,'basic','hyperlinks','off'));
    end
end
end

%% ------------------------------------------------------------------ colours
function c = col(m)
C = [0.00 0.45 0.74; 0.85 0.33 0.10; 0.20 0.60 0.20];   % LQR, PP, PID
c = C(m,:);
end
function n = cname(m), N = {'LQR','PP','PID'}; n = N{m}; end
function savefig_(f, file)
try, theme(f,'light'); catch, end
exportgraphics(f, file, 'Resolution', 200, 'BackgroundColor', 'white'); close(f);
end

%% ------------------------------------------------------------------ 1. model screenshots
function part_models(root, rig, F, ~)
shots = {
 fullfile(rig,'hardware','furuta_esp32.slx'),               'Furuta Controller',             'mdl_ctrl_controller'
 fullfile(rig,'plant','furuta_rig_plant_lib.slx'),          '',                              'mdl_plant_lib_top'
 fullfile(rig,'plant','furuta_rig_plant_lib.slx'),          'Rig Plant',                     'mdl_plant_rig'
 fullfile(rig,'hardware','furuta_esp32.slx'),               '',                              'mdl_esp32_top'
 fullfile(root,'Modeling_and_Linearization','Base_Model','models','furuta_electromechanical_base.slx'), '',              'mdl_phase1_base'
 fullfile(root,'Modeling_and_Linearization','Linearization_Stability','models','furuta_torque_linearization_plant.slx'), '', 'mdl_linearization_plant'
 fullfile(root,'Modeling_and_Linearization','Hybrid_Stateflow','models','furuta_hybrid_stateflow.slx'), '',              'mdl_hybrid_torque_top'
 fullfile(root,'Modeling_and_Linearization','Parameter-Estimation','Model','Hardware.slx'), '',                          'mdl_param_est_hardware'
 };
for k = 1:size(shots,1)
    try
        [~,m] = fileparts(shots{k,1});
        if ~bdIsLoaded(m), load_system(shots{k,1}); end
        p = m; if ~isempty(shots{k,2}), p = [m '/' shots{k,2}]; end
        print(['-s' p], '-dpng', '-r150', fullfile(F,[shots{k,3} '.png']));
        fprintf('   %s\n', shots{k,3});
    catch e
        fprintf('   skip %s: %s\n', shots{k,3}, e.message);
    end
end
% Stateflow charts (rig supervisor and torque-model supervisor)
charts = {'furuta_esp32','sf_rig_supervisor'; 'furuta_hybrid_stateflow','sf_torque_supervisor'};
for k = 1:size(charts,1)
    try
        c = find_system(charts{k,1},'LookUnderMasks','all','FollowLinks','on','SFBlockType','Chart');
        print(['-s' c{1}], '-dpng', '-r170', fullfile(F,[charts{k,2} '.png']));
        fprintf('   %s (%s)\n', charts{k,2}, c{1});
    catch e
        fprintf('   skip %s: %s\n', charts{k,2}, e.message);
    end
end
% inside the controller: the subsystem holding the chart and the MATLAB functions
try
    s = find_system('furuta_esp32','LookUnderMasks','all','FollowLinks','on','BlockType','SubSystem');
    for k = 1:numel(s), fprintf('   subsystem: %s\n', s{k}); end
catch
end
bdclose all
end

%% ------------------------------------------------------------------ 2. CAD
function part_cad(root, ~, F, ~)
d = fullfile(root,'Simple_Simulation'); parts = {'Base','Arm','Pendulum'};
f = figure('Position',[100 100 1500 480]);
for k = 1:3
    subplot(1,3,k);
    g = fegeometry(fullfile(d,[parts{k} '.STEP']));
    pdegplot(g,'FaceAlpha',1); title([parts{k} '.STEP']); axis equal; view(30,20); grid on
    xlabel('x [mm]'); ylabel('y [mm]'); zlabel('z [mm]');
    lightangle(45,30); lighting gouraud
end
sgtitle('CAD parts (STEP) imported for the Simscape Multibody model');
savefig_(f, fullfile(F,'cad_parts.png'));
end

%% ------------------------------------------------------------------ 3. plant validation
function part_plant(~, rig, F, Dd)
T = readtable(fullfile(rig,'results','plant_validation_windows.csv'));
f = figure('Position',[100 100 1200 420]);
v = {'full','noDelay','noDB'}; lbl = {'full rig model','no 20 ms delay','no dead band'};
for a = 1:2
    subplot(1,2,a); hold on
    nm = {'th0','th1'};
    for k = 1:3
        x = sort(T.([nm{a} '_' v{k}])); x = x(isfinite(x));
        plot(x, (1:numel(x))/numel(x)*100, 'LineWidth', 1.4);
    end
    grid on; xlim([0 30]); xlabel(sprintf('max error over a 0.30 s window [deg]'));
    ylabel('windows below this error [%]');
    title(sprintf('\\theta_%d (RIG log vs model, %d windows)', a-1, height(T)));
    legend(lbl,'Location','southeast');
end
savefig_(f, fullfile(F,'plant_validation_cdf.png'));
S = table(); S.model = lbl';
for a = {'th0','th1'}
    for k = 1:3, x = T.([a{1} '_' v{k}]); S.([a{1} '_median'])(k) = median(x,'omitnan'); S.([a{1} '_p90'])(k) = prctile(x,90); end
end
writetable(S, fullfile(Dd,'plant_validation_summary.csv'));
% one example window: rig log vs equations
R = furuta_rig_params; P = R.plant;
logf = fullfile('C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid\releases', ...
    'Final version Hybrid Controllers HW','run_logs','l1_run_20261216_141550_g.log');
L = load_rig_log(logf); seg = L.seg{1};
i0 = seg(1) + 150; n = 50; idx = i0:i0+n-1;
th1u = unwrap(L.th1);
IC = [L.th0(i0), (L.th0(i0+1)-L.th0(i0-1))/0.02, L.th1(i0), (th1u(i0+1)-th1u(i0-1))/0.02];
u5 = kron(L.u(idx), [1;1]);
X = rig_ref_sim(u5, IC, P);
P2 = P; P2.delay = 1e-4; X2 = rig_ref_sim(u5, IC, P2);
tt = (0:size(X,1)-1)'*0.005; tl = (0:n-1)'*0.01;
f = figure('Position',[100 100 1100 700]);
subplot(3,1,1); plot(tl, rad2deg(L.th0(idx)),'k', tt, rad2deg(X(:,1)),'b--', tt, rad2deg(X2(:,1)),':r');
ylabel('\theta_0 [deg]'); grid on; legend('RIG log','model (fitted)','model without delay','Location','best');
title('Open-loop replay of a swing-up window: same logged voltage into the model');
off = th1u(i0) - L.th1(i0);
subplot(3,1,2); plot(tl, rad2deg(th1u(idx)),'k', tt, rad2deg(unwrap(X(:,3))+off),'b--', tt, rad2deg(unwrap(X2(:,3))+off),':r');
ylabel('\theta_1 [deg]'); grid on
subplot(3,1,3); stairs(tl, L.u(idx),'k'); ylabel('u [V]'); xlabel('time [s]'); grid on
savefig_(f, fullfile(F,'plant_validation_window.png'));
end

%% ------------------------------------------------------------------ 4. stability of the rig model
function [A,B] = rig_lin(P)
A = [0 1 0 0; 0 -P.a 0 0; 0 0 0 1; 0 -P.Kp*P.a P.w0sq -P.bp];
B = [0; P.Bu; 0; P.Kp*P.Bu];
end
function part_stability(~, ~, F, Dd)
R = furuta_rig_params; P = R.plant;
[A,B] = rig_lin(P);
Adown = A; Adown(4,3) = -P.w0sq; Bdown = B; Bdown(4) = -B(4); Adown(4,2) = P.Kp*P.a;
pu = eig(A); pd = eig(Adown);
Cenc = [1 0 0 0; 0 0 1 0];
S = table({'upright';'hanging'}, {num2str(pu.',4); num2str(pd.',4)}, ...
    [rank(ctrb(A,B)); rank(ctrb(Adown,Bdown))], [rank(obsv(A,Cenc)); rank(obsv(Adown,Cenc))], ...
    'VariableNames',{'equilibrium','poles','ctrb_rank','obsv_rank_encoders'});
writetable(S, fullfile(Dd,'rig_model_stability.csv')); disp(S)
f = figure('Position',[100 100 1100 420]);
subplot(1,2,1); hold on
plot(real(pu),imag(pu),'rx','MarkerSize',11,'LineWidth',2); plot(real(pd),imag(pd),'bo','MarkerSize',9,'LineWidth',1.5);
xline(0,'k:'); grid on; xlabel('Re [1/s]'); ylabel('Im [1/s]');
legend('upright','hanging','Location','best'); title('Open-loop poles of the fitted rig model (linear, above the dead band)');
% nonlinear free response, u = 0
subplot(1,2,2); N = 400; u = zeros(N,1);
Xd = rig_ref_sim(u, [0 0 pi-deg2rad(15) 0], P);
Xu = rig_ref_sim(u, [0 0 deg2rad(2) 0], P);
t = (0:N)'*0.005;
yyaxis left; plot(t, rad2deg(wrapToPi(Xd(:,3)-pi)),'b'); ylabel('hanging: \theta_1 - 180 [deg]');
yyaxis right; plot(t, rad2deg(unwrap(Xu(:,3))),'r'); ylabel('upright: \theta_1 [deg]');
xlabel('time [s]'); grid on; title('SIMULATION, u = 0: hanging oscillates, upright falls');
savefig_(f, fullfile(F,'rig_open_loop_stability.png'));
end

%% ------------------------------------------------------------------ 5. design: closed-loop poles and margins
function part_design(~, ~, F, Dd)
R = furuta_rig_params; P = R.plant; C = R.ctrl;
[A,B] = rig_lin(P);
Aa = [A zeros(4,1); 1 0 0 0 0]; Ba = [B; 0];
p = C.pid;
G = {'LQR v2', [C.K_LQR C.KI_LQR]; 'PP v2', [C.K_PP C.KI_PP]; 'PID', [p.KP_ARM p.KD_ARM p.KP_PEN p.KD_PEN p.KI_ARM]; ...
     'LQR v1 (main.c)', [-1.5 -1.2 22.0 2.2 0]; 'PP v1 (main.c)', [-1.414 -1.201 26.334 2.408 0]};
rows = {}; f = figure('Position',[100 100 1200 460]);
subplot(1,2,1); hold on; mk = {'o','s','d','x','+'};
for k = 1:size(G,1)
    K = G{k,2}; pc = eig(Aa - Ba*K);
    plot(real(pc), imag(pc), mk{k}, 'MarkerSize',8,'LineWidth',1.5,'DisplayName',G{k,1});
    Lss = ss(Aa, Ba, K, 0);                                 % loop broken at the plant input
    m0 = allmargin(Lss);
    Ld = Lss; Ld.InputDelay = P.delay;                      % with the 20 ms delay
    m1 = allmargin(Ld);
    [gm0,pm0] = firstmargins(m0); [gm1,pm1] = firstmargins(m1);
    rows(end+1,:) = {G{k,1}, mat2str(K,4), strjoin(compose('%.2f%+.2fi',[real(pc) imag(pc)]),', '), ...
        lowermargin(m0), gm0, pm0, lowermargin(m1), gm1, pm1, m1.DelayMargin(1)}; %#ok<AGROW>
end
xline(0,'k:','HandleVisibility','off'); grid on; xlabel('Re [1/s]'); ylabel('Im [1/s]'); legend('Location','best');
title('Closed-loop poles on the rig model (5 states incl. \int\theta_0)');
xlim([-90 5]);
subplot(1,2,2); hold on
w = logspace(-1,3,400);
for k = 1:3
    Lss = ss(Aa, Ba, G{k,2}, 0); Lss.InputDelay = P.delay;
    [mg,ph] = bode(Lss, w); semilogx(w, 20*log10(squeeze(mg)), 'Color', col(k), 'DisplayName', G{k,1});
end
set(gca,'XScale','log'); yline(0,'k:','HandleVisibility','off'); grid on; xlabel('\omega [rad/s]'); ylabel('|L(j\omega)| [dB]');
legend('Location','best'); title('Loop gain at the plant input (with 20 ms delay)');
savefig_(f, fullfile(F,'design_poles_margins.png'));
T = cell2table(rows,'VariableNames',{'controller','gain','closed_loop_poles','GMlow_dB','GMup_dB','PM_deg','GMlow_dB_delay','GMup_dB_delay','PM_deg_delay','extra_delay_margin_s'});
writetable(T, fullfile(Dd,'design_poles_margins.csv')); disp(T(:,[1 4:10]))
end
function [gm,pm] = firstmargins(m)
% gm = upper gain margin [dB] (gain increase before instability); the lower margin of this
% open-loop-unstable loop is reported in the text. pm = smallest phase margin [deg].
g = m.GainMargin(:); g = g(isfinite(g) & g > 1);
if isempty(g), gm = Inf; else, gm = 20*log10(min(g)); end
p = m.PhaseMargin(:); p = p(isfinite(p));
if isempty(p), pm = Inf; else, pm = min(abs(p)); end
end
function gl = lowermargin(m)
g = m.GainMargin(:); g = g(isfinite(g) & g > 0 & g < 1);
if isempty(g), gl = -Inf; else, gl = 20*log10(max(g)); end
end

%% ------------------------------------------------------------------ 6. simulations
function part_sim(root, ~, F, Dd)
out = fullfile(root,'Report','data','sim'); if ~exist(out,'dir'), mkdir(out); end
for m = 1:3
    S = run_simple_sim(m, struct('tEnd',31)); %#ok<NASGU>
    save(fullfile(out, sprintf('sim_%s_nominal.mat', cname(m))), 'S');
    S = run_simple_sim(m, struct('tEnd',31,'pushes',[18 20 0.05; 24 40 0.05])); %#ok<NASGU>
    save(fullfile(out, sprintf('sim_%s_push.mat', cname(m))), 'S');
end
plot_sim(root, F);
end

function plot_sim(root, F)
out = fullfile(root,'Report','data','sim');
f = figure('Position',[100 100 1200 850]);
for m = 1:3
    s = load(fullfile(out, sprintf('sim_%s_nominal.mat', cname(m)))); S = s.S;
    subplot(4,1,1); hold on; plot(S.t, S.log(:,3), 'Color', col(m));
    subplot(4,1,2); hold on; plot(S.t, S.log(:,1), 'Color', col(m));
    subplot(4,1,3); hold on; plot(S.t, S.log(:,6), 'Color', col(m));
    subplot(4,1,4); hold on; plot(S.t, S.log(:,10) + 0.08*(m-2), 'Color', col(m));
end
subplot(4,1,1); ylabel('\theta_1 [deg]'); grid on; legend('LQR','PP','PID','Location','best');
title('SIMULATION: swing-up, capture and hold from hanging (go at 1 s)');
subplot(4,1,2); ylabel('\theta_0 [deg]'); grid on
subplot(4,1,3); ylabel('u [V]'); grid on
subplot(4,1,4); ylabel('state'); yticks(0:3); yticklabels({'IDLE','SWINGUP','STABILIZE','ESTOP'}); xlabel('time [s]'); grid on
savefig_(f, fullfile(F,'sim_three_controllers.png'));
% energy during swing-up
s = load(fullfile(out,'sim_LQR_nominal.mat')); S = s.S;
f = figure('Position',[100 100 1000 420]);
yyaxis left; plot(S.t, S.log(:,7)); ylabel('E (normalised, 0 = upright)'); ylim([-2.2 0.6])
yyaxis right; plot(S.t, S.log(:,3)); ylabel('\theta_1 [deg]');
xlim([0 8]); grid on; xlabel('time [s]'); title('SIMULATION: pendulum energy during the energy-based swing-up (LQR run)');
savefig_(f, fullfile(F,'sim_swingup_energy.png'));
% push responses
f = figure('Position',[100 100 1200 650]);
for m = 1:3
    s = load(fullfile(out, sprintf('sim_%s_push.mat', cname(m)))); S = s.S;
    subplot(3,1,1); hold on; plot(S.t, S.log(:,3), 'Color', col(m));
    subplot(3,1,2); hold on; plot(S.t, S.log(:,1), 'Color', col(m));
    subplot(3,1,3); hold on; plot(S.t, S.log(:,6), 'Color', col(m));
end
for k = 1:3, subplot(3,1,k); xlim([16 30]); grid on; xline([18 24],'k:'); end
subplot(3,1,1); ylabel('\theta_1 [deg]'); legend('LQR','PP','PID','Location','best');
title('SIMULATION: pendulum kicks of 1 rad/s (18 s) and 2 rad/s (24 s) during the hold');
subplot(3,1,2); ylabel('\theta_0 [deg]'); subplot(3,1,3); ylabel('u [V]'); xlabel('time [s]');
savefig_(f, fullfile(F,'sim_push.png'));
end

function part_robust(~, ~, ~, Dd)
R0 = furuta_rig_params; P0 = R0.plant;
var = {'nominal', P0; 'Bu -20%', vary(P0,'Bu',0.8); 'Bu +20%', vary(P0,'Bu',1.2); 'dead band 5.2 V', vary(P0,'Vd',5.2/5.7); ...
       'dead band 6.2 V', vary(P0,'Vd',6.2/5.7); 'w0^2 -10%', vary(P0,'w0sq',0.9); 'w0^2 +10%', vary(P0,'w0sq',1.1); ...
       'delay 10 ms', vary(P0,'delay',0.5); 'delay 30 ms', vary(P0,'delay',1.5)};
rows = {};
for m = 1:3
    for v = 1:size(var,1)
        S = run_simple_sim(m, struct('tEnd',31,'P',var{v,2}));
        r = run_metrics(S.t, S.log); r.tCatch = r.tCatch - 1;      % from Go (pressed at 1 s)
        rows(end+1,:) = {cname(m), var{v,1}, r.tCatch, r.holdTo, r.pendRms, r.armMean, r.armRms, r.nFall}; %#ok<AGROW>
        fprintf('   %s %s: catch %.2f hold %.1f rms %.2f falls %d\n', cname(m), var{v,1}, r.tCatch, r.holdTo, r.pendRms, r.nFall);
    end
end
T = cell2table(rows,'VariableNames',{'controller','variation','catch_s','held_s','pendRms_deg','armMean_deg','armRms_deg','falls'});
writetable(T, fullfile(Dd,'sim_robustness.csv'));
end
function P = vary(P, field, k)
% change one plant number and recompute what the Simscape plant derives from it
P.(field) = k*P.(field);
P.motor.J = P.motor.Kt/(P.motor.Ra*P.Bu);
P.motor.b = P.a*P.motor.J - P.motor.Kt^2/P.motor.Ra;
P.pend.J1 = P.pend.m*P.g*P.pend.l/P.w0sq;
P.pend.Icom = P.pend.J1 - P.pend.m*P.pend.l^2;
P.pend.rEff = P.Kp*P.g/P.w0sq;
assert(P.motor.b > 0 && P.pend.Icom > 0, 'invalid variation');
end

%% ------------------------------------------------------------------ 7. rig runs
function [t,L] = load_hw(file)
d = load(file); t = double(d.hwLogT(:)); L = double(d.hwLog);
if size(L,1) == 11 && size(L,2) ~= 11, L = L.'; end
st = L(:,10); k0 = find(st(1:end-1) == 0 & st(2:end) > 0, 1, 'last') + 1; if isempty(k0), k0 = 1; end  % files are cumulative: last Go = this run
k1 = k0; while k1 < numel(st) && st(k1+1) > 0, k1 = k1 + 1; end
t = t(k0:k1) - t(k0); L = L(k0:k1,:);
end
function runs = rig_runs(root)
h = fullfile(root,'Rig','results','hw_session');
runs = {'LQR (19 Dec)',  fullfile(h,'onefile_lqr_r1.mat'), 1;   % 1-3: final single-file program, same day, 60 s each
        'PP (19 Dec)',   fullfile(h,'onefile_pp_r1.mat'), 2;
        'PID (19 Dec)',  fullfile(h,'onefile_pid_r1.mat'), 3;
        'LQR r1',        fullfile(h,'sl_lqi_r1.mat'), 1;         % same gains, earlier Simulink builds
        'LQR v1',        fullfile(h,'sl_lqr_r2.mat'), 1;
        'PP v1',         fullfile(h,'sl_pp_r1.mat'), 2;
        'PP damped',     fullfile(h,'sl_pp2_r1.mat'), 2;
        'LQR r2',        fullfile(h,'sl_lqi_r2.mat'), 1;
        'PP r1',         fullfile(h,'sl_pp2b_r1.mat'), 2;
        'PID r1',        fullfile(h,'sl_pid_r2.mat'), 3};
end
function part_rig(root, ~, F, ~)
runs = rig_runs(root);
f = figure('Position',[100 100 1200 900]);
for k = 1:3
    [t,L] = load_hw(runs{k,2});
    subplot(3,1,k);
    yyaxis left; plot(t, L(:,3),'Color',col(k)); hold on; plot(t, L(:,1),'-','Color',[0.4 0.4 0.4]); ylabel('angle [deg]'); ylim([-200 200])
    yyaxis right; plot(t, L(:,10),'k','LineWidth',1.6); ylim([-0.2 3.2]); yticks(0:3); yticklabels({'IDLE','SWING','STAB','ESTOP'});
    grid on; title(sprintf('RIG (Simulink build on the ESP32): %s', runs{k,1})); legend('\theta_1','\theta_0','state','Location','southeast');
end
xlabel('time after go [s]');
savefig_(f, fullfile(F,'rig_three_controllers.png'));
% hold zoom of the three best runs
f = figure('Position',[100 100 1200 800]);
for k = 1:3
    [t,L] = load_hw(runs{k,2}); st = L(:,10); kc = find(st == 2, 1);
    w = t >= t(kc) + 2 & t <= t(kc) + 12 & st == 2;
    subplot(3,3,k);   plot(t(w), L(w,3), 'Color', col(k)); grid on; title([runs{k,1} ': \theta_1 [deg]']);
    subplot(3,3,3+k); plot(t(w), L(w,1), 'Color', col(k)); grid on; title('\theta_0 [deg]');
    subplot(3,3,6+k); plot(t(w), L(w,6), 'Color', col(k)); grid on; title('u [V]'); xlabel('time [s]');
end
sgtitle('RIG: 10 s of the hold (2-12 s after capture)');
savefig_(f, fullfile(F,'rig_hold_zoom.png'));
% failed damped PP: chatter at capture
[t,L] = load_hw(runs{7,2}); kc = find(L(:,10) == 2, 1); w = t >= t(kc)-0.3 & t <= t(kc) + 0.8;
f = figure('Position',[100 100 1000 520]);
subplot(2,1,1); plot(t(w)-t(kc), L(w,3), t(w)-t(kc), L(w,1)); grid on; ylabel('deg'); legend('\theta_1','\theta_0');
title('RIG: PP "damped" candidate (K_3 = 32.3) loses the catch: saturated \pm12 V chatter');
subplot(2,1,2); stairs(t(w)-t(kc), L(w,6)); grid on; ylabel('u [V]'); xlabel('time after capture [s]');
savefig_(f, fullfile(F,'rig_pp_damped_failure.png'));
% LQR v1 vs v2 hold
f = figure('Position',[100 100 1100 420]); hold on
for k = [5 8]
    [t,L] = load_hw(runs{k,2}); st = L(:,10);
    kc = find(st(1:end-1) ~= 2 & st(2:end) == 2, 1, 'last') + 1;   % last capture of this run
    w = t >= t(kc) + 1 & t <= t(kc) + 21 & L(:,10) == 2;
    plot(t(w)-t(kc), L(w,1), 'DisplayName', [runs{k,1} ': \theta_0']);
end
grid on; xlabel('time after capture [s]'); ylabel('\theta_0 [deg]'); legend('Location','best');
title('RIG: arm angle during the hold, LQR v1 (no integral) vs LQR v2 (with arm integral)');
savefig_(f, fullfile(F,'rig_lqr_v1_v2.png'));
end

%% ------------------------------------------------------------------ metrics (same code for SIM and RIG)
function r = run_metrics(t, L)
st = L(:,10); r = struct('tCatch',NaN,'holdTo',NaN,'pendRms',NaN,'armMean',NaN,'armRms',NaN,'nFall',0, ...
    'rise',NaN,'peak',NaN,'tPeak',NaN,'overshoot',NaN,'settle',NaN,'iae',NaN,'ise',NaN,'itae',NaN, ...
    'uPeak',NaN,'uRms',NaN,'sat',NaN,'ss1',NaN,'ss0',NaN,'e0',NaN);
kc = find(st(1:end-1) ~= 2 & st(2:end) == 2) + 1;
r.nFall = sum(st(1:end-1) == 2 & st(2:end) == 1);
if isempty(kc), return, end
r.tCatch = t(kc(1));
% longest hold
best = 0;
for i = 1:numel(kc)
    j = kc(i); while j < numel(st) && st(j+1) == 2, j = j + 1; end
    if t(j) - t(kc(i)) > best, best = t(j) - t(kc(i)); b0 = kc(i); b1 = j; end
end
r.holdTo = best;
w = (b0:b1)'; w = w(t(w) >= t(b0) + 1);
if numel(w) > 10
    r.pendRms = sqrt(mean(L(w,3).^2)); r.armMean = mean(L(w,1)); r.armRms = sqrt(mean((L(w,1)-r.armMean).^2));
end
% capture transient of the longest hold, 5 s window
w = (b0:b1)'; w = w(t(w) <= t(b0) + 5); tt = t(w) - t(b0); e = L(w,3); e0 = e(1); r.e0 = e0;
er = deg2rad(e);
r.iae = trapz(tt, abs(er)); r.ise = trapz(tt, er.^2); r.itae = trapz(tt, tt.*abs(er));
i90 = find(abs(e) <= 0.1*abs(e0), 1); if ~isempty(i90), r.rise = tt(i90); end
zc = find(sign(e) ~= sign(e0), 1);
if ~isempty(zc)
    opp = e(zc:end); opp = opp(sign(opp) == -sign(e0));
    [pk, ip] = max(abs(e(zc:end)) .* (sign(e(zc:end)) == -sign(e0)));
    r.overshoot = 100*pk/abs(e0); r.peak = pk; r.tPeak = tt(zc-1+ip);
end
out = find(abs(e) > 2, 1, 'last'); if isempty(out), r.settle = 0; else, r.settle = tt(min(out+1,numel(tt))); end
u = L(w,6); r.uPeak = max(abs(u)); r.uRms = sqrt(mean(u.^2)); r.sat = 100*mean(abs(u) >= 11.9);
w2 = (b0:b1)'; w2 = w2(t(w2) >= t(b0) + 3 & t(w2) <= t(b0) + 13);
if ~isempty(w2), r.ss1 = mean(L(w2,3)); r.ss0 = mean(L(w2,1)); end
end

%% ------------------------------------------------------------------ 8. sim vs rig
function part_compare(root, ~, F, Dd)
out = fullfile(root,'Report','data','sim'); runs = rig_runs(root);
rows = {};
f = figure('Position',[100 100 1250 900]);
for m = 1:3
    s = load(fullfile(out, sprintf('sim_%s_nominal.mat', cname(m)))); S = s.S;
    rs = run_metrics(S.t, S.log); rs.tCatch = rs.tCatch - 1;       % from Go (pressed at 1 s)
    [t,L] = load_hw(runs{m,2}); rr = run_metrics(t, L);
    rows(end+1,:) = metric_row(['SIM ' cname(m)], rs); %#ok<AGROW>
    rows(end+1,:) = metric_row(['RIG ' runs{m,1}], rr); %#ok<AGROW>
    % overlay aligned at the capture of the longest hold
    [ts, Ls] = capt(S.t, S.log); [tr, Lr] = capt(t, L);
    g = sign(rs.e0)*sign(rr.e0); Lr(:,[1 3 6]) = g*Lr(:,[1 3 6]);   % same side: the system is symmetric
    subplot(3,3,m);   plot(ts, Ls(:,3), 'Color', col(m)); hold on; plot(tr, Lr(:,3), 'k'); grid on; xlim([-0.2 6]); ylim([-10 15]);
    title(sprintf('%s: \\theta_1 [deg]', cname(m))); if m == 1, legend('SIMULATION','RIG'); end
    subplot(3,3,3+m); plot(ts, Ls(:,1), 'Color', col(m)); hold on; plot(tr, Lr(:,1), 'k'); grid on; xlim([-1 6]); title('\theta_0 [deg]');
    subplot(3,3,6+m); plot(ts, Ls(:,6), 'Color', col(m)); hold on; plot(tr, Lr(:,6), 'k'); grid on; xlim([-1 6]); title('u [V]');
    xlabel('time from capture [s]');
end
sgtitle('Simulation vs experiment, aligned at the capture (same controller gains)');
savefig_(f, fullfile(F,'sim_vs_rig_capture.png'));
for k = [4 8 9 10 5 6]
    [t,L] = load_hw(runs{k,2}); rows(end+1,:) = metric_row(['RIG ' runs{k,1}], run_metrics(t, L)); %#ok<AGROW>
end
T = cell2table(rows,'VariableNames',{'run','catch_s','hold_s','theta1_capture_deg','rise90_s','overshoot_pct','peak_time_s', ...
    'settle_2deg_s','IAE_rad_s','ISE_rad2_s','ITAE_rad_s2','u_peak_V','u_rms_V','sat_pct','theta1_mean_deg','theta0_mean_deg', ...
    'pend_rms_deg','arm_mean_deg','arm_rms_deg','falls'});
writetable(T, fullfile(Dd,'metrics_sim_vs_rig.csv')); disp(T(:,[1 2 3 5 6 8 9 12 13 17 18 19]))
% hold spectrum: arm limit cycle
f = figure('Position',[100 100 1100 420]);
for m = 1:3
    s = load(fullfile(out, sprintf('sim_%s_nominal.mat', cname(m)))); S = s.S;
    [t,L] = load_hw(runs{m,2});
    subplot(1,3,m); [ps,fs] = holdpsd(S.t, S.log); [pr,fr] = holdpsd(t, L);
    semilogy(fs, ps, 'Color', col(m)); hold on; semilogy(fr, pr, 'k'); xlim([0 6]); grid on
    xlabel('frequency [Hz]'); title(sprintf('%s: \\theta_0 spectrum in the hold', cname(m)));
    if m == 1, ylabel('PSD [deg^2/Hz]'); legend('SIMULATION','RIG'); end
end
savefig_(f, fullfile(F,'sim_vs_rig_spectrum.png'));
end
function [tt, LL] = capt(t, L)
st = L(:,10); kc = find(st(1:end-1) ~= 2 & st(2:end) == 2) + 1;
best = 0; b0 = kc(1);
for i = 1:numel(kc), j = kc(i); while j < numel(st) && st(j+1) == 2, j = j + 1; end
    if t(j)-t(kc(i)) > best, best = t(j)-t(kc(i)); b0 = kc(i); end, end
w = t >= t(b0) - 1 & t <= t(b0) + 6; tt = t(w) - t(b0); LL = L(w,:);
end
function [p,f] = holdpsd(t, L)
st = L(:,10); kc = find(st == 2, 1); fs = 1/median(diff(t));
w = t >= t(kc) + 2 & st == 2; x = L(w,1); x = x - mean(x);
x = x(1:min(end, round(20*fs)));
n = round(4*fs); w = 0.5 - 0.5*cos(2*pi*(0:n-1)'/(n-1));   % Welch: Hann, 50 % overlap (no toolbox)
st0 = 1:round(n/2):numel(x)-n+1; P = zeros(n,1);
for k = st0, X = fft(x(k:k+n-1).*w); P = P + abs(X).^2; end
P = P/(numel(st0)*fs*sum(w.^2)); m = floor(n/2)+1;
p = P(1:m); p(2:end-1) = 2*p(2:end-1); f = (0:m-1)'*fs/n;
end
function c = metric_row(name, r)
c = {name, r.tCatch, r.holdTo, r.e0, r.rise, r.overshoot, r.tPeak, r.settle, r.iae, r.ise, r.itae, r.uPeak, r.uRms, r.sat, ...
     r.ss1, r.ss0, r.pendRms, r.armMean, r.armRms, r.nFall};
end

%% ------------------------------------------------------------------ 9. push: simulation metrics + the one rig push
function part_push(root, ~, F, Dd)
out = fullfile(root,'Report','data','sim'); rows = {};
for m = 1:3
    s = load(fullfile(out, sprintf('sim_%s_push.mat', cname(m)))); S = s.S;
    for p = [18 1; 24 2]'
        w = S.t >= p(1) & S.t <= p(1) + 5; tt = S.t(w) - p(1); e = S.log(w,3); a = S.log(w,1); u = S.log(w,6);
        fell = any(S.log(w,10) ~= 2);
        bad = abs(e) > 2;
        k = find(bad, 1, 'last'); rec = NaN; if ~fell, if isempty(k), rec = 0; else, rec = tt(min(k+1,end)); end, end
        rows(end+1,:) = {cname(m), p(2), max(abs(e)), max(abs(a)), rec, trapz(tt, abs(deg2rad(e))), max(abs(u)), fell, trapz(tt, deg2rad(e).^2), trapz(tt, tt.*abs(deg2rad(e))), sqrt(mean(u.^2)), 100*mean(abs(u) >= 11.9)}; %#ok<AGROW>
    end
end
T = cell2table(rows,'VariableNames',{'controller','kick_rad_s','max_theta1_deg','max_theta0_deg','recovery_s','IAE_5s_rad_s','u_peak_V','fell','ISE','ITAE','u_rms_V','sat_pct'});
writetable(T, fullfile(Dd,'sim_push_metrics.csv')); disp(T)
% the one rig push (ESP-IDF firmware, PID, 16 Dec, run P1b)
logf = fullfile('C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid\releases','Final version Hybrid Controllers HW', ...
    'push_tests','logs','run_20261216_152632_g.log');
L = load_rig_log(logf); cues = jsondecode(fileread([logf '.cues.json']));
disp(cues)
end
