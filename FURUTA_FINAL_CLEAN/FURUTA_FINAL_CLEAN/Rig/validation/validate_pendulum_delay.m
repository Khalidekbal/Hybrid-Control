function D = validate_pendulum_delay(logdir, velIC)
%VALIDATE_PENDULUM_DELAY  Pendulum part of the rig model alone (RIG logs vs SIMULATION model).
% Same method as sim_test/fit_lag.py: near-upright segments (|th1| < 40 deg), 0.12 s windows that
% start from the logged pendulum state and are driven by the LOGGED arm acceleration
% (3rd-order 7-point Savitzky-Golay of th0) passed through a pure delay d.
%   a1 = w0sq*sin(th1) - bp*w1 - Tp*tanh(w1/0.05) + Kp*cos(th1)*a0(t-d)
% Prints the rms pendulum-angle error for d = 0..40 ms. The motor model is not involved.
if nargin < 1 || isempty(logdir)
    logdir = fullfile('C:\Senior 2\Hybrid-Control\esp coding\code_test_hybrid\releases', ...
        'Final version Hybrid Controllers HW','run_logs');
end
if nargin < 2, velIC = 'central'; end   % 'central' (no lag) or 'logged' (filtered dth1, as fit_lag.py)
P = furuta_rig_params().plant;
if iscell(logdir), f = cellfun(@dir, logdir); else, f = dir(fullfile(logdir,'*.log')); end
% Savitzky-Golay 2nd-derivative kernel, window 7, order 3, dt 0.01
x = (-3:3)'; V = x.^(0:3); G = pinv(V); k2 = 2*G(3,:)'/0.01^2;
segs = {};
for fi = 1:numel(f)
    L = load_rig_log(fullfile(f(fi).folder,f(fi).name));
    for s = 1:numel(L.seg)
        % runs of consecutive samples with |th1| < 40 deg (the logs run SWINGUP and STABILIZE
        % without gaps, so split them here)
        ii = L.seg{s}; ok = abs(rad2deg(L.th1(ii))) < 40;
        d = diff([0; ok; 0]); st = find(d == 1); en = find(d == -1) - 1;
        for r = 1:numel(st)
            i = ii(st(r):en(r));
            if numel(i) > 40
                a0 = conv(L.th0(i), flipud(k2), 'same');
                segs{end+1} = struct('th1',L.th1(i),'w1',L.dth1(i),'a0',a0,'th1u',unwrap(L.th1(i))); %#ok<AGROW>
            end
        end
    end
end
dl = 0:10:40; D = zeros(size(dl));
for di = 1:numel(dl)
    nd = round(dl(di)/10); e = [];
    for s = 1:numel(segs)
        S = segs{s}; n = numel(S.th1);
        a0d = [zeros(nd,1); S.a0(1:end-nd)];
        for i0 = 10:4:n-13
            % pendulum velocity at i0 by central difference (no filter lag)
            th1 = S.th1u(i0);
            if strcmp(velIC,'logged'), w1 = S.w1(i0); else, w1 = (S.th1u(i0+1)-S.th1u(i0-1))/0.02; end
            for k = 1:12
                tgt = a0d(i0+k-1);
                for j = 1:10
                    a1 = P.w0sq*sin(th1) - P.bp*w1 - P.Tp*tanh(w1/P.TpVel) + P.Kp*cos(th1)*tgt;
                    w1 = w1 + 1e-3*a1; th1 = th1 + 1e-3*w1;
                end
                e(end+1) = rad2deg(th1 - S.th1u(i0+k)); %#ok<AGROW>
            end
        end
    end
    D(di) = sqrt(mean(e.^2));
end
fprintf('\nPENDULUM-ONLY CHECK (RIG logs, logged arm motion as input), %d near-upright segments, velocity IC %s\n', numel(segs), velIC);
for di = 1:numel(dl), fprintf('  coupling delay %2d ms : rms th1 error %.3f deg over 0.12 s windows\n', dl(di), D(di)); end
[~,b] = min(D); fprintf('  best delay: %d ms (model uses %.0f ms)\n', dl(b), P.delay*1000);
end
