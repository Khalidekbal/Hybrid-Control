function Z = furuta_sense_init
%FURUTA_SENSE_INIT  Boot state of furuta_sense_step (main.c: zeroEncoders(false) at boot).
%#codegen
Z.offA = 0; Z.offP = 0;
Z.prevTh0 = 0; Z.prevTh1Raw = 0; Z.d0 = 0; Z.d1 = 0;
Z.h0 = zeros(1,8); Z.hw = zeros(1,8); Z.hi = 1;
Z.estopCnt = 0;
end
