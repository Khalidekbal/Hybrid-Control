function ok = furuta_capture_ready(x, C)
%FURUTA_CAPTURE_READY  main.c capture_ready (lines 355-362): SWINGUP -> STABILIZE when all hold:
% |th1| < 12 deg, |th1 + dth1/w0| < 0.25, |th0| < 25 deg, |dth0| < 8 rad/s, 0.01 < E < 0.045.
%#codegen
if nargin < 2, C = furuta_ctrl_const; end
E = 0.5*x(4)^2/C.w0sq + cos(x(3)) - 1;
ok = abs(x(3)) < C.captureAngle && abs(x(3) + x(4)/sqrt(C.w0sq)) < C.captureZ && ...
     abs(x(1)) < C.captureArm && abs(x(2)) < C.captureArmVel && ...
     E > C.captureEmin && E < C.captureEmax;
end
