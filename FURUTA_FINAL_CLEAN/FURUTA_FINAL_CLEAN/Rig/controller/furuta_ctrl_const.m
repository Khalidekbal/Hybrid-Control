function C = furuta_ctrl_const
%FURUTA_CTRL_CONST  Controller constants as a compile-time constant struct.
% In generated code (Stateflow / MATLAB Function / ESP32) the struct is folded in at build time
% from furuta_rig_params (one source of numbers, no copy).
%#codegen
C = coder.const(@feval,'furuta_ctrl_params_host');
end
