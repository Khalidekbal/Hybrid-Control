function validate_architecture
%VALIDATE_ARCHITECTURE Enforce function -> electrical motor -> sensor -> joint.

root=fileparts(mfilename('fullpath'));
run(fullfile(root,'setup_project.m'));
models={ ...
    fullfile(root,'Base_Model','models','furuta_electromechanical_base.slx'), ...
    fullfile(root,'Linearization_Stability','models','furuta_torque_linearization_plant.slx'), ...
    fullfile(root,'Torque_Input_Controllers','Pole_Placement','models','torque_pole_placement_electromechanical.slx'), ...
    fullfile(root,'Torque_Input_Controllers','LQR','models','torque_lqr_electromechanical.slx'), ...
    fullfile(root,'Hybrid_Stateflow','models','furuta_hybrid_stateflow.slx')};
for k=1:numel(models)
    [~,m]=fileparts(models{k}); load_system(models{k});
    assert(getSimulinkBlockHandle([m '/Torque to PWM'])>0, ...
        '%s lacks the shared MATLAB torque-to-PWM function.',m);
    assert(getSimulinkBlockHandle([m '/DC Motor'])>0 && ...
        getSimulinkBlockHandle([m '/Ideal Torque Sensor'])>0, ...
        '%s lacks the electrical motor/torque-sensor path.',m);
    joint=get_param([m '/arm_joint'],'PortConnectivity');
    connected=false;
    for q=1:numel(joint)
        if ~isempty(joint(q).SrcBlock)
            connected=connected || contains(getfullname(joint(q).SrcBlock),'Ideal Torque Sensor');
        end
    end
    if ~connected
        sensor=get_param([m '/Ideal Torque Sensor'],'PortConnectivity');
        for q=1:numel(sensor)
            if ~isempty(sensor(q).DstBlock)
                for z=1:numel(sensor(q).DstBlock)
                    connected=connected || contains(getfullname(sensor(q).DstBlock(z)),'arm_joint');
                end
            end
        end
    end
    assert(connected,'%s does not feed measured motor torque to arm_joint.',m);
    set_param(m,'SimulationCommand','update');
    close_system(m,0);
    fprintf('ARCHITECTURE_PASS: %s\n',m);
end
fprintf('CLEAN_ARCHITECTURE_VALIDATION_PASS\n');
end
