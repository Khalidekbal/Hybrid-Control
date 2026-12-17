function ok = furuta_go_ok(x, estop)
%FURUTA_GO_OK  Key 'g' accepted (main.c:805-811): E-stop not held and |th0| <= 70 deg.
%#codegen
C = furuta_ctrl_const;
ok = ~(estop > 0.5) && ~(abs(x(1)) > C.armSwingLimit);
end
