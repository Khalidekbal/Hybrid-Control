function a = furuta_arm_hard_limit
%FURUTA_ARM_HARD_LIMIT  ARM_HARD_LIMIT 85 deg: motor cutoff -> ESTOP (main.c:895-902). Never loosen.
%#codegen
C = furuta_ctrl_const; a = C.armHardLimit;
end
