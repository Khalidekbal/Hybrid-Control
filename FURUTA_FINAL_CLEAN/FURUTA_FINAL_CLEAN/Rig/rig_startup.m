function rig_startup
%RIG_STARTUP  Paths for the rig-matched MATLAB work (Rig/ folder). Safe to call repeatedly.
r = fileparts(mfilename('fullpath'));
addpath(r, fullfile(r,'params'), fullfile(r,'plant'), fullfile(r,'controller'), ...
    fullfile(r,'validation'), fullfile(r,'sim'), fullfile(r,'hardware'), fullfile(r,'analysis'), fullfile(r,'dashboard'));
end
