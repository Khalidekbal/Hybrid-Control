function L = load_rig_log(file)
%LOAD_RIG_LOG  Read the 100 Hz D-lines and event lines of an ESP-IDF (or Simulink) run log.
%   D-line columns (main.c:1051): ms, th0 deg, dth0 rad/s, th1 deg, dth1 rad/s, ref deg, u V,
%   E, pumpScale, refRaw deg. Lines are logged only in SWINGUP/STABILIZE.
%   L.t (s from the first D-line), L.th0/L.th1 (rad), L.dth0/L.dth1, L.u, L.E, L.ref (rad),
%   L.seg  : cell of index vectors, contiguous segments (gap > 15 ms splits)
%   L.events: table of '>> ...' lines with time (s, same clock)
txt = fileread(file);
lines = regexp(txt,'\r?\n','split');
D = zeros(numel(lines),10); n = 0;
ev = {}; evms = [];
lastms = NaN;
for k = 1:numel(lines)
    s = lines{k};
    i = strfind(s,'D,');
    if ~isempty(i)
        v = sscanf(s(i(1)+2:end),'%f,');
        if numel(v) >= 9
            n = n + 1; D(n,1:numel(v(1:min(10,end)))) = v(1:min(10,end))'; lastms = v(1);
        end
        continue
    end
    j = strfind(s,'>>');
    if ~isempty(j) && ~isnan(lastms)
        ev{end+1,1} = strtrim(s(j(1)+2:end)); evms(end+1,1) = lastms; %#ok<AGROW>
    end
end
D = D(1:n,:);
L.file = file;
L.ms   = D(:,1);
L.t    = (D(:,1) - D(1,1))/1000;
L.th0  = deg2rad(D(:,2));  L.dth0 = D(:,3);
L.th1  = deg2rad(D(:,4));  L.dth1 = D(:,5);
L.ref  = deg2rad(D(:,6));  L.u    = D(:,7);
L.E    = D(:,8);           L.pumpScale = D(:,9);
cut = [0; find(diff(L.t) > 0.015); n];
L.seg = cell(numel(cut)-1,1);
for k = 1:numel(cut)-1, L.seg{k} = (cut(k)+1:cut(k+1))'; end
L.events = table((evms - D(1,1))/1000, string(ev), 'VariableNames', {'t','text'});
end
