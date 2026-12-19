%CHECK_CONTROLLABILITY_OBSERVABILITY Upright and hanging, 5 states, motor voltage input.
% Reads Linearupright.mat and Lineardownward.mat from the results folder. Press Run.
% States: theta0, theta0_dot, theta1, theta1_dot, current. Results are saved next to this file.
here = fileparts(mfilename('fullpath'));
files = {'upright','Linearupright.mat'; 'hanging','Lineardownward.mat'};

C       = [1 0 0 0 0; 0 0 1 0 0];                        % the two encoders: theta0 and theta1
Ctheta0 = [1 0 0 0 0];
Ctheta1 = [0 0 1 0 0];

results = table; poles = table; matrices = struct;
for f = 1:2
    point = string(files{f,1});
    d = load(fullfile(fileparts(here),files{f,2}));
    sys = d.LinearAnalysisToolProject.Results(1).Data(1).Value;
    [A,B] = fiveStates(sys);  n = 5;
    Co = ctrb(A,B);                                      % [B AB A^2B A^3B A^4B]
    Ob = obsv(A,C);                                      % [C; CA; CA^2; CA^3; CA^4]
    results = [results; table(point,n,rank(Co),rank(Ob),rank(obsv(A,Ctheta0)),rank(obsv(A,Ctheta1)), ...
        'VariableNames',{'Equilibrium','States','Controllability_rank','Observability_rank_both_encoders', ...
        'Observability_rank_theta0_only','Observability_rank_theta1_only'})]; %#ok<AGROW>
    p = eig(A);
    for k = 1:n                                          % check every pole (PBH test), must also give 5
        poles = [poles; table(point,string(num2str(p(k),'%.4f')),rank([p(k)*eye(n)-A, B]),rank([p(k)*eye(n)-A; C]), ...
            'VariableNames',{'Equilibrium','Pole','Controllability_rank','Observability_rank'})]; %#ok<AGROW>
    end
    matrices.(point) = struct('A',A,'B',B,'C',C,'Co',Co,'Ob',Ob);
    fprintf('\n%s: A =\n',point); disp(A); fprintf('B =\n'); disp(B);
end

disp(results); disp(poles);
writetable(results,fullfile(here,'ranks.csv'));
writetable(poles,fullfile(here,'ranks_per_pole.csv'));
save(fullfile(here,'controllability_observability.mat'),'matrices','results','poles');

function [A,B] = fiveStates(sys)
% Put the states in order and remove the sixth one, a 1 ms filter that Simscape adds to get the arm
% acceleration for the motor inertia. The filter is made ideal: xf = w and a*(w - xf) = dw/dt.
at = @(name) find(endsWith(sys.StateName,name));
p = [at('arm_joint.Rz.q') at('arm_joint.Rz.w') at('pendulum_joint.Rz.q') at('pendulum_joint.Rz.w') at('DC_Motor.i_L')];
f = setdiff(1:size(sys.A,1),p); A = sys.A; B = sys.B;
assert(numel(p)==5 && numel(f)<=1,'Unexpected states in the linear model.');
if ~isempty(f)
    w = p(2); a = A(f,w);
    k = (A(:,f)~=0).*A(:,w)/a;                           % how strongly each row uses dw/dt
    A(:,w) = A(:,w) + A(:,f); A(:,f) = 0;
    rowW = A(w,:)/(1-k(w)); bW = B(w)/(1-k(w));          % solve for dw/dt
    A = A + k*rowW; B = B + k*bW; A(w,:) = rowW; B(w) = bW;
end
A = A(p,p); B = B(p);
A(abs(A)<1e-9) = 0; B(abs(B)<1e-4) = 0;                  % remove numerical residue
end
