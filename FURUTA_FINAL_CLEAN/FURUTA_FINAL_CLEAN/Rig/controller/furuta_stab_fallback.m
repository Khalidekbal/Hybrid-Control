function f = furuta_stab_fallback(x)
%FURUTA_STAB_FALLBACK  STABILIZE -> SWINGUP (main.c:1023-1024): |th1| > 35 deg or |th0| > 50 deg.
% The 50 deg arm fallback is a safety limit: never loosen.
%#codegen
C = furuta_ctrl_const;
f = abs(x(3)) > C.fallbackAngle || abs(x(1)) > C.stabArmFallback;
end
