function C = furuta_ctrl_params_host
%FURUTA_CTRL_PARAMS_HOST  Host-side helper for furuta_ctrl_const: controller struct + encoder data.
R = furuta_rig_params;
C = R.ctrl;
C.armCPR = R.hw.armCPR;  C.penCPR = R.hw.penCPR;
C.armSign = R.hw.armSign; C.penSign = R.hw.penSign;
C.velAlpha = R.velAlpha;
C.estopTicks = R.hw.estopTicks;
C.minV = R.hw.minV;
% host-side override for design studies (never set during a build): setappdata(0,'furutaCtrlOverride',struct(...))
ov = getappdata(0,'furutaCtrlOverride');
if isstruct(ov)
    fn = fieldnames(ov); for k = 1:numel(fn), C.(fn{k}) = ov.(fn{k}); end
end
end
