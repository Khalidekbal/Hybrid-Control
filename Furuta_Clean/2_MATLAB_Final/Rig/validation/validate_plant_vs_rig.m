function T = validate_plant_vs_rig(logdir, nSimscape)
%VALIDATE_PLANT_VS_RIG  Open-loop check of the rig model against the 100 Hz D-lines of the rig
% logs (RIG data vs SIMULATION). Each window starts from the logged state (angles from the log,
% velocities by central difference), replays the logged u and is compared with the logged angles.
%   Windows: 0.30 s, one every 0.20 s, in every contiguous logged segment.
%   Models : full rig model and two ablations (no 20 ms delay, no dead band), equation level
%            (rig_ref_sim with the Multibody centrifugal convention; equals the Simscape plant
%            to ~1e-3 rad, crosscheck_plant.m), plus nSimscape windows run on the Simscape plant.
% Note: the log has u for every 2nd 5 ms tick only; the missing tick is taken equal to the
% logged one. In STABILIZE u can flip sign between ticks, so those windows carry extra error.
if nargin < 1 || isempty(logdir)
    logdir = fullfile(fileparts(mfilename('fullpath')), '..', '..', '..', '3_ESP32_Firmware', 'releases', ...
        'Final version Hybrid Controllers HW','run_logs');
end
if nargin < 2, nSimscape = 24; end
R = furuta_rig_params; P0 = R.plant;
variants = {'full', P0; 'no delay', setfield(P0,'delay',0.0001); 'no dead band', setfield(P0,'Vd',0)}; %#ok<SFLD>
W = 30; step = 20;
f = dir(fullfile(logdir,'*.log'));
rows = {};
ex = struct('file',{},'i0',{},'mode',{});
for fi = 1:numel(f)
    L = load_rig_log(fullfile(f(fi).folder,f(fi).name));
    th1u = unwrap(L.th1);
    for sg = 1:numel(L.seg)
        s = L.seg{sg};
        for i0 = s(2):step:s(end)-W-1
            idx = i0:i0+W-1;
            IC = [L.th0(i0), (L.th0(i0+1)-L.th0(i0-1))/0.02, th1u(i0), (th1u(i0+1)-th1u(i0-1))/0.02];
            near = all(abs(angle(exp(1i*L.th1(idx)))) < deg2rad(40));
            u5 = kron(L.u(idx),[1;1]);
            e = zeros(1,2*size(variants,1));
            for v = 1:size(variants,1)
                X = rig_ref_sim(u5, IC, variants{v,2}, 'cfDelayed', true, 'h', 2e-4);
                k = 1:2:2*W;                            % ticks that match log samples
                e(2*v-1) = rms(rad2deg(X(k,1) - L.th0(idx)));
                e(2*v)   = rms(rad2deg(X(k,3) - th1u(idx)));
            end
            rows(end+1,:) = {f(fi).name, i0, near, e}; %#ok<AGROW>
            if mod(numel(rows),max(1,floor(900/nSimscape))) == 0 && numel(ex) < nSimscape
                ex(end+1) = struct('file',fullfile(f(fi).folder,f(fi).name),'i0',i0,'mode',near); %#ok<AGROW>
            end
        end
    end
end
E = cell2mat(rows(:,4));
near = cell2mat(rows(:,3));
T = table(string(rows(:,1)), cell2mat(rows(:,2)), near, E(:,1),E(:,2),E(:,3),E(:,4),E(:,5),E(:,6), ...
    'VariableNames',{'log','i0','nearUpright','th0_full','th1_full','th0_noDelay','th1_noDelay','th0_noDB','th1_noDB'});
here = fileparts(mfilename('fullpath')); out = fullfile(fileparts(here),'results');
if ~isfolder(out), mkdir(out); end
writetable(T, fullfile(out,'plant_validation_windows.csv'));

fprintf('\nPLANT VALIDATION (RIG logs vs SIMULATION model), %d windows of 0.3 s from %d logs\n', height(T), numel(f));
grp = {'swing-up (|th1|>40 deg somewhere)', ~near; 'near upright (|th1|<40 deg)', near};
fprintf('%-36s %5s | %-17s | %-17s | %-17s\n','window type','n','full model','no 20 ms delay','no dead band');
fprintf('%-36s %5s | %8s %8s | %8s %8s | %8s %8s\n','','','th0 deg','th1 deg','th0','th1','th0','th1');
for g = 1:2
    k = grp{g,2};
    fprintf('%-36s %5d | %8.2f %8.2f | %8.2f %8.2f | %8.2f %8.2f   (median rms error)\n', grp{g,1}, nnz(k), ...
        median(E(k,:),1));
end

% ---- the same windows on the Simscape plant (subset) ----
if nSimscape > 0
    m = make_rig_plant_tb;
    es = zeros(numel(ex),4);
    for k = 1:numel(ex)
        L = load_rig_log(ex(k).file); th1u = unwrap(L.th1); i0 = ex(k).i0; idx = i0:i0+W-1;
        IC = [L.th0(i0), (L.th0(i0+1)-L.th0(i0-1))/0.02, th1u(i0), (th1u(i0+1)-th1u(i0-1))/0.02];
        u5 = kron(L.u(idx),[1;1]);
        rig_plant_setup(R, IC);
        assignin('base','uTS', timeseries(u5,(0:numel(u5)-1)'*0.005));
        s = sim(m,'StopTime',num2str(numel(u5)*0.005));
        kk = 1:2:2*W;
        X = rig_ref_sim(u5, IC, P0, 'cfDelayed', true, 'h', 2e-4);
        es(k,:) = [rms(rad2deg(s.th0(kk)-L.th0(idx))), rms(rad2deg(s.th1(kk)-th1u(idx))), ...
                   max(abs(rad2deg(s.th0(kk)-X(kk,1)))), max(abs(rad2deg(s.th1(kk)-X(kk,3))))];
    end
    fprintf('Simscape plant, %d of these windows: median rms error th0 %.2f deg, th1 %.2f deg; max |Simscape - equations| th0 %.3f deg, th1 %.3f deg\n', ...
        numel(ex), median(es(:,1)), median(es(:,2)), max(es(:,3)), max(es(:,4)));
    writematrix(es, fullfile(out,'plant_validation_simscape_subset.csv'));
end
end
