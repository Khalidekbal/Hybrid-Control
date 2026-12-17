function hw_session(varargin)
%HW_SESSION  One long-lived Monitor & Tune (external mode) session on the ESP32, driven by files,
% so commands can be given while the operator is at the rig.
%   hw_session                 connect to the board (loads the app if needed), then loop
%   hw_session('noload',true)  connect to an app already on the board
% Folder Rig/results/hw_session/:
%   cmd.txt     append one MATLAB statement per line; each new line is run in the base workspace,
%               then the model is updated (tunable hwRun / hwMode / hwZero / hwArmCal / hwPenCal).
%               Special lines: 'mark' (restart the min/max window), 'save NAME' (write the logs so
%               far to NAME.mat), 'quit' (stop, save last.mat, exit).
%   status.txt  rewritten every ~0.5 s: newest log and raw rows, and min/max since the last mark.
%   session.txt event log.
% hwRaw = [armCnt penCnt estopPin duty in1 in2]  (after hwArmCal/hwPenCal)
% hwLog = [th0deg dth0 th1deg dth1 refdeg u E pump refRawdeg state mode]
p = inputParser; p.addParameter('noload',false); p.addParameter('maxMinutes',240); p.parse(varargin{:});
o = p.Results;
here = fileparts(mfilename('fullpath')); root = fileparts(here);
d = fullfile(root,'results','hw_session'); if ~isfolder(d), mkdir(d); end
cmdF = fullfile(d,'cmd.txt'); stF = fullfile(d,'status.txt'); evF = fullfile(d,'session.txt');
fclose(fopen(cmdF,'w'));
addpath(root); rig_startup; evalin('base','hw_params;');
m = 'furuta_esp32'; load_system(fullfile(here,[m '.slx']));
set_param(m,'SimulationMode','external');
logev(evF,'connecting (noload=%d)',o.noload);
try
    if ~o.noload
        slbuild(m);                                   % BuildAction 'Build, load and run': flashes COM5
        logev(evF,'build + load done');
        pause(3);                                     % board reboots after the download
    end
    set_param(m,'SimulationCommand','connect'); logev(evF,'connected, status=%s',get_param(m,'SimulationStatus'));
    set_param(m,'SimulationCommand','start');
catch e
    logev(evF,'ERROR at connect: %s',getReport(e,'basic','hyperlinks','off')); rethrow(e);
end
logev(evF,'started, status=%s',get_param(m,'SimulationStatus'));
nDone = 0; markT = 0; t0 = tic;
while toc(t0) < o.maxMinutes*60
    pause(0.5);
    st = get_param(m,'SimulationStatus');
    % ---- commands
    L = readlines(cmdF); L = L(strlength(strtrim(L))>0);
    for k = nDone+1:numel(L)
        c = strtrim(char(L(k)));
        logev(evF,'cmd: %s',c);
        try
            if strcmp(c,'quit')
                finish(m,d,'last'); logev(evF,'quit'); return
            elseif strcmp(c,'mark')
                [~,tl] = latest(m); markT = tl;
            elseif startsWith(c,'save ')
                savelogs(m,d,strtrim(c(6:end)));
            else
                evalin('base',c); set_param(m,'SimulationCommand','update');
            end
        catch e
            logev(evF,'ERROR %s',e.message);
        end
    end
    nDone = numel(L);
    % ---- status
    try
        [S,tl] = latest(m);
        f = fopen(stF,'w');
        fprintf(f,'%s  sim=%s  tBoard=%.2f  markT=%.2f\n',datestr(now,'HH:MM:SS'),st,tl,markT); %#ok<TNOW1,DATST>
        if ~isempty(S.raw)
            fprintf(f,'raw now   arm %8.0f pen %8.0f estop %g duty %g in1 %g in2 %g\n',S.raw(end,:));
            w = S.rawT >= markT;
            if any(w)
                r = S.raw(w,:);
                fprintf(f,'raw mark  arm min %8.0f max %8.0f | pen min %8.0f max %8.0f | estop max %g | duty max %g | in1 max %g in2 max %g\n', ...
                    min(r(:,1)),max(r(:,1)),min(r(:,2)),max(r(:,2)),max(r(:,3)),max(r(:,4)),max(r(:,5)),max(r(:,6)));
            end
        end
        if ~isempty(S.log)
            fprintf(f,'log now   th0 %7.2f dth0 %7.2f th1 %8.2f dth1 %7.2f ref %6.2f u %6.2f E %7.4f state %g mode %g\n', ...
                S.log(end,[1 2 3 4 5 6 7 10 11]));
            w = S.logT >= markT;
            if any(w)
                g = S.log(w,:);
                fprintf(f,'log mark  th0 min %7.2f max %7.2f | th1 min %8.2f max %8.2f | u min %6.2f max %6.2f | states %s\n', ...
                    min(g(:,1)),max(g(:,1)),min(g(:,3)),max(g(:,3)),min(g(:,6)),max(g(:,6)),mat2str(unique(g(:,10))'));
            end
        end
        fclose(f);
    catch e
        f = fopen(stF,'w'); fprintf(f,'%s  sim=%s  status error: %s\n',datestr(now,'HH:MM:SS'),st,e.message); fclose(f); %#ok<TNOW1,DATST>
    end
    if strcmp(st,'stopped'), logev(evF,'simulation stopped by itself'); savelogs(m,d,'last'); return, end
end
finish(m,d,'last');
end

function [S,tl] = latest(m)
S = struct('raw',[],'rawT',[],'log',[],'logT',[]); tl = 0;
run = Simulink.sdi.getCurrentSimulationRun(m);
if isempty(run), return, end
[S.raw,S.rawT] = grab(run,'hwRawSig',6);
[S.log,S.logT] = grab(run,'hwLogSig',11);
if ~isempty(S.rawT), tl = S.rawT(end); end
end

function [X,t] = grab(run,name,n)
X = []; t = [];
ids = run.getAllSignalIDs;
for k = 1:numel(ids)
    s = Simulink.sdi.getSignal(ids(k));
    if strcmp(s.Name,name) && ~isempty(s.Values)          % one signal, n columns
        v = s.Values; t = v.Time; D = double(squeeze(v.Data));
        if size(D,1) == n && size(D,2) == numel(t), D = D.'; end   % n x N -> N x n
        X = D; return
    end
end
cols = cell(1,n);                                           % or split into channels name(k)
for k = 1:numel(ids)
    s = Simulink.sdi.getSignal(ids(k));
    tok = regexp(s.Name,['^' name '\((\d+)\)$'],'tokens','once');
    if ~isempty(tok), c = str2double(tok{1}); v = s.Values; cols{c} = double(v.Data(:)); t = v.Time; end
end
if all(~cellfun(@isempty,cols)), nmin = min(cellfun(@numel,cols)); X = cell2mat(cellfun(@(c) c(1:nmin),cols,'uni',0)); t = t(1:nmin); end
end

function savelogs(m,d,name)
[S,~] = latest(m); hwRaw = S.raw; hwRawT = S.rawT; hwLog = S.log; hwLogT = S.logT; %#ok<NASGU>
save(fullfile(d,[name '.mat']),'hwRaw','hwRawT','hwLog','hwLogT');
end

function finish(m,d,name)
try, savelogs(m,d,name); catch, end
try, set_param(m,'SimulationCommand','stop'); catch, end
try, set_param(m,'SimulationCommand','disconnect'); catch, end
end

function logev(f,fmt,varargin)
h = fopen(f,'a'); fprintf(h,['%s ' fmt '\n'],datestr(now,'HH:MM:SS.FFF'),varargin{:}); fclose(h); %#ok<TNOW1,DATST>
end
