function metrics = validate_hybrid_stateflow
%VALIDATE_HYBRID_STATEFLOW Test energy swing-up directly with LQR and PP.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
check_energy_law;
design=design_torque_controllers;
assignin('base','K_CleanPP',design.polePlacement.K);
assignin('base','K_CleanLQR',design.lqr.K);
assignin('base','K_TorqueLQR',design.lqr.K);
assignin('base','TorqueActuator',Actuator);
file=configure_hybrid_model;
[~,model]=fileparts(file);

controller=["LQR";"Pole Placement"];
select=[0;1]; reached=false(2,1); firstCatch=nan(2,1); finalState=zeros(2,1);
tailAlpha=zeros(2,1); tailArm=zeros(2,1); peakTau=zeros(2,1);
peakActualTau=zeros(2,1); peakVoltage=zeros(2,1); peakPWM=zeros(2,1);
transitionCount=zeros(2,1);
for k=1:2
    assignin('base','HybridStabilizerSelect',select(k));
    load_system(file);
    out=sim(model,'StopTime',num2str(HybridControl.test.stopTime), ...
        'ReturnWorkspaceOutputs','on');
    t=out.HybridAlpha.Time; alpha=rad2deg(out.HybridAlpha.Data);
    arm=rad2deg(out.HybridTheta0.Data); st=out.HybridStateID.Data;
    ts=out.HybridStateID.Time; tau=out.HybridTauCmd.Data;
    actual=out.ActualMotorTorque.Data; volt=out.ControllerVoltage.Data;
    duty=out.ControllerDuty.Data;
    idx=find(st==2,1,'first'); reached(k)=~isempty(idx);
    if reached(k), firstCatch(k)=ts(idx); end
    finalState(k)=st(end); tail=t>(t(end)-1.5);
    tailAlpha(k)=sqrt(mean(alpha(tail).^2));
    tailArm(k)=sqrt(mean(arm(tail).^2));
    peakTau(k)=max(abs(tau)); peakActualTau(k)=max(abs(actual));
    peakVoltage(k)=max(abs(volt)); peakPWM(k)=255*max(abs(duty));
    transitionCount(k)=sum(diff(st)~=0);
    close_system(model,0);
end
score=tailAlpha+0.02*tailArm+0.1*peakTau+0.02*transitionCount;
[~,best]=min(score); selected=false(2,1); selected(best)=true;
metrics=table(controller,reached,firstCatch,finalState,transitionCount, ...
    tailAlpha,tailArm,peakTau,peakActualTau,peakVoltage,peakPWM,score,selected, ...
    'VariableNames',{'Stabilizer','ReachedStabilize','FirstCatchTime_s', ...
    'FinalStateID','TransitionCount','TailAlphaRMS_deg','TailArmRMS_deg', ...
    'PeakCommandTorque_Nm','PeakActualTorque_Nm','PeakVoltage_V','PeakPWM', ...
    'SelectionScore','Selected'});
folder=fullfile(root,'Hybrid_Stateflow','results');
writetable(metrics,fullfile(folder,'hybrid_lqr_pp_metrics.csv'));
save(fullfile(folder,'hybrid_lqr_pp_results.mat'),'metrics','design');
disp(metrics);
assert(all(reached) && all(finalState==2),'A hybrid stabilizer failed capture/hold.');
assert(all(tailAlpha<5),'A hybrid stabilizer failed upright tail accuracy.');
fprintf('HYBRID_STATEFLOW_VALIDATION_PASS\n');
fprintf('SELECTED_STABILIZER: %s\n',controller(best));
end
