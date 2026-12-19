function design = design_torque_controllers
%DESIGN_TORQUE_CONTROLLERS Redesign PP/LQR from the new electrical-path plant.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
data=fullfile(root,'Linearization_Stability','data','torque_electromechanical_linearization.mat');
if ~isfile(data), linearize_torque_plant; end
s=load(data,'plant'); plant=s.plant;
A=plant.upright.reduced.A; B=plant.upright.reduced.B;
Aact=actuator_parameters;

requestedPoles=[-5+4i;-5-4i;-30;-80];
Kpp=place(A,B,requestedPoles);
allowed=[deg2rad(25);8;deg2rad(5);15];
Q=diag(1./allowed.^2); R=1/Aact.torqueLimit^2;
[Klqr,S,lqrPoles]=lqr(A,B,Q,R);

Afull=plant.upright.A; Bfull=plant.upright.B;
ppFullPoles=eig(Afull-Bfull*[Kpp 0]);
lqrFullPolesCheck=eig(Afull-Bfull*[Klqr 0]);
assert(all(real(ppFullPoles)<0),'Full electromechanical PP loop is unstable.');
assert(all(real(lqrFullPolesCheck)<0),'Full electromechanical LQR loop is unstable.');

design.generated=datetime('now');
design.input='tau_cmd_Nm_through_torque_to_pwm_and_motor';
design.stateOrder={'theta0','theta0_dot','alpha','alpha_dot'};
design.plant=plant;
design.polePlacement.requestedPoles=requestedPoles;
design.polePlacement.K=Kpp;
design.polePlacement.reducedPoles=eig(A-B*Kpp);
design.polePlacement.fullPoles=ppFullPoles;
design.lqr.Q=Q; design.lqr.R=R; design.lqr.S=S;
design.lqr.K=Klqr; design.lqr.reducedPoles=lqrPoles;
design.lqr.fullPoles=lqrFullPolesCheck;

folder=fullfile(root,'Torque_Input_Controllers','parameters');
save(fullfile(folder,'torque_controller_design.mat'),'design');
writetable(table(string(design.stateOrder(:)),Kpp(:),Klqr(:), ...
    'VariableNames',{'State','PolePlacementGain','LQRGain'}), ...
    fullfile(folder,'controller_gains.csv'));
assignin('base','CleanControllerDesign',design);
assignin('base','K_CleanPP',Kpp);
assignin('base','K_CleanLQR',Klqr);
fprintf('TORQUE_CONTROLLER_DESIGN_PASS\n');
fprintf('K_CleanPP=%s\n',mat2str(Kpp,9));
fprintf('K_CleanLQR=%s\n',mat2str(Klqr,9));
end
