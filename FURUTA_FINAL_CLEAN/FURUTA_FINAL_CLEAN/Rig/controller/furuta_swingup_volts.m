function [u, S, ref, refRaw] = furuta_swingup_volts(x, S, C)
%FURUTA_SWINGUP_VOLTS  main.c compute_swingup_volts (lines 486-559), change 32, SWING_TP_E = 1.
%   x = [th0 dth0 th1 dth1] (filtered velocities, th1 wrapped, 0 = upright)
%   S = [eHold prevDth1 prevTh1 kickDir whirling stallTicks refFilt pumpScale]
%       (furuta_swingup_start resets all but pumpScale, as main.c start_swingup)
%   u volts (clamped +/-12; full reverse brake beyond 75 deg); ref = low-passed arm target (rad);
%   refRaw = target before the low-pass.  No dead-band compensation in swing-up.
%#codegen
if nargin < 3, C = furuta_ctrl_const; end
th0 = x(1); dth0 = x(2); th1 = x(3); dth1 = x(4);
eHold = S(1); prevDth1 = S(2); prevTh1 = S(3); kickDir = S(4);
whirling = S(5); stallTicks = S(6); refFilt = S(7); pumpScale = S(8);

% change 27: turning point -> exact energy; pass over the top -> kinetic energy
if (dth1 > 0) ~= (prevDth1 > 0)
    eHold = cos(th1) - 1;
end
if ((th1 > 0) ~= (prevTh1 > 0)) && abs(th1) < 0.5*pi
    eHold = 0.5*dth1*dth1/C.w0sq;
end
prevDth1 = dth1; prevTh1 = th1;

if abs(abs(th1) - pi) < C.swKickAng && abs(dth1) < C.swKickVel
    % hanging still: step the arm side to side until the pendulum moves
    r = kickDir*C.swKickRad;
    if abs(th0 - r) < C.swKickFlip
        kickDir = -kickDir;
    end
else
    E = eHold;                                         % SWING_TP_E 1
    pump_amp = sqrt(2*C.w0sq*max(E + 2, 0));
    th1_mid = th1 + dth1*0.5*C.swLead;                 % pendulum state SWING_LEAD_S ahead
    dth1_p  = dth1 + C.w0sq*sin(th1_mid)*C.swLead;
    th1_p   = th1 + 0.5*(dth1 + dth1_p)*C.swLead;
    pump = min(max(C.swPumpGain*dth1_p*cos(th1_p)/max(pump_amp, C.swPumpMin), -1), 1);
    E_err = C.swEtarget - E;
    if E < 0
        whirling = 0;
    end
    if whirling < 0.5 && E > C.swWhirlE              % went over the top: pump softer
        whirling = 1;
        pumpScale = max(pumpScale*0.85, 0.4);
        stallTicks = 0;
    elseif whirling < 0.5
        stallTicks = stallTicks + 1;                   % ++stallTicks > SWING_STALL_TICKS
        if stallTicks > C.swStallTicks
            pumpScale = min(pumpScale*1.2, 2.5);
            stallTicks = 0;
        end
    end
    if E_err > 0
        stroke = min(max(C.swStrokeMin + pumpScale*C.swKTP*E_err, C.swStrokeMin), 1);
    else
        stroke = max(C.swKEover*E_err, -C.swStrokeOver);
    end
    if E_err < -C.swOverMinE                           % change 12
        stroke = min(stroke, -C.swStrokeOverMin);
    end
    r = -stroke*pump*C.swArmRad;
end

refRaw = r;
refFilt = refFilt + (C.Ts/(C.swRefTau + C.Ts))*(r - refFilt);
ref = refFilt;
u = C.swKP*(ref - th0) - C.swKD*dth0;
if abs(th0) > C.armBrakeLimit                          % last-ditch brake (never loosen)
    if th0 > 0, u = -C.swMaxV; else, u = C.swMaxV; end
end
u = min(max(u, -C.swMaxV), C.swMaxV);
S = [eHold prevDth1 prevTh1 kickDir whirling stallTicks refFilt pumpScale];
end
