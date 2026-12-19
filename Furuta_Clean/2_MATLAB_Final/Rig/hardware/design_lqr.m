function D = design_lqr(Q, Rw)
%DESIGN_LQR  Discrete LQR with an arm-integral state (controller key 1, "LQR") for the rig, from the fitted rig model.
%   Model (linear, above the dead band; the controller adds the dead-band volts itself and its
%   20 ms predictor removes the coupling delay, so neither is in the design model):
%     x = [th0 dth0 th1 dth1 xi],  xi = integral of th0
%     ddth0 = -a*dth0 + Bu*u
%     ddth1 = w0sq*th1 - bp*dth1 + Kp*ddth0
%   Same sign convention as main.c: u = -(K(1:4)*x + K(5)*xi).
%   D = design_lqr()          LQR v2 weights -> K = [-1.823 -1.396 33.038 3.154], Ki = -0.586
%   D = design_lqr(Q, Rw)     Q 5x5 (or 1x5 diagonal), Rw scalar (per V^2)
R = furuta_rig_params; P = R.plant; C = R.ctrl; Ts = C.Ts;
A = [0 1 0 0;
     0 -P.a 0 0;
     0 0 0 1;
     0 -P.Kp*P.a P.w0sq -P.bp];
B = [0; P.Bu; 0; P.Kp*P.Bu];
sysd = c2d(ss(A,B,eye(4),0), Ts);
Ad = [sysd.A zeros(4,1); Ts*[1 0 0 0] 1];
Bd = [sysd.B; 0];
if nargin < 1 || isempty(Q), Q = [2.887 0.8 0 0 0.5]; end  % th0 dth0 th1 dth1 xi (LQR v2, rig-tested)
if nargin < 2 || isempty(Rw), Rw = 1; end
if isvector(Q), Q = diag(Q); end
[K,~,ev] = dlqr(Ad, Bd, Q, Rw);
D.K = K(1:4); D.Ki = K(5); D.Q = Q; D.R = Rw;
D.polesZ = ev; D.polesS = log(ev)/Ts;
% main.c LQR (no integral) on the same model, for comparison
Kold = [-1.5 -1.2 22.0 2.2];                    % main.c LQR (v1), for comparison
D.oldPolesS = log(eig(sysd.A - sysd.B*Kold))/Ts;
D.wn = abs(D.polesS); D.zeta = -real(D.polesS)./abs(D.polesS);
D.oldWn = abs(D.oldPolesS); D.oldZeta = -real(D.oldPolesS)./abs(D.oldPolesS);
% static arm offset per 1 deg pendulum zero error (old: K3/|K1|; with integral: 0)
D.oldOffsetPerDeg = Kold(3)/abs(Kold(1));
if nargout == 0
    fprintf('K  = [%.3f %.3f %.3f %.3f], Ki = %.3f\n', D.K, D.Ki);
    fprintf('new poles (s): '); fprintf('%s ', num2str(D.polesS.',3)); fprintf('\n');
    fprintf('new zeta: %s\n', num2str(D.zeta.',3));
    fprintf('old poles (s): '); fprintf('%s ', num2str(D.oldPolesS.',3)); fprintf('\n');
    fprintf('old zeta: %s\n', num2str(D.oldZeta.',3));
end
end
