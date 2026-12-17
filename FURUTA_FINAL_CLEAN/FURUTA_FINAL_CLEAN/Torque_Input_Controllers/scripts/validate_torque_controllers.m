function metrics = validate_torque_controllers
%VALIDATE_TORQUE_CONTROLLERS Test PP and LQR at 3 and 15 degrees.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
design=design_torque_controllers;
assignin('base','K_CleanPP',design.polePlacement.K);
assignin('base','K_CleanLQR',design.lqr.K);
files=build_torque_controller_models;
names=["Pole Placement";"Pole Placement";"LQR";"LQR"];
angles=[3;15;3;15];
n=4; peakAlpha=zeros(n,1); peakArm=zeros(n,1); peakTau=zeros(n,1);
peakPWM=zeros(n,1); peakActualTau=zeros(n,1); tailAlpha=zeros(n,1);
tailArm=zeros(n,1);
for row=1:n
    index=1+(row>2); [~,model]=fileparts(files{index}); load_system(files{index});
    set_param([model '/arm_joint'],'PositionTargetSpecify','on', ...
        'PositionTargetPriority','High','PositionTargetValue','0', ...
        'PositionTargetValueUnits','rad');
    set_param([model '/pendulum_joint'],'PositionTargetSpecify','on', ...
        'PositionTargetPriority','High', ...
        'PositionTargetValue',sprintf('pi+deg2rad(%g)',angles(row)), ...
        'PositionTargetValueUnits','rad');
    out=sim(model,'StopTime',num2str(P.test.stopTime),'ReturnWorkspaceOutputs','on');
    t=out.ThetaA1.Time; alpha=rad2deg(out.ThetaA1.Data-pi);
    arm=rad2deg(out.ThetaA0.Data); tau=out.TauCmdCommand.Data;
    pwm=out.PWMCommand.Data; actual=out.ActualMotorTorque.Data;
    tail=t>(t(end)-1.5);
    peakAlpha(row)=max(abs(alpha)); peakArm(row)=max(abs(arm));
    peakTau(row)=max(abs(tau)); peakPWM(row)=max(abs(pwm));
    peakActualTau(row)=max(abs(actual));
    tailAlpha(row)=sqrt(mean(alpha(tail).^2));
    tailArm(row)=sqrt(mean(arm(tail).^2));
    close_system(model,0);
end
metrics=table(names,angles,peakAlpha,peakArm,peakTau,peakActualTau,peakPWM, ...
    tailAlpha,tailArm,'VariableNames',{'Controller','InitialDeviationDeg', ...
    'PeakPendulumDeg','PeakArmDeg','PeakCommandTorqueNm','PeakActualTorqueNm', ...
    'PeakPWM','TailPendulumRMSDeg','TailArmRMSDeg'});
folder=fullfile(root,'Torque_Input_Controllers','results');
writetable(metrics,fullfile(folder,'upright_validation_metrics.csv'));
save(fullfile(folder,'upright_validation_results.mat'),'metrics');
disp(metrics);
assert(all(isfinite(metrics{:,2:end}),'all'),'Controller simulation became nonfinite.');
assert(all(metrics.TailPendulumRMSDeg<2),'A torque controller failed upright settling.');
fprintf('TORQUE_CONTROLLER_VALIDATION_PASS\n');
end
