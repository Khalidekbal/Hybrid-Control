%HW_PARAMS  Workspace values for furuta_esp32.slx (run by its InitFcn; existing values are kept
% so Monitor & Tune changes survive a re-run).
%   hwArmCal / hwPenCal : +1/-1 so the Arduino Encoder block counts equal main.c's raw counts
%                         (set from the motor-OFF check, hw_sign_check.m; see MATLAB_LOG.md)
%   hwRun  : 0 = IDLE/stop ('s'), 0 -> 1 = 'g'
%   hwMode : 1 LQR, 2 PP, 3 PID
%   hwZero : change it (e.g. +1) = 'z' (zero encoders: arm centered by hand, pendulum hanging still)
r = fileparts(fileparts(mfilename('fullpath'))); addpath(r); rig_startup;
if ~exist('hwArmCal','var'), hwArmCal = +1; end   % TO BE CONFIRMED by hw_sign_check (motor OFF)
if ~exist('hwPenCal','var'), hwPenCal = +1; end   % TO BE CONFIRMED by hw_sign_check (motor OFF)
if ~exist('hwRun','var'),  hwRun  = 0; end
if ~exist('hwMode','var'), hwMode = 3; end
if ~exist('hwZero','var'), hwZero = 0; end
