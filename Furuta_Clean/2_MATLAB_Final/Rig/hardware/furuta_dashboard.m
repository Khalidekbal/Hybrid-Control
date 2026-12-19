function app = furuta_dashboard(source)
%FURUTA_DASHBOARD  Real-time dashboard + digital twin for the Furuta rig (project description 4.5 / 4.6).
%
%   furuta_dashboard            LIVE: connects to furuta_esp32 on the ESP32 (Monitor & Tune, COM5) and
%                               shows the board's own signals while the controller runs on the hardware
%   furuta_dashboard(file)      REPLAY of a saved run: a hw_session .mat (hwLog, hwLogT) or a simulation
%                               log (ctrlLog n x 11, or a struct with .log and .t)
%
% One window, as required:
%   - 3-D digital twin (arm L0 = 57.3 mm to the pendulum pivot, pendulum l1 = 135 mm, Figure 1 notation),
%     driven by the SAME measured theta0 / theta1 that the controller on the ESP32 uses, coloured by the
%     motor command u of the same tick
%   - live strip charts of theta1, theta0 and the control signal u (last 10 s)
%   - the active hybrid state (IDLE / SWING-UP / STABILIZE / E-STOP) and the selected controller
%   - in LIVE mode: buttons Zero, Go, Stop and the controller choice (LQR / PP / PID); these only change
%     the tunable parameters hwZero / hwRun / hwMode. Every safety limit stays in the Stateflow chart on
%     the ESP32 and the hardware E-stop button stays active.
%
% Log columns (block "Furuta Controller" of furuta_esp32, 100 Hz):
%   [th0deg dth0 th1deg dth1 refdeg u E pump refRawdeg state mode]
%   state: 0 IDLE, 1 SWING-UP, 2 STABILIZE, 3 E-STOP      mode: 1 LQR, 2 PP, 3 PID
if nargin < 1, source = ''; end
here = fileparts(mfilename('fullpath')); rig = fileparts(here);
addpath(rig); rig_startup;

D.live = isempty(source);
D.model = 'furuta_esp32';
D.win = 10;                      % s shown in the strip charts
D.len0 = 0.0573; D.len1 = 0.135;     % m (rig geometry, MATLAB_LOG M1.2)
D.stateNames = {'IDLE','SWING-UP','STABILIZE','E-STOP'};
D.stateColors = [0.55 0.55 0.55; 0.95 0.60 0.10; 0.15 0.65 0.25; 0.85 0.15 0.15];
D.modeNames = {'LQR','PP','PID'};

% ---------------------------------------------------------------- window
f = uifigure('Name','Furuta pendulum - dashboard and digital twin','Position',[60 60 1280 760]);
g = uigridlayout(f,[3 2]); g.ColumnWidth = {'1x','1.25x'}; g.RowHeight = {60,'1x',70};

% header: hybrid state + numbers
hdr = uigridlayout(g,[1 5]); hdr.Layout.Row = 1; hdr.Layout.Column = [1 2];
hdr.ColumnWidth = {270,150,'1x','1x','1x'}; hdr.Padding = [4 4 4 4];
D.stateLbl = uilabel(hdr,'Text','IDLE','FontSize',22,'FontWeight','bold','HorizontalAlignment','center', ...
    'FontColor','w','BackgroundColor',D.stateColors(1,:));
D.modeLbl = uilabel(hdr,'Text','controller: -','FontSize',16,'HorizontalAlignment','center');
D.num1 = uilabel(hdr,'Text','theta1 = -','FontSize',16);
D.num0 = uilabel(hdr,'Text','theta0 = -','FontSize',16);
D.numu = uilabel(hdr,'Text','u = -','FontSize',16);

% digital twin
D.ax3 = uiaxes(g); D.ax3.Layout.Row = 2; D.ax3.Layout.Column = 1;
setupTwin();

% strip charts
pg = uigridlayout(g,[3 1]); pg.Layout.Row = 2; pg.Layout.Column = 2; pg.Padding = [0 0 0 0];
D.ax1 = uiaxes(pg); D.ax0 = uiaxes(pg); D.axu = uiaxes(pg);
D.l1 = plotSetup(D.ax1,'\theta_1 pendulum [deg] (0 = upright)',[-185 185]);
D.l0 = plotSetup(D.ax0,'\theta_0 arm [deg]',[-90 90]);
D.lu = plotSetup(D.axu,'u motor command [V]',[-12.5 12.5]);
yline(D.ax0,[-85 85],'r:'); yline(D.ax0,[-50 50],':','Color',[0.9 0.5 0]);
xlabel(D.axu,'time [s]');

% controls
cg = uigridlayout(g,[1 8]); cg.Layout.Row = 3; cg.Layout.Column = [1 2];
cg.ColumnWidth = {110,110,110,110,140,'1x',110,110};
D.btnConn = uibutton(cg,'Text','Connect','ButtonPushedFcn',@(~,~) onConnect());
D.btnZero = uibutton(cg,'Text','Zero (z)','ButtonPushedFcn',@(~,~) onZero());
D.btnGo   = uibutton(cg,'Text','Go (g)','ButtonPushedFcn',@(~,~) onGo(),'BackgroundColor',[0.10 0.55 0.20],'FontColor','w','FontWeight','bold','FontSize',16);
D.btnStop = uibutton(cg,'Text','Stop (s)','ButtonPushedFcn',@(~,~) onStop(),'BackgroundColor',[0.80 0.10 0.10],'FontColor','w','FontWeight','bold','FontSize',16);
D.ddMode  = uidropdown(cg,'Items',{'1 LQR','2 PP','3 PID'},'Value','1 LQR','ValueChangedFcn',@(~,~) onMode());
D.info    = uilabel(cg,'Text','','FontSize',12,'WordWrap','on');
D.btnPlay = uibutton(cg,'Text','Play','ButtonPushedFcn',@(~,~) onPlay());
D.btnSave = uibutton(cg,'Text','Save log','ButtonPushedFcn',@(~,~) onSave());

D.pin = 0; D.busy = false;
D.data = struct('t',[],'L',[]); D.playT = 0; D.playing = false; D.connected = false;
if D.live
    set([D.btnPlay],'Enable','off');
    D.info.Text = ['LIVE: press Connect (board on COM5, model furuta_esp32 already flashed). ' ...
        'The hardware E-stop button stays active.'];
    setControls(false);
else
    set([D.btnConn D.btnZero D.btnGo D.btnStop D.ddMode],'Enable','off');
    loadReplay(source);
end
D.tmr = timer('ExecutionMode','fixedSpacing','Period',0.08,'BusyMode','drop','TimerFcn',@(~,~) tick());
f.CloseRequestFcn = @(~,~) onClose();
start(D.tmr);
app = f;

% ============================================================== nested functions
    function setupTwin()
        ax = D.ax3; hold(ax,'on'); axis(ax,'equal'); grid(ax,'on');
        r = 0.2; axis(ax,[-r r -r r -0.12 0.2]); view(ax,35,22);
        xlabel(ax,'x [m]'); ylabel(ax,'y [m]'); zlabel(ax,'z [m]');
        title(ax,'Digital twin (measured \theta_0, \theta_1 from the ESP32)');
        [cx,cy,cz] = cylinder(0.012,24);                   % motor body / post
        surf(ax,cx,cy,-0.10+cz*0.10,'FaceColor',[0.3 0.3 0.35],'EdgeColor','none');
        th = linspace(0,2*pi,60);
        plot3(ax,D.len0*cos(th),D.len0*sin(th),0*th,':','Color',[0.6 0.6 0.6]);
        lim = deg2rad(85); tl = linspace(-lim,lim,40);
        plot3(ax,D.len0*cos(tl),D.len0*sin(tl),0*tl,'r-','LineWidth',1);   % 85 deg soft limit sector
        D.hArm = plot3(ax,[0 D.len0],[0 0],[0 0],'-','LineWidth',7,'Color',[0.20 0.35 0.75]);
        D.hPen = plot3(ax,[D.len0 D.len0],[0 0],[0 -D.len1],'-','LineWidth',5,'Color',[0.85 0.30 0.10]);
        D.hTip = plot3(ax,D.len0,0,-D.len1,'o','MarkerSize',9,'MarkerFaceColor',[0.85 0.30 0.10],'Color','k');
        D.hTrail = plot3(ax,nan,nan,nan,'-','Color',[0.85 0.30 0.10 0.35]);
        D.trail = nan(40,3);
    end

    function h = plotSetup(ax,ttl,yl)
        hold(ax,'on'); grid(ax,'on'); ylabel(ax,ttl,'FontSize',10); ylim(ax,yl);
        h = plot(ax,nan,nan,'LineWidth',1.3);
    end

    function updateTwin(th0,th1,u)
        p = D.len0*[cos(th0) sin(th0) 0];                    % pendulum pivot at the arm tip
        tng = [-sin(th0) cos(th0) 0];                      % pendulum swings in the plane normal to the arm
        q = p + D.len1*(cos(th1)*[0 0 1] + sin(th1)*tng);    % theta1 = 0 upright, +/-pi hanging
        set(D.hArm,'XData',[0 p(1)],'YData',[0 p(2)],'ZData',[0 0]);
        set(D.hPen,'XData',[p(1) q(1)],'YData',[p(2) q(2)],'ZData',[p(3) q(3)]);
        set(D.hTip,'XData',q(1),'YData',q(2),'ZData',q(3));
        D.trail = [D.trail(2:end,:); q];
        set(D.hTrail,'XData',D.trail(:,1),'YData',D.trail(:,2),'ZData',D.trail(:,3));
        c = min(abs(u)/12,1);                              % arm colour: blue (0 V) -> red (12 V)
        D.hArm.Color = (1-c)*[0.20 0.35 0.75] + c*[0.9 0.1 0.1];
    end

    function show(t,L)
        if isempty(t) || isempty(L) || size(L,2) < 11 || size(L,1) ~= numel(t), return, end
        tn = t(end); w = t >= tn - D.win;
        set(D.l1,'XData',t(w),'YData',L(w,3)); set(D.l0,'XData',t(w),'YData',L(w,1));
        set(D.lu,'XData',t(w),'YData',L(w,6));
        xl = [max(tn-D.win,0) max(tn,D.win)]; xlim(D.ax1,xl); xlim(D.ax0,xl); xlim(D.axu,xl);
        x = L(end,:); st = round(x(10)); md = round(x(11));
        updateTwin(deg2rad(x(1)),deg2rad(x(3)),x(6));
        if st >= 0 && st <= 3
            D.stateLbl.Text = D.stateNames{st+1}; D.stateLbl.BackgroundColor = D.stateColors(st+1,:);
            if st == 3 && D.live
                if D.pin > 0.5, D.stateLbl.Text = 'E-STOP (pressed)';
                else, D.stateLbl.Text = 'E-STOP: press Go'; end
            end
        end
        if md >= 1 && md <= 3, D.modeLbl.Text = ['controller: ' D.modeNames{md}]; end
        D.num1.Text = sprintf('theta1 = %7.1f deg   (dtheta1 %6.2f rad/s)',x(3),x(4));
        D.num0.Text = sprintf('theta0 = %6.1f deg   (dtheta0 %6.2f rad/s)',x(1),x(2));
        D.numu.Text = sprintf('u = %6.2f V    E = %6.3f',x(6),x(7));
    end

    function tick()
        try
            if ~isvalid(f), return, end
            if D.live
                if ~D.connected, return, end
                [t,L,D.pin] = liveData();
                if ~D.busy && strcmp(get_param(D.model,'SimulationStatus'),'stopped')
                    markDisconnected('Board connection ended. Connect again.');
                end
                D.data.t = t; D.data.L = L;
                show(t,L);
            elseif D.playing
                D.playT = D.playT + D.tmr.Period;
                k = find(D.data.t <= D.data.t(1) + D.playT,1,'last');
                show(D.data.t(1:k) - D.data.t(1),D.data.L(1:k,:));
                if k == numel(D.data.t), D.playing = false; D.btnPlay.Text = 'Play'; end
            end
            drawnow limitrate
        catch e
            D.info.Text = ['update error: ' e.message]; logmsg(['update error: ' getReport(e,'basic','hyperlinks','off')]);
        end
    end

    function [t,L,pin] = liveData()
        t = []; L = []; pin = D.pin;
        run = Simulink.sdi.getCurrentSimulationRun(D.model);
        if isempty(run), return, end
        ids = run.getAllSignalIDs;
        for k = 1:numel(ids)
            s = Simulink.sdi.getSignal(ids(k));
            if strcmp(s.Name,'hwLogSig') && ~isempty(s.Values)
                v = s.Values; t = v.Time; X = double(squeeze(v.Data));
                if size(X,1) == 11 && size(X,2) == numel(t), X = X.'; end
                L = X;
            elseif strcmp(s.Name,'hwRawSig') && ~isempty(s.Values)
                v = s.Values; R = double(squeeze(v.Data));
                if size(R,1) == 6 && size(R,2) ~= 6, R = R.'; end
                pin = R(end,3);                       % E-stop pin: 1 = button pressed
            end
        end
    end

    function onConnect()
        if D.busy, return, end
        D.busy = true; setControls(false); D.btnConn.Enable = 'off';
        c = onCleanup(@() doneBusy());
        if D.connected
            try, tuneRaw('hwRun = 0;'); catch, end
            try, set_param(D.model,'SimulationCommand','stop'); catch, end
            markDisconnected('Disconnected.'); return
        end
        D.info.Text = 'Connecting to the ESP32 (about 1 min)...'; drawnow
        for attempt = 1:2                                   % 2nd try: transient licence/serial errors
            try
                load_system(fullfile(rig,'hardware',[D.model '.slx']));
                try, set_param(D.model,'SimulationCommand','stop'); catch, end   % clear a half-dead link
                set_param(D.model,'SimulationMode','external');
                set_param(D.model,'SimulationCommand','connect');
                set_param(D.model,'SimulationCommand','start');
                D.connected = true; D.btnConn.Text = 'Disconnect'; logmsg('connected');
                D.info.Text = ['Connected. Arm on its mark, pendulum hanging still, motor on: Zero, then Go. ' ...
                    'Hardware E-stop stays active.'];
                return
            catch e
                logmsg(sprintf('connect attempt %d failed: %s',attempt,getReport(e,'basic','hyperlinks','off')));
                D.info.Text = ['Connect failed: ' e.message]; pause(3);
            end
        end
    end

    function doneBusy()
        D.busy = false; D.btnConn.Enable = 'on'; setControls(D.connected);
    end

    function markDisconnected(msg)
        D.connected = false; D.btnConn.Text = 'Connect'; setControls(false);
        D.info.Text = msg; logmsg(msg);
    end

    function tuneRaw(expr)
        logmsg(['tune: ' expr]); evalin('base',expr); set_param(D.model,'SimulationCommand','update');
    end

    function command(name,fn)
        % one command at a time; buttons are greyed out until it is done
        if D.busy || ~D.connected, return, end
        D.busy = true; setControls(false); D.btnConn.Enable = 'off'; drawnow
        c = onCleanup(@() doneBusy());
        try
            fn();
        catch e
            logmsg(sprintf('%s failed: %s',name,getReport(e,'basic','hyperlinks','off')));
            if contains(e.message,{'XCP','External Mode','deleted object'})
                try, set_param(D.model,'SimulationCommand','stop'); catch, end
                markDisconnected(['Link to the board lost during ' name '. The board keeps its last command: ' ...
                    'use the E-stop or motor power if it is running, then Connect again.']);
            else
                D.info.Text = sprintf('%s failed: %s',name,e.message);
            end
        end
    end

    function onZero(), command('Zero',@() tuneRaw('hwRun = 0; hwZero = hwZero + 1;')); end
    function onStop(), command('Stop',@() tuneRaw('hwRun = 0;')); end
    function onMode()
        D.info.Text = ctrlInfo(D.ddMode.Value(1));
        command('Mode',@() tuneRaw(sprintf('hwMode = %s;',D.ddMode.Value(1))));
    end
    function onGo()
        % main.c 'g' restarts from any state once the E-stop is released. The chart starts on a 0 -> 1
        % edge of hwRun and leaves ESTOP on a 1 -> 0 edge, so send stop (with the mode), then go.
        if D.pin > 0.5
            D.info.Text = 'E-stop button still pressed: release it first (main.c: "E-STOP held, cannot start").'; return
        end
        command('Go',@() goSeq());
    end
    function goSeq()
        tuneRaw(sprintf('hwMode = %s; hwRun = 0;',D.ddMode.Value(1))); pause(0.25); tuneRaw('hwRun = 1;');
    end
    function setControls(on)
        st = 'off'; if on, st = 'on'; end
        set([D.btnZero D.btnGo D.btnStop D.ddMode],'Enable',st);
    end

    function onPlay()
        D.playing = ~D.playing;
        if D.playing
            if D.playT >= D.data.t(end) - D.data.t(1), D.playT = 0; end
            D.btnPlay.Text = 'Pause';
        else
            D.btnPlay.Text = 'Play';
        end
    end

    function onSave()
        hwLog = D.data.L; hwLogT = D.data.t; %#ok<NASGU>
        out = fullfile(rig,'results',['dashboard_' datestr(now,'yyyymmdd_HHMMSS') '.mat']); %#ok<TNOW1,DATST>
        save(out,'hwLog','hwLogT'); D.info.Text = ['Saved ' out];
    end

    function loadReplay(src)
        if isstruct(src)                              % run_simple_sim output struct (S.log, S.t)
            S = struct('ctrlLog',src.log,'t',src.t); src = 'simulation output.mat';
        else
            S = load(src);
        end
        if isfield(S,'hwLog')                         % hw_session .mat (whole session; keep the last run)
            t = double(S.hwLogT(:)); L = double(S.hwLog);
            if size(L,1) == 11 && size(L,2) ~= 11, L = L.'; end
            st = L(:,10); k0 = find(st(1:end-1) == 0 & st(2:end) > 0,1,'last');
            if ~isempty(k0), k0 = max(k0 - 100,1); t = t(k0:end); L = L(k0:end,:); end
            label = 'RIG';
        elseif isfield(S,'ctrlLog')                   % simulation output
            L = double(S.ctrlLog); t = (0:size(L,1)-1)'*0.01; label = 'SIMULATION';
            if isfield(S,'t'), t = S.t(:); end
        else
            error('furuta_dashboard: %s has no hwLog or ctrlLog.',src);
        end
        D.data.t = t; D.data.L = L;
        [~,nm,ext] = fileparts(src);
        D.info.Text = sprintf('REPLAY (%s data) of %s%s, %.1f s. Press Play.',label,nm,ext,t(end)-t(1));
        show(t(1),L(1,:));
    end

    function onClose()
        logmsg('window closed (close button)');
        try, stop(D.tmr); delete(D.tmr); catch, end
        if D.live && D.connected
            try, tuneRaw('hwRun = 0;'); catch, end
            try, set_param(D.model,'SimulationCommand','stop'); catch, end
        end
        delete(f);
    end
end

function logmsg(msg)
% console log with time (visible in results/dashboard_console.txt when started from a script)
fprintf('%s %s\n', datestr(now,'HH:MM:SS'), msg); %#ok<TNOW1,DATST>
end

function txt = ctrlInfo(key)
% one-line description of the controller on the board for each key (gains stored in furuta_esp32.slx)
load_system('furuta_esp32'); C = get_param('furuta_esp32','ModelWorkspace').getVariable('C');
switch key
    case '1'
        txt = sprintf('LQR (v2, with arm integral): K = [%.2f %.2f %.1f %.2f], Ki = %.2f  (design_lqr, Q = diag(2.887,0.8,0,0,0.5), R = 1)', C.K_LQR, C.KI_LQR);
    case '2'
        txt = sprintf('Pole placement (v2, with arm integral): K = [%.2f %.2f %.1f %.2f], Ki = %.2f  (design_pp, poles -25.2+/-12.2i, -7.99, -2.10, -0.5)', C.K_PP, C.KI_PP);
    otherwise
        p = C.pid;
        txt = sprintf('PID: arm Kp %.2f Kd %.2f Ki %.2f, pendulum Kp %.1f Kd %.2f', p.KP_ARM, p.KD_ARM, p.KI_ARM, p.KP_PEN, p.KD_PEN);
end
end
