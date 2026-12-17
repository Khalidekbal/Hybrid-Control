function D = design_pp(polesS)
%DESIGN_PP  Discrete pole placement with an arm-integral state (controller key 2, "PP") for the rig.
%   Same model as design_lqr (linear, above the dead band, delay removed by the predictor):
%     x = [th0 dth0 th1 dth1 xi],  xi = integral of th0
%     ddth0 = -a*dth0 + Bu*u
%     ddth1 = w0sq*th1 - bp*dth1 + Kp*ddth0
%   u = -(K(1:4)*x + Ki*xi), same sign convention as main.c.
%   D = design_pp(polesS)   5 continuous-time poles (1/s), mapped to z = exp(s*Ts), placed with place()
%   D = design_pp()         prints the poles of the main.c PP gains (no integral) and returns them
R = furuta_rig_params; P = R.plant; C = R.ctrl; Ts = C.Ts;
A = [0 1 0 0;
     0 -P.a 0 0;
     0 0 0 1;
     0 -P.Kp*P.a P.w0sq -P.bp];
B = [0; P.Bu; 0; P.Kp*P.Bu];
sysd = c2d(ss(A,B,eye(4),0), Ts);
Ad = [sysd.A zeros(4,1); Ts*[1 0 0 0] 1];
Bd = [sysd.B; 0];
Kold = C.K_PP;
if isfield(C,'KI_PP') && C.KI_PP ~= 0
    Kold = [-1.414 -1.201 26.334 2.408];          % main.c PP (v1)
end
D.oldK = Kold;
D.oldPolesS = log(eig(sysd.A - sysd.B*Kold))/Ts;
D.oldZeta = -real(D.oldPolesS)./abs(D.oldPolesS);
if nargin < 1
    D.K = Kold; D.Ki = 0; D.polesS = D.oldPolesS;
else
    K = place(Ad, Bd, exp(polesS(:)*Ts));
    D.K = K(1:4); D.Ki = K(5); D.polesS = polesS(:);
end
D.zeta = -real(D.polesS)./abs(D.polesS);
if nargout == 0
    fprintf('old PP poles (s): %s\n', num2str(D.oldPolesS.',4));
    fprintf('old PP zeta: %s\n', num2str(D.oldZeta.',3));
    if nargin >= 1
        fprintf('new K = [%.3f %.3f %.3f %.3f], Ki = %.3f\n', D.K, D.Ki);
        fprintf('new poles (s): %s\n', num2str(D.polesS.',4));
    end
end
end
