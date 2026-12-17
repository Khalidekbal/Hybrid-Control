function furuta_sim_defaults(force)
%FURUTA_SIM_DEFAULTS  Workspace defaults for furuta_rig_sim.slx (fills only missing variables
% unless force = true): nominal rig plant, arm centered, pendulum hanging still, PID, 'g' at 1 s,
% no E-stop, no pushes.
if nargin < 1, force = false; end
r = fileparts(fileparts(mfilename('fullpath'))); addpath(r); rig_startup;
need = @(v) force || ~evalin('base',sprintf('exist(''%s'',''var'')',v));
if need('RigP') || need('RigIC'), rig_plant_setup(furuta_rig_params, [0 0 pi 0]); end
if need('stabMode'),  assignin('base','stabMode',3); end
if need('simTGo'),    assignin('base','simTGo',1); end
if need('simEstopT'), assignin('base','simEstopT',1e6); end   % never
if need('pushTS'),    assignin('base','pushTS',timeseries(0,0)); end
end
