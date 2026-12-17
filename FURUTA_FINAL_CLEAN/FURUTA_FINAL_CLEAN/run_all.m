function run_all(choice)
%RUN_ALL  One entry point for the Furuta project: sets up everything, then a menu.
%   run_all            set up paths, parameters and workspace values, then show the menu
%   run_all(n)         skip the menu and do option n directly (e.g. run_all(4) = live dashboard)
%
% Run it from anywhere:  run('C:\Senior 2\Hybrid-Control\FURUTA_FINAL_CLEAN\FURUTA_FINAL_CLEAN\run_all.m')
% or cd to this folder and type  run_all
%
% See HOW_TO_RUN_MANUALLY.md for what each option does.

root = fileparts(mfilename('fullpath'));
rig  = fullfile(root,'Rig');
cd(rig);
rig_startup;                                  % all Rig sub-folders on the path
evalin('base','hw_params;');                  % hwRun / hwMode / hwZero / hwArmCal / hwPenCal
R = furuta_rig_params;                        % all numbers (plant, gains, limits)
assignin('base','R',R);
C = R.ctrl;

fprintf('\n=== Furuta pendulum project: ready ===\n');
fprintf('Folder: %s\n', rig);
fprintf('Gains in params/furuta_rig_params.m (on the board after the last flash):\n');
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
        '  8  Rebuild and validate the original torque models (run_all_torque_models)\n' ...
        '  0  Nothing (only the set-up)\n']);
    choice = input('Choice: ');
    if isempty(choice), choice = 0; end
end

switch choice
    case 1
        m = input('Controller (1 LQR, 2 PP, 3 PID): ');
        if isempty(m), m = 1; end
        fprintf('Simulating (about 1 min)...\n');
        S = run_rig_sim(m);
        assignin('base','S',S);
        furuta_dashboard(S);
        fprintf('Done. Result in workspace variable S. Press Play in the dashboard.\n');
    case 2
        fprintf('Simulating all controllers (several minutes)...\n');
        T = sim_campaign;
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
        open_system('furuta_rig_sim'); open_system('furuta_ctrl_lib');
        open_system('furuta_rig_plant_lib'); open_system('furuta_esp32');
    case 8
        cd(root); run_all_torque_models; cd(rig);
    otherwise
        fprintf('Set-up only. Type run_all again for the menu.\n');
end
end
