function RigP = rig_plant_setup(R, IC)
%RIG_PLANT_SETUP  Put RigP and RigIC in the base workspace for the "Rig Plant" block.
%   RigP = rig_plant_setup(R, IC)   R = furuta_rig_params, IC = [th0 dth0 th1 dth1] (rig convention)
if nargin < 1 || isempty(R), R = furuta_rig_params; end
if nargin < 2 || isempty(IC), IC = [0 0 pi 0]; end   % arm centered, pendulum hanging still
RigP = R.plant;

% Joint mapping of the CAD pendulum joint (found with probe_rig_plant.m, see MATLAB_LOG.md):
%   th1 = s1*(q - q1up)   (th1 = 0 upright, +th1 = the direction the rig calls positive)
RigP.q1up = pi;     % q at which the rod points up (q = 0: rod hanging in the CAD pose)
RigP.s1   = +1;     % sign so that ddth1 = +Kp*cos(th1)*ddth0 (main.c predictor, fit_pendulum.py)
RigP.sx   = +1;     % +1: CAD +X of the pendulum frame points radially outward

% Rig-equivalent rod in the Pendulum.STEP frame: pivot at CAD [12.5 0 0] mm, X = pendulum axis,
% rod along -Y rolled by the CAD tilt about X (URDF note: 18.7 deg).
p  = RigP.pend;
a  = p.cadRoll;
e  = [0, -cos(a), -sin(a)];                       % rod direction
RigP.pendCOM = [0.0125 + RigP.sx*(p.rEff - p.rCAD), 0, 0] + p.l*e;
I = p.Icom*(eye(3) - e'*e) + p.Iax*(e'*e);
RigP.pendMoI = [I(1,1) I(2,2) I(3,3)];
RigP.pendPoI = [I(2,3) I(3,1) I(1,2)];            % Simscape order [Iyz Izx Ixy]

assignin('base','RigP',RigP);
assignin('base','RigIC',IC(:)');
end
