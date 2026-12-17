"""Fit the arm/motor model to 100 Hz swing-up logs (D lines) by output error.

Model (continuous, simulated at 1 ms inside each 10 ms sample):
    dw/dt = Bu * dz(u) - a * w - Tc * tanh(w / 0.05) + Kc * (cos th1 * a1 - sin th1 * w1^2)
    dz(u) = sign(u) * max(|u| - Vd, 0)      (driver drop + dead band)
th1, w1, a1 come from the logged pendulum (a1 from smoothed differences).
Fit windows of 0.3 s that start from the measured arm angle/velocity.
Usage: python fit_motor.py LOG [LOG ...]
"""
import math
import sys

import numpy as np
from scipy.optimize import least_squares

DT = 0.01
WIN = 30


def load(path):
    rows = []
    for line in open(path, encoding="utf-8"):
        i = line.find("D,")
        if i >= 0:
            v = line[i + 2:].strip().split(",")
            if len(v) >= 9:
                rows.append([float(x) for x in v])
    a = np.array(rows)
    if len(a) < 50:
        return None
    t = (a[:, 0] - a[0, 0]) / 1000.0
    th0 = np.radians(a[:, 1])
    th1 = np.radians(a[:, 3])
    w1 = a[:, 4]
    u = a[:, 6]
    # velocity of the arm from positions (central difference), pendulum accel from smoothed w1
    w0 = np.gradient(th0, t)
    k = np.ones(5) / 5
    a1 = np.gradient(np.convolve(w1, k, mode="same"), t)
    return dict(t=t, th0=th0, w0=w0, th1=th1, w1=w1, a1=a1, u=u)


def sim_window(p, d, s):
    Bu, a, Tc, Vd, Kc = p
    th, w = d["th0"][s], d["w0"][s]
    out = np.empty(WIN)
    for k in range(WIN):
        out[k] = th
        i = s + k
        u = d["u"][i]
        uz = math.copysign(max(abs(u) - Vd, 0.0), u)
        cpl = math.cos(d["th1"][i]) * d["a1"][i] - math.sin(d["th1"][i]) * d["w1"][i] ** 2
        for _ in range(10):
            acc = Bu * uz - a * w - Tc * math.tanh(w / 0.05) + Kc * cpl
            w += acc * 0.001
            th += w * 0.001
    return out


def residuals(p, data):
    res = []
    for d in data:
        for s in range(5, len(d["t"]) - WIN - 5, WIN // 2):
            res.append(sim_window(p, d, s) - d["th0"][s:s + WIN])
    return np.concatenate(res)


def main():
    data = [d for d in (load(f) for f in sys.argv[1:]) if d is not None]
    print(f"{len(data)} logs, {sum(len(d['t']) for d in data)} samples")
    p0 = [26.0, 10.0, 5.0, 1.8, 0.0]
    lo = [1.0, 0.0, 0.0, 0.0, -2.0]
    hi = [200.0, 100.0, 200.0, 8.0, 2.0]
    r = least_squares(residuals, p0, bounds=(lo, hi), args=(data,), x_scale=[10, 5, 5, 1, 0.1])
    names = ["Bu (rad/s^2 per V above drop)", "a (1/s)", "Tc (rad/s^2 Coulomb)", "Vd (V)", "Kc (coupling)"]
    J = r.jac
    cov = np.linalg.pinv(J.T @ J) * (r.fun @ r.fun) / max(1, len(r.fun) - len(p0))
    for n, v, e in zip(names, r.x, np.sqrt(np.diag(cov))):
        print(f"  {n:32s} {v:9.3f}  +/- {e:.3f}")
    print(f"  rms position error over 0.3 s windows: {math.degrees(np.sqrt(np.mean(r.fun**2))):.2f} deg")
    Bu, a, Tc, Vd, Kc = r.x
    print(f"  break-away voltage (Vd + Tc/Bu): {Vd + Tc / Bu:.2f} V")
    # model-only check: the 80 ms pulses (arm at rest, pendulum hanging still)
    for V in (3, 4, 5, 6):
        w = th = 0.0
        for _ in range(80):
            uz = max(V - Vd, 0)
            acc = Bu * uz - a * w - Tc * math.tanh(w / 0.05)
            if w == 0 and Bu * uz <= Tc:
                acc = 0
            w += acc * 0.001
            th += w * 0.001
        print(f"  predicted {V} V x 80 ms pulse: arm moves {math.degrees(th):5.1f} deg during the pulse, speed {w:.2f} rad/s at its end")
    np.save("fit_motor_params.npy", r.x)


if __name__ == "__main__":
    main()
