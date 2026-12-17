%% RUN_ALL_TORQUE_MODELS  (the original run_all.m, renamed 17 Dec) Build and validate the clean electromechanical torque architecture.
setup_project;
configure_base_model;
configure_linearization_model;
linearize_torque_plant;
design_torque_controllers;
build_torque_controller_models;
validate_torque_controllers;
check_energy_law;
configure_hybrid_model;
validate_hybrid_stateflow;
validate_architecture;
fprintf('\nFURUTA_FINAL_CLEAN COMPLETE THROUGH CONTROLLER SELECTION\n');
fprintf('PID family intentionally excluded.\n');
