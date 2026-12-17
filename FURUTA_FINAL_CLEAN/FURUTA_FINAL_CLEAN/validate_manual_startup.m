function validate_manual_startup
%VALIDATE_MANUAL_STARTUP Prove every model runs from an empty base workspace.

root=fileparts(mfilename('fullpath'));
files={ ...
    fullfile(root,'Base_Model','models','furuta_electromechanical_base.slx'), ...
    fullfile(root,'Linearization_Stability','models','furuta_torque_linearization_plant.slx'), ...
    fullfile(root,'Torque_Input_Controllers','Pole_Placement','models','torque_pole_placement_electromechanical.slx'), ...
    fullfile(root,'Torque_Input_Controllers','LQR','models','torque_lqr_electromechanical.slx'), ...
    fullfile(root,'Hybrid_Stateflow','models','furuta_hybrid_stateflow.slx')};

for k=1:numel(files)
    bdclose('all');
    evalin('base','clearvars');
    load_system(files{k});
    [~,model]=fileparts(files{k});
    assert(strcmp(get_param(model,'SimMechanicsOpenEditorOnUpdate'),'on'), ...
        '%s has Mechanics Explorer disabled.',model);
    solverBlocks=find_system(model,'LookUnderMasks','all','FollowLinks','on', ...
        'MaskType','Solver Configuration');
    assert(numel(solverBlocks)==1, ...
        '%s must contain exactly one Solver Configuration block.',model);
    sim(model,'StopTime','0.01','ReturnWorkspaceOutputs','on');
    assert(evalin('base','exist(''motor_R'',''var'')==1'), ...
        '%s did not initialize the base workspace.',model);
    close_system(model,0);
    fprintf('MANUAL_STARTUP_PASS: %s\n',model);
end
fprintf('ALL_MODELS_SELF_INITIALIZE_PASS\n');
end
