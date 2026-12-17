function out = furuta_loop_sim(P, opt)
%FURUTA_LOOP_SIM  Closed loop in plain MATLAB: rig equations (sim_rig.c) + the controller functions
% with a main.c-style supervisor (IDLE/SWINGUP/STABILIZE/ESTOP). Used to check the MATLAB port of
% main.c against sim_rig.c (which compiles the real main.c), and as the reference for the
% Stateflow chart. SIMULATION ONLY.
%   opt.tEnd (s), opt.tGo (time of key 'g', s), opt.mode (1/2/3), opt.h (plant step),
%   opt.cfDelayed (false = sim_rig.c centrifugal term), opt.IC = [th0 dth0 th1 dth1]
%   out.t, out.X (true states per tick), out.u, out.st (0 IDLE 1 SWINGUP 2 STABILIZE 3 ESTOP),
%   out.y (sensed [th0 dth0 th1 dth1 ...]), out.ref, out.E
d = struct('tEnd',30,'tGo',1,'mode',1,'h',5e-6,'cfDelayed',false,'IC',[0 0 pi 0],'pushes',zeros(0,2));
if nargin < 2, opt = struct; end
fn = fieldnames(d); for k = 1:numel(fn), if ~isfield(opt,fn{k}), opt.(fn{k}) = d.(fn{k}); end, end
C = furuta_ctrl_params_host;
Ts = C.Ts; N = round(opt.tEnd/Ts);
h = opt.h; nsub = round(Ts/h); nd = round(P.delay/h);
hist = zeros(nd+1,1); hw = opt.IC(2)*ones(nd+1,1); hi = 1;
th0 = opt.IC(1); w0 = opt.IC(2); th1 = opt.IC(3); w1 = opt.IC(4);
Z = furuta_sense_init; S = [-2 0 pi 1 0 0 0 1]; xi = 0; st = 0; u = 0; ref = 0; refRaw = 0;
out.t = (0:N-1)'*Ts; out.X = zeros(N,4); out.u = zeros(N,1); out.st = zeros(N,1);
out.y = zeros(N,8); out.ref = zeros(N,1); out.refRaw = zeros(N,1); out.pump = zeros(N,1);
kGo = round(opt.tGo/Ts);
for n = 1:N
    % encoders (sim_rig.c: floor(x + 0.5))
    armCnt = floor(th0/(2*pi)*C.armCPR + 0.5);
    penCnt = floor(-(th1 - pi)/(2*pi)*C.penCPR + 0.5);
    [y, Z] = furuta_sense_step(armCnt, penCnt, 0, 0, Z, C);
    x = y(1:4); estop = y(7) > 0.5;
    go = (n-1 == kGo);
    if go && ~estop && abs(x(1)) <= C.armSwingLimit
        S = furuta_swingup_start(S); xi = 0;
        if abs(x(3)) < C.captureAngle, st = 2; else, st = 1; end
    end
    if estop && (st == 1 || st == 2), st = 3;
    elseif (st == 1 || st == 2) && abs(x(1)) > C.armHardLimit, st = 3; end
    switch st
        case {0, 3}
            u = 0;
        case 1
            if furuta_capture_ready(x, C)
                xi = 0; st = 2;
                [u, xi] = furuta_stabilize_volts(x, y(5:6), xi, opt.mode, C);
            else
                [u, S, ref, refRaw] = furuta_swingup_volts(x, S, C);
            end
        case 2
            if abs(x(3)) > C.fallbackAngle || abs(x(1)) > C.stabArmFallback
                st = 1;
                [u, S, ref, refRaw] = furuta_swingup_volts(x, S, C);
            else
                [u, xi] = furuta_stabilize_volts(x, y(5:6), xi, opt.mode, C);
            end
    end
    u = min(max(u,-12),12);
    out.X(n,:) = [th0 w0 th1 w1]; out.u(n) = u; out.st(n) = st; out.y(n,:) = y;
    out.ref(n) = ref; out.refRaw(n) = refRaw; out.pump(n) = S(8);
    % plant over one tick (setMotorVolts -> PWM -> dead band)
    if abs(u) < 0.25, pwm = 0; else, pwm = round(u/12*255); end
    ua = 12*pwm/256;
    if abs(ua) > P.Vd, uz = ua - sign(ua)*P.Vd; else, uz = 0; end
    tp = 0; if ~isempty(opt.pushes), kp = abs(out.t(n) - opt.pushes(:,1)) < Ts/2; if any(kp), tp = opt.pushes(kp,2); end, end
    for k = 1:nsub
        s = sin(th1); c = cos(th1);
        a0 = P.Bu*uz - P.a*w0;
        hist(hi) = a0; hw(hi) = w0; j = hi - nd; if j < 1, j = j + nd + 1; end
        a0d = hist(j); w0c = w0; if opt.cfDelayed, w0c = hw(j); end
        hi = hi + 1; if hi > nd + 1, hi = 1; end
        a1 = P.w0sq*s + s*c*w0c^2 - P.bp*w1 - P.Tp*tanh(w1/P.TpVel) + P.Kp*c*a0d + tp;
        w0 = w0 + h*a0; w1 = w1 + h*a1; th0 = th0 + h*w0; th1 = th1 + h*w1;
    end
end
end
