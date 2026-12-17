"""Fit the pendulum equation  a1 = w0sq*sin(th1) + Kp*cos(th1)*a0 - bp*w1  to 100 Hz logs.
Both angles get the same zero-phase Savitzky-Golay smoothing before differentiation,
so filter lag cannot bias the coupling estimate. Usage: python fit_pendulum.py LOG [LOG ...]"""
import sys
import numpy as np
from scipy.signal import savgol_filter

X, Y = [], []
for f in sys.argv[1:]:
    rows = [l[l.find("D,") + 2:].strip().split(",") for l in open(f, encoding="utf-8") if "D," in l]
    a = np.array([[float(x) for x in r] for r in rows if len(r) >= 9])
    if len(a) < 60:
        continue
    th0, th1 = np.radians(a[:, 1]), np.unwrap(np.radians(a[:, 3]))
    W, P, dt = 11, 3, 0.01
    a0 = savgol_filter(th0, W, P, deriv=2, delta=dt)
    s1 = savgol_filter(th1, W, P, deriv=0)
    w1 = savgol_filter(th1, W, P, deriv=1, delta=dt)
    a1 = savgol_filter(th1, W, P, deriv=2, delta=dt)
    k = slice(W, len(a) - W)
    import os
    lim = float(os.environ.get("TOPDEG", "999"))
    k = np.arange(W, len(a) - W)[np.abs(np.degrees(np.angle(np.exp(1j * s1[W:len(a) - W])))) < lim]
    w0 = savgol_filter(th0, W, P, deriv=1, delta=dt)
    sel = np.abs(np.degrees(s1)) > 0  # all samples
    X.append(np.c_[np.sin(s1[k]), np.cos(s1[k]) * a0[k], -w1[k], -np.tanh(w1[k] / 0.3), np.sin(s1[k]) * np.cos(s1[k]) * w0[k] ** 2])
    Y.append(a1[k])
X, Y = np.vstack(X), np.concatenate(Y)
c, *_ = np.linalg.lstsq(X, Y, rcond=None)
r = Y - X @ c
cov = np.linalg.inv(X.T @ X) * (r @ r) / (len(Y) - X.shape[1])
for n, v, e in zip(["w0sq", "Kp (coupling, model r*w0sq/g = %.3f)" % (0.0573 * 107.6 / 9.81), "bp (viscous 1/s)", "Tp (dry, rad/s^2)", "Kw (centrifugal s*c*w0^2, model 1)"], c, np.sqrt(np.diag(cov))):
    print(f"  {n:42s} {v:8.3f} +/- {e:.3f}")
print(f"  R^2 = {1 - (r @ r) / ((Y - Y.mean()) @ (Y - Y.mean())):.3f}, {len(Y)} samples")
