function rig_startup
%RIG_STARTUP  Paths for the rig-matched MATLAB work (Rig/ folder). Safe to call repeatedly.
r = fileparts(mfilename('fullpath'));
addpath(r, fullfile(r,'params'), fullfile(r,'plant'), fullfile(r,'validation'), ...
    fullfile(r,'hardware'), fullfile(r,'hardware','session_tools'), fullfile(r,'analysis'), ...
    fullfile(fileparts(r),'Simple_Simulation'));   % CAD files (Arm, Base, Pendulum .STEP)
end
