function S = furuta_swingup_start(S)
%FURUTA_SWINGUP_START  main.c start_swingup (lines 300-316): reset the swing-up state, keep the
% learned pumpScale (S(8)). Boot value of S: [-2 0 pi 1 0 0 0 1].
%#codegen
S = [-2, 0, pi, 1, 0, 0, 0, S(8)];
end
