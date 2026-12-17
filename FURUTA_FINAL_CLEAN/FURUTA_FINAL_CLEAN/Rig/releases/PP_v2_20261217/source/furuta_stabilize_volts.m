function [u, xi] = furuta_stabilize_volts(x, hist, xi, mode, C)
%FURUTA_STABILIZE_VOLTS  main.c compute_stabilize_volts (lines 562-619), in this order:
%   1. 20 ms pendulum predictor (4 ticks) from the arm history
%   2. control law: mode 1 LQR, 2 pole placement, 3 PID (arm PID + pendulum PD)
%   3. dead-band compensation +/-5.2 V when |u| > 0.05 V
%   4. soft arm boundary at 70 deg (push back 4.5 V)
%   5. clamp +/-12 V
%   x = [th0 dth0 th1 dth1], hist = [th0 4 ticks ago, filtered dth0 4 ticks ago], xi = PID integral
%#codegen
if nargin < 5, C = furuta_ctrl_const; end
th0 = x(1); dth0 = x(2); th1 = x(3); dth1 = x(4);
if C.predSteps > 0
    T  = C.predSteps*C.Ts;
    dv = dth0 - hist(2);                      % arm velocity change not yet felt
    dx = th0 - hist(1) - hist(2)*T;           % arm displacement beyond constant speed
    g  = C.w0sq*sin(th1);
    c  = cos(th1);
    th1p  = th1 + dth1*T + 0.5*g*T*T + C.predKp*c*dx;
    dth1p = dth1 + g*T + C.predKp*c*dv;
    th1 = th1p; dth1 = dth1p;
end
if mode == 1
    % LQR v2 (design_lqr.m). With C.KI_LQR ~= 0 the LQR has an arm integral state, like the PID (same limit and
    % conditional integration), which removes the arm offset from a pendulum zero error.
    K = C.K_LQR;
    xin = min(max(xi + th0*C.Ts, -C.pid.intLimit), C.pid.intLimit);
    u = -(K(1)*th0 + K(2)*dth0 + K(3)*th1 + K(4)*dth1 + C.KI_LQR*xin);
    if C.KI_LQR ~= 0 && abs(u) + C.dbV < C.supplyV && abs(th0) < C.armSwingLimit
        xi = xin;
    end
elseif mode == 2
    % PP v2 (design_pp.m). With C.KI_PP ~= 0 the pole placement has an arm integral state (same
    % limit and conditional integration as the PID and LQR).
    K = C.K_PP;
    xin = min(max(xi + th0*C.Ts, -C.pid.intLimit), C.pid.intLimit);
    u = -(K(1)*th0 + K(2)*dth0 + K(3)*th1 + K(4)*dth1 + C.KI_PP*xin);
    if C.KI_PP ~= 0 && abs(u) + C.dbV < C.supplyV && abs(th0) < C.armSwingLimit
        xi = xin;
    end
else
    p = C.pid;
    xin = min(max(xi + th0*C.Ts, -p.intLimit), p.intLimit);
    u = -(p.KP_ARM*th0 + p.KD_ARM*dth0 + p.KP_PEN*th1 + p.KD_PEN*dth1 + p.KI_ARM*xin);
    % conditional integration: keep the new integral only if not saturated and not in the soft zone
    if abs(u) + C.dbV < C.supplyV && abs(th0) < C.armSwingLimit
        xi = xin;
    end
end
if abs(u) > C.dbMinV
    if u > 0, u = u + C.dbV; else, u = u - C.dbV; end
end
if th0 >= C.armSwingLimit && u > 0
    u = -C.bounceV;
elseif th0 <= -C.armSwingLimit && u < 0
    u = C.bounceV;
end
u = min(max(u, -C.supplyV), C.supplyV);
end
