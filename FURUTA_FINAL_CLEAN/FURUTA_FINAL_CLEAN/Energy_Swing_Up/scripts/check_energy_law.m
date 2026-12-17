function checks = check_energy_law
%CHECK_ENERGY_LAW Fast algebraic checks; full testing occurs through Stateflow.

root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
run(fullfile(root,'setup_project.m'));
S=energy_swingup_parameters;
Edown=energy(0,0,S,P);
Eupright=energy(pi,0,S,P);
expected=2*S.pendulum.mass*P.gravity*S.pendulum.comLength;
tauCenterPositive=-S.control.armPositionGain*deg2rad(10);
tauCenterNegative=-S.control.armPositionGain*deg2rad(-10);
checks=table(Edown,Eupright,expected,tauCenterPositive,tauCenterNegative);
assert(abs(Edown)<1e-12,'Downward energy must be zero.');
assert(abs(Eupright-expected)<1e-12,'Upright energy convention is wrong.');
assert(tauCenterPositive<0 && tauCenterNegative>0,'Arm centering sign is wrong.');
assert(S.control.startupTorque~=0,'Exact downward rest needs a startup pulse.');
fprintf('ENERGY_LAW_CHECK_PASS\n');
end

function E=energy(theta,omega,S,P)
E=0.5*S.pendulum.inertiaPivot*omega.^2+ ...
    S.pendulum.mass*P.gravity*S.pendulum.comLength*(1-cos(theta));
end
