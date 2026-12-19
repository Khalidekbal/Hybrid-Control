%MAKE_CLOSED_LOOP_FIGURES Closed-loop poles and gain/phase margins of the three final rig controllers.
% CALCULATION on the linear identified rig model (dead band taken as cancelled). Changes no project file.
%  A  simple continuous model, without and with a 20 ms delay at the plant input (report section 7.7)
%  B  the loop as programmed: 200 Hz, speed filter, 20 ms coupling delay, with and without the predictor
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here,'..','Rig','params'));
R = furuta_rig_params; P = R.plant; C = R.ctrl; C.velAlpha = R.velAlpha; p = C.pid; Ts = R.Ts;
names = {'LQR','Pole placement','PID'};
gains = [C.K_LQR C.KI_LQR; C.K_PP C.KI_PP; p.KP_ARM p.KD_ARM p.KP_PEN p.KD_PEN p.KI_ARM];
A = [0 1 0 0 0; 0 -P.a 0 0 0; 0 0 0 1 0; 0 -P.Kp*P.a P.w0sq -P.bp 0; 1 0 0 0 0];   % th0 dth0 th1 dth1 int(th0)
B = [0; P.Bu; 0; P.Kp*P.Bu; 0];
T = table(); loops = cell(1,3);
for k = 1:3
    K = gains(k,:);
    fprintf('%-15s continuous poles: %s\n',names{k},mat2str(eig(A-B*K).',4));
    L = ss(A,B,K,0); Ld = L; Ld.InputDelay = P.delay;
    T = [T; row(names{k},'A no delay',L); row(names{k},'A 20 ms delay',Ld)]; %#ok<AGROW>
    for pred = [0 1]
        Lz = loopAsProgrammed(K,P,C,Ts,pred);
        z = eig(Lz.A-Lz.B*Lz.C);
        s = log(z(abs(z)>0.2))/Ts; [~,o] = sort(-real(s)); s = s(o);
        fprintf('%-15s 200 Hz, predictor %d: max|z| = %.5f, slowest poles as s: %s\n',names{k},pred,max(abs(z)),mat2str(s(1:min(7,end)).',4));
        T = [T; row(names{k},sprintf('B 200 Hz, predictor %d',pred),Lz)]; %#ok<AGROW>
    end
    loops{k} = Lz;
end
disp(T); writetable(T,fullfile(here,'data','closed_loop_margins.csv'));

f = figure('Visible','off','Position',[0 0 1300 480],'Color','w'); theme(f,'light');
subplot(1,2,1); hold on; mk = {'bo','rs','kd'};
for k = 1:3, e = eig(A-B*gains(k,:)); plot(real(e),imag(e),mk{k},'MarkerSize',10,'LineWidth',1.8); end
xline(0,'k'); xlim([-70 5]); grid on; legend(names,'Location','northwest'); xlabel('Re [1/s]'); ylabel('Im [1/s]'); title('Closed-loop poles (continuous rig model)');
w = logspace(-1,log10(0.98*pi/Ts),1500); [m,ph] = bode(loops{3},w); m = 20*log10(squeeze(m)); ph = squeeze(ph); ph = ph-360*round((interp1(w,ph,20)+180)/360);
subplot(2,2,2); semilogx(w,m,'k','LineWidth',1.6); yline(0,'r:'); grid on; ylabel('|L| [dB]'); title('PID loop as programmed (with predictor): Bode plot');
subplot(2,2,4); semilogx(w,ph,'k','LineWidth',1.6); yline([-180 180],'r:'); grid on; ylabel('phase [deg]'); xlabel('\omega [rad/s]');
exportgraphics(f,fullfile(here,'figures','closed_loop_stability.png'),'Resolution',130);

function r = row(name,model,L)
m = allmargin(L);                                          % negative feedback
g = 20*log10(m.GainMargin(isfinite(m.GainMargin) & m.GainMargin>0));
up = min([g(g>0) Inf]); lo = max([g(g<0) -Inf]);
[~,i] = min(abs(m.PhaseMargin));
r = table(string(name),string(model),logical(m.Stable),lo,up,abs(m.PhaseMargin(i)),m.PMFrequency(i), ...
    'VariableNames',{'controller','model','stable','GM_down_dB','GM_up_dB','PM_deg','crossover_rad_s'});
end

function L = loopAsProgrammed(K,P,C,Ts,pred)
% Plant: the arm gets u now; the pendulum feels the arm acceleration 4 ticks (20 ms) later.
d = round(P.delay/Ts);
Ga = c2d(ss([0 1;0 -P.a],[0;P.Bu],[1 0],0),Ts);
Gp = c2d(ss([-P.a 0 0;0 0 1;-P.Kp*P.a P.w0sq -P.bp],[P.Bu;0;P.Kp*P.Bu],[0 1 0],0),Ts);
shift = ss(diag(ones(d-1,1),-1),[1;zeros(d-1,1)],[zeros(1,d-1) 1],0,Ts);
G = [Ga; Gp*shift];
% Controller: its linear state-space form is read off the code step by step
n = 4+2*d+1; M = zeros(n+1,n+2);
for j = 1:n+2, e = zeros(n+2,1); e(j) = 1; M(:,j) = step1(e(1:n),e(n+1:end),K,C,Ts,d,pred); end
H = ss(M(1:n,1:n),M(1:n,n+1:end),M(n+1,1:n),M(n+1,n+1:end),Ts);
L = minreal(ss(-H*G),1e-9,false);
end

function out = step1(x,y,K,C,Ts,d,pred)
% sense_step and stabilize_volts of furuta_esp32.slx, linearized at th1 = 0, no saturation
h0 = x(5:4+d); hw = x(5+d:4+2*d); a = C.velAlpha;
d0 = a*(y(1)-x(1))/Ts+(1-a)*x(3); d1 = a*(y(2)-x(2))/Ts+(1-a)*x(4); t1 = y(2); w1 = d1;
if pred
    T = d*Ts; t1 = y(2)+d1*T+0.5*C.w0sq*y(2)*T^2+C.predKp*(y(1)-h0(d)-hw(d)*T);
    w1 = d1+C.w0sq*y(2)*T+C.predKp*(d0-hw(d));
end
xi = x(end)+y(1)*Ts; u = -(K(1)*y(1)+K(2)*d0+K(3)*t1+K(4)*w1+K(5)*xi);
out = [y(1);y(2);d0;d1;y(1);h0(1:d-1);d0;hw(1:d-1);xi;u];
end
