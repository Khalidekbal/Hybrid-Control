function make_stability_figures
%MAKE_STABILITY_FIGURES Figures and data for the stability sections of the report (6 and 7.2).
% Reads the two Model Linearizer sessions and simulates the two linearization models in memory.
% SIMULATION / calculation only. Nothing outside Report/figures and Report/data is written.
here = fileparts(mfilename('fullpath')); root = fileparts(here);
F = fullfile(here,'figures'); D = fullfile(here,'data');
LS = fullfile(root,'Modeling_and_Linearization','Linearization_Stability');
old = cd(fullfile(root,'Modeling_and_Linearization')); setup_project; cd(old);
work = tempname; mkdir(work); cd(work); back = onCleanup(@() cd(old));
[Au,Bu] = session(fullfile(LS,'results','Linearupright.mat'));
[Ad,Bd] = session(fullfile(LS,'results','Lineardownward.mat'));

% ranks and poles
C = [1 0 0 0;0 0 1 0]; rows = {}; disp('A,B upright'), disp(num2str([Au Bu],8)), disp('A,B hanging'), disp(num2str([Ad Bd],8))
hand_check(Au,Bu);
for q = {{'upright',Au,Bu},{'hanging',Ad,Bd}}
    A = q{1}{2}; B = q{1}{3}; e = eig(A); n = size(A,1);
    pbhC = min(arrayfun(@(x) rank([A-x*eye(n) B]),e)); pbhO = min(arrayfun(@(x) rank([A-x*eye(n);C]),e));
    rows(end+1,:) = {q{1}{1},strjoin(compose('%.3f%+.3fi',[real(e) imag(e)]).',' '),rank(ctrb(A,B)),rank(obsv(A,C)),rank(obsv(A,C(1,:))),rank(obsv(A,C(2,:))),pbhC,pbhO}; %#ok<AGROW>
end
T = cell2table(rows,'VariableNames',{'equilibrium','poles','ctrb','obsv_both','obsv_th0','obsv_th1','pbh_ctrb','pbh_obsv'}); disp(T)
writetable(T,fullfile(D,'cad_model_stability.csv'));

% Phase 2 voltage gains (report 7.2) on this plant
for q = {{'PP',[-0.166 -0.053 1.352 0.091]},{'LQR',[-27.50 -8.29 177.41 8.46]}}
    fprintf('Phase 2 %s on the corrected plant: %s\n',q{1}{1},mat2str(eig(Au-Bu*q{1}{2}).',4));
end

% nonlinear against linear
up = 'furuta_torque_linearization_plant'; dn = 'furuta_downward_linearization';
load_system(fullfile(LS,'models',[up '.slx'])); load_system(fullfile(LS,'models',[dn '.slx']));
f = newfig(1300,470); subplot(1,2,1); hold on; c = lines(3); st = [1 3 5];
for k = 1:3
    [t,d] = release(up,180+st(k),0.4); d = d-180; x = linear(Au,st(k),t); i = find(d>30,1); j = find(d>10,1);
    fprintf('upright %d deg: max error %.2f %% to 10 deg, %.2f %% to 30 deg\n',st(k),100*max(abs(x(1:j)-d(1:j)))/d(j),100*max(abs(x(1:i)-d(1:i)))/d(i));
    plot(t(1:i),d(1:i),'Color',c(k,:),'LineWidth',2,'DisplayName',sprintf('nonlinear, start %d°',st(k)));
    plot(t(1:i),x(1:i),'k--','LineWidth',1.2,'HandleVisibility',onoff(k==3),'DisplayName','linear model');
end
grid on; legend('Location','northwest'); xlabel('time [s]'); ylabel('angle from upright [deg]'); title('Upright: falls');
subplot(1,2,2); [t,d] = release(dn,5,3); x = linear(Ad,5,t); fprintf('hanging 5 deg: max error %.2f %% of 5 deg in 3 s\n',100*max(abs(x-d))/5);
plot(t,d,'Color',c(1,:),'LineWidth',2); hold on; plot(t,x,'k--','LineWidth',1.2); grid on; ylim([-7 7]); legend('nonlinear Simscape','linear model'); xlabel('time [s]'); ylabel('angle from hanging [deg]'); title('Hanging: swings and settles');
save_(f,fullfile(F,'cad_nonlinear_vs_linear.png'));

% open-loop poles
f = newfig(760,470); hold on; e = eig(Ad); plot(real(e),imag(e),'bo','MarkerSize',11,'LineWidth',2); e = eig(Au); plot(real(e),imag(e),'r^','MarkerSize',10,'LineWidth',2);
xline(0,'k'); xlim([-20 20]); ylim([-18 18]); grid on; legend('hanging','upright','Location','southeast'); xlabel('Re [1/s]'); ylabel('Im [1/s]'); title('Open-loop poles (SIMULATION, 4 states)');
save_(f,fullfile(F,'cad_open_loop_poles.png'));

% root locus and Bode, voltage -> theta1 upright (cancel the arm pole at 0)
G = minreal(zpk(ss(Au,Bu,[0 0 1 0],0)),1e-6,false); disp(G); Z = zpk(ss(Au,Bu,[1 0 0 0],0)); fprintf('zeros of voltage->theta0: %s\n',mat2str(Z.Z{1}.',5));
g = [0 logspace(-2,4,4000)]; f = newfig(1300,470); subplot(1,2,1); hold on; rl = rlocus(G,g).'; plot(real(rl),imag(rl),'b.','MarkerSize',4); rl = rlocus(-G,g).'; plot(real(rl),imag(rl),'.','Color',[.6 .6 .6],'MarkerSize',4);
pp = pole(G); zz = zero(G); plot(real(pp),imag(pp),'kx','MarkerSize',12,'LineWidth',2); plot(real(zz),imag(zz),'ko','MarkerSize',9,'LineWidth',2); xline(0,'k'); xlim([-40 40]); ylim([-60 60]); grid on; xlabel('Re [1/s]'); ylabel('Im [1/s]'); title('Root locus, u = -k\theta_1 (blue k > 0, grey k < 0)');
w = logspace(-1,4,800); [m,ph] = bode(G,w); subplot(2,2,2); semilogx(w,20*log10(squeeze(m)),'b','LineWidth',1.6); grid on; ylabel('magnitude [dB]'); title('Bode plot, voltage to \theta_1 (upright)'); subplot(2,2,4); semilogx(w,squeeze(ph),'b','LineWidth',1.6); grid on; ylabel('phase [deg]'); xlabel('\omega [rad/s]');
save_(f,fullfile(F,'cad_rlocus_bode.png'));

bdclose all     % mdl_linearization_plant.png is a hand-cropped picture: not made here
end

function [A,B] = session(file)
S = load(file); s = S.LinearAnalysisToolProject.Results(1).Data.Value;
at = @(n) find(endsWith(s.StateName,n)); o = [at('arm_joint.Rz.q') at('arm_joint.Rz.w') at('pendulum_joint.Rz.q') at('pendulum_joint.Rz.w') at('DC_Motor.i_L')];
f = setdiff(1:size(s.A,1),o); assert(numel(o)==5 && numel(f)==1);
w = o(2); k = (s.A(:,f)~=0).*s.A(:,w)/s.A(f,w); A = s.A; A(:,w) = A(:,w)+A(:,f); A(:,f) = 0;      % remove the 1 ms filter
r = A(w,:)/(1-k(w)); b = s.B(w)/(1-k(w)); A = A+k*r; B = s.B+k*b; A(w,:) = r; B(w) = b; A = A(o,o); B = B(o); A(abs(A)<1e-9) = 0; B(abs(B)<1e-4) = 0;
% neglect the armature inductance: 0 = A(5,:)*x + B(5)*V gives the current, which leaves 4 states
B = B(1:4)-A(1:4,5)*B(5)/A(5,5); A = A(1:4,1:4)-A(1:4,5)*A(5,1:4)/A(5,5);
end
function hand_check(A,B)
% entries of the voltage-input model from the equations: CAD masses and inertias of the STEP files
% (Linearization_Validation/results/cad_equations.json) and the motor constants of the DC Motor block
v = struct('Kt',0.166822589099729,'Ra',4.2,'J',0.00149,'lam',0.0081677);          % as typed in the model
v0 = 0.0001573772729280838; M1 = 4.5676185773979765e-05; N = 5.5093071661605235e-05; mgl = 0.04841357128210322*9.80665*0.016985768860952773;
Kt = v.Kt;
M0 = v0+v.J; D = M0*M1-N^2; be = v.lam+Kt^2/v.Ra;
H = [mgl*M0/D A(4,3);mgl*N/D A(2,3);-be*M1/D A(2,2);-be*N/D A(4,2);Kt*M1/(v.Ra*D) B(2);Kt*N/(v.Ra*D) B(4)];
fprintf('b_e = %.6g\nby hand / Simscape, difference %%:\n',be); fprintf('%.5f  %.5f  %.4f\n',[H 100*(H(:,1)./H(:,2)-1)].');
end
function [t,d] = release(m,deg,T)
set_param([m '/pendulum_joint'],'PositionTargetValue',num2str(deg));
s = sim(m,'StopTime',num2str(T),'SaveOutput','on','SaveFormat','Dataset','OutputSaveName','yout','ReturnWorkspaceOutputs','on','SimMechanicsOpenEditorOnUpdate','off','RelTol','1e-7');
q = s.yout{3}.Values; t = q.Time; d = rad2deg(q.Data(:));
end
function x = linear(A,deg,t), x = zeros(size(t)); for i = 1:numel(t), y = expm(A*t(i))*[0;0;deg;0]; x(i) = y(3); end, end
function s = onoff(b), if b, s = 'on'; else, s = 'off'; end, end
function f = newfig(w,h), f = figure('Visible','off','Position',[0 0 w h],'Color','w'); theme(f,'light'); end
function save_(f,n), set(findall(f,'Type','axes'),'FontSize',12); exportgraphics(f,n,'Resolution',170); close(f); end
