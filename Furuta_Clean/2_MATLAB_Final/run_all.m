function run_all(choice)
%RUN_ALL  The one file to run in this project: sets up everything, then shows a menu.
%   run_all            set up paths, parameters and workspace values, then show the menu
%   run_all(n)         skip the menu and do option n directly (e.g. run_all(4) = live dashboard)
%
% Open this file and press Run, or go to this folder and type  run_all
%
% See HOW_TO_RUN_MANUALLY.md for what each option does.

root = fileparts(mfilename('fullpath'));
rig  = fullfile(root,'Rig');
cd(rig);
rig_startup;                                  % all Rig sub-folders on the path
addpath(root, fullfile(root,'Report'));       % run_all itself, run_simple_sim
load_system('furuta_esp32');                  % also sets hwRun / hwMode / hwZero
R = furuta_rig_params;                        % all numbers (plant, gains, limits)
assignin('base','R',R);
C = get_param('furuta_esp32','ModelWorkspace').getVariable('C');   % gains and limits of the ESP32
for n = fieldnames(R.ctrl)'
    if ~isequal(C.(n{1}),R.ctrl.(n{1})), warning('%s differs: furuta_esp32.slx and furuta_rig_params.m',n{1}); end
end

fprintf('\n=== Furuta pendulum project: ready ===\n');
fprintf('Folder: %s\n', rig);
fprintf('Gains in hardware/furuta_esp32.slx (on the board after the next flash):\n');
fprintf('  1 LQR : K = [%.3f %.3f %.3f %.3f], Ki = %.3f\n', C.K_LQR, C.KI_LQR);
fprintf('  2 PP  : K = [%.3f %.3f %.3f %.3f], Ki = %.3f\n', C.K_PP, C.KI_PP);
fprintf('  3 PID : arm Kp %.2f Kd %.2f Ki %.2f, pendulum Kp %.1f Kd %.2f\n', ...
    C.pid.KP_ARM, C.pid.KD_ARM, C.pid.KI_ARM, C.pid.KP_PEN, C.pid.KD_PEN);
fprintf('Workspace: R (all parameters), hwRun, hwMode, hwZero\n\n');

if nargin < 1
    fprintf(['What next?\n' ...
        '  1  Simulate one controller and watch it in the dashboard (SIMULATION)\n' ...
        '  2  Simulate all three controllers (table, SIMULATION)\n' ...
        '  3  Show the LQR and PP designs (gains, poles)\n' ...
        '  4  LIVE dashboard on the rig (board already flashed)\n' ...
        '  5  Flash the controller to the ESP32 (motor power OFF first)\n' ...
        '  6  Replay the best rig runs (LQR v2, PP v2)\n' ...
        '  7  Open the Simulink models\n' ...
        '  8  Show the settling times and specs of LQR, PP and PID (simulation and hardware)\n' ...
        '  0  Nothing (only the set-up)\n']);
    choice = input('Choice: ');
    if isempty(choice), choice = 0; end
end

switch choice
    case 1
        m = input('Controller (1 LQR, 2 PP, 3 PID): ');
        if isempty(m), m = 1; end
        fprintf('Simulating (about 1 min)...\n');
        S = run_simple_sim(m);
        assignin('base','S',S);
        furuta_dashboard(S);
        fprintf('Done. Result in workspace variable S. Press Play in the dashboard.\n');
    case 2
        fprintf('Simulating all controllers (several minutes)...\n');
        names = {'LQR','PP','PID'}; T = table();
        for m = 1:3
            f = [tempname '.log']; export_dlog(run_simple_sim(m),f); r = rig_run_stats(load_rig_log(f)); delete(f);
            T = [T; table(names(m),r.catch,r.held,r.pendRms,r.armRms,r.nFall,'VariableNames', ...
                {'controller','catch_s','held_s','pendRms_deg','armRms_deg','falls'})]; %#ok<AGROW>
        end
        assignin('base','T',T); disp(T);
    case 3
        design_lqr;
        fprintf('\n');
        design_pp([-25.2+12.21i -25.2-12.21i -7.991 -2.102 -0.5]);
    case 4
        fprintf(['Dashboard: Connect (1 min) -> arm on its mark, pendulum hanging still, motor on ->\n' ...
                 'Zero -> choose controller -> Go ... Stop -> Save log. Close only this program on COM5.\n']);
        furuta_dashboard;
    case 5
        a = input('Motor power OFF and nothing else on COM5? (y/n): ','s');
        if ~strcmpi(strtrim(a),'y'), fprintf('Not flashed.\n'); return, end
        load_system('furuta_esp32');
        slbuild('furuta_esp32');
        fprintf('Flashed. Now use option 4 (live dashboard).\n');
    case 6
        furuta_dashboard(fullfile(rig,'releases','LQR_v2_20261217','runs','lqr_v2_best_run_r2.mat'));
        furuta_dashboard(fullfile(rig,'releases','PP_v2_20261217','runs','pp_v2_best_run_r1.mat'));
        fprintf('Two replay windows opened (LQR v2, PP v2): press Play in each.\n');
    case 7
        open_system(fullfile(root,'Simple_Simulation','furuta_simple_sim_hbridge.slx'));   % simulation
        open_system('furuta_esp32');                                                        % ESP32 program
    case 8
        d = fullfile(root,'Controller_Specs_Simulation_vs_Hardware','data');
        files = {'specs_1_simulation_alone','specs_2_simulation_with_swingup','specs_3_hardware_with_swingup'};
        for k = 1:3
            T = readtable(fullfile(d,[files{k} '.csv'])); fprintf('\n%s\n', strrep(files{k},'_',' '));
            disp(T(:,{'controller',T.Properties.VariableNames{2},'first_catch_s','settling_3deg_s','go_to_settled_s','overshoot_deg','pend_rms_deg','arm_rms_deg','hold_s','falls'}));
        end
        fprintf('All tables and figures: Controller_Specs_Simulation_vs_Hardware/README.md\n');
    otherwise
        fprintf('Set-up only. Type run_all again for the menu.\n');
end
end
