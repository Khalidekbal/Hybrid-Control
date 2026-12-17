function X = rig_ref_sim(u, IC, P, varargin)
%RIG_REF_SIM  Equation-level rig model, the same equations as sim_test/sim_rig.c (rig branch).
%   X = rig_ref_sim(u, IC, P)  u: commanded volts, one value per 5 ms tick (held for the tick)
%   IC = [th0 dth0 th1 dth1], P = furuta_rig_params().plant
%   X : (N+1) x 4 states [th0 dth0 th1 dth1] at the tick boundaries (row 1 = IC)
% Options: 'h' integration step (default 1e-4 s), 'Ts' tick (0.005), 'a0hist' initial arm
% acceleration history value (default 0).
% Used to check that the Simscape plant implements the fitted equations, and for fast
% windowed validation against the rig logs.
o = struct('h',1e-4,'Ts',0.005,'a0hist',0,'cfDelayed',false);
for k = 1:2:numel(varargin), o.(varargin{k}) = varargin{k+1}; end
h = o.h; nsub = round(o.Ts/h);
nd = round(P.delay/h);
hist = o.a0hist*ones(nd+1,1); hw = IC(2)*ones(nd+1,1); hi = 1;
th0 = IC(1); w0 = IC(2); th1 = IC(3); w1 = IC(4);
N = numel(u); X = zeros(N+1,4); X(1,:) = IC;
for n = 1:N
    un = min(max(u(n),-12),12);
    if abs(un) < 0.25, pwm = 0; else, pwm = round(un/12*255); end
    ua = 12*pwm/256;
    if abs(ua) > P.Vd, uz = ua - sign(ua)*P.Vd; else, uz = 0; end
    for k = 1:nsub
        s = sin(th1); c = cos(th1);
        a0 = P.Bu*uz - P.a*w0;
        hist(hi) = a0; hw(hi) = w0; j = hi - nd; if j < 1, j = j + nd + 1; end
        a0d = hist(j); w0c = w0; if o.cfDelayed, w0c = hw(j); end
        hi = hi + 1; if hi > nd + 1, hi = 1; end
        a1 = P.w0sq*s + s*c*w0c^2 - P.bp*w1 - P.Tp*tanh(w1/P.TpVel) + P.Kp*c*a0d;
        w0 = w0 + h*a0; w1 = w1 + h*a1;           % symplectic Euler, as sim_rig.c
        th0 = th0 + h*w0; th1 = th1 + h*w1;
    end
    X(n+1,:) = [th0 w0 th1 w1];
end
end
