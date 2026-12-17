function [y, Z] = furuta_sense_step(armCnt, penCnt, estopPin, zeroReq, Z, C)
%FURUTA_SENSE_STEP  One 5 ms tick of main.c:744-775 (encoders -> angles, velocities, arm history,
% debounced E-stop). Pure function: the caller keeps Z.
%   armCnt, penCnt : raw quadrature counts in the ESP-IDF decoding direction (before the sign)
%   estopPin       : 1 = pin HIGH = stop request
%   zeroReq        : 1 = key 'z' this tick (zero both encoders after this tick, main.c zeroEncoders)
%   y = [th0 dth0 th1 dth1 th0_4 w0_4 estopActive E]
%     th0_4, w0_4 : arm angle and filtered arm speed STAB_PRED_STEPS ticks ago (predictor input)
%     E = 0.5*dth1^2/w0sq + cos(th1) - 1 (0 = upright at rest, -2 = hanging)
%   Z = furuta_sense_init() at boot.
%#codegen
if nargin < 6, C = furuta_ctrl_const; end
aCnt = (armCnt - Z.offA)*C.armSign;
pCnt = (penCnt - Z.offP)*C.penSign;
th0    = aCnt/C.armCPR*(2*pi);
th1Raw = pCnt/C.penCPR*(2*pi);
th1    = wrap_pi(th1Raw - pi);            % zeroed hanging: th1 = 0 upright, +/-pi hanging
d0r = (th0 - Z.prevTh0)/C.Ts;
d1r = (th1Raw - Z.prevTh1Raw)/C.Ts;
a = C.velAlpha;
Z.d0 = a*d0r + (1 - a)*Z.d0;
Z.d1 = a*d1r + (1 - a)*Z.d1;
Z.prevTh0 = th0;  Z.prevTh1Raw = th1Raw;
% arm history ring buffer (ARM_HIST_N = 8); Z.hi = next write position (1-based)
Z.h0(Z.hi) = th0;  Z.hw(Z.hi) = Z.d0;
Z.hi = mod(Z.hi, C.histN) + 1;
j = Z.hi - 1 - C.predSteps;
while j < 1, j = j + C.histN; end
% debounced E-stop (main.c:769-775)
if estopPin > 0.5
    if Z.estopCnt < 1000, Z.estopCnt = Z.estopCnt + 1; end
else
    Z.estopCnt = 0;
end
estopActive = double(Z.estopCnt >= C.estopTicks);
E = 0.5*Z.d1^2/C.w0sq + cos(th1) - 1;
y = [th0, Z.d0, th1, Z.d1, Z.h0(j), Z.hw(j), estopActive, E];
if zeroReq > 0.5     % main.c zeroEncoders: counts, prev angles, filters (history is kept)
    Z.offA = armCnt;  Z.offP = penCnt;
    Z.prevTh0 = 0;  Z.prevTh1Raw = 0;  Z.d0 = 0;  Z.d1 = 0;
end
end

function a = wrap_pi(a)
while a > pi,  a = a - 2*pi; end
while a < -pi, a = a + 2*pi; end
end
