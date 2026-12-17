"""Fit how late the pendulum responds to the motor-shaft arm motion (rig logs, STABILIZE data).
Pendulum model: a1 = w0sq*sin(th1) + Kp*cos(th1)*a0_seen - bp*w1, with a0_seen = arm accel
(from the logged motor-shaft angle) passed through a pure delay d and a first-order lag tau.
Windows of 0.12 s start from the logged pendulum state. Usage: python fit_lag.py LOG..."""
import sys, math
import numpy as np
from scipy.signal import savgol_filter
w2, Kp, bp = 107.6, 0.70, 0.2
segs = []
for f in sys.argv[1:]:
    rows = [l.split('D,')[1].split(',') for l in open(f, encoding='utf-8') if 'D,' in l]
    A = np.array([[float(x) for x in r[:9]] for r in rows])
    t = (A[:, 0] - A[0, 0]) / 1000
    # split where time jumps (logging only in SWINGUP/STABILIZE)
    cut = np.where(np.diff(t) > 0.015)[0] + 1
    for s in np.split(np.arange(len(t)), cut):
        if len(s) > 40 and np.max(np.abs(A[s, 3])) < 40:  # near-upright segments
            segs.append(A[s])
print(len(segs), "near-upright segments,", sum(len(s) for s in segs), "samples")
def err(d_ms, tau_ms, kp=Kp):
    e = []
    for A in segs:
        th0 = np.radians(A[:, 1]); a0 = savgol_filter(th0, 7, 3, deriv=2, delta=0.01)
        nd = int(round(d_ms / 10))
        a0d = np.r_[np.zeros(nd), a0[:len(a0) - nd]] if nd else a0
        for i0 in range(10, len(A) - 13, 4):
            th1 = math.radians(A[i0, 3]); w1 = A[i0, 4]; seen = a0d[i0]
            for k in range(12):
                tgt = a0d[i0 + k]
                for _ in range(10):
                    if tau_ms > 0: seen += (tgt - seen) * (1e-3 / (tau_ms * 1e-3))
                    else: seen = tgt
                    a1 = w2 * math.sin(th1) + kp * math.cos(th1) * seen - bp * w1
                    w1 += a1 * 1e-3; th1 += w1 * 1e-3
                e.append(math.degrees(th1) - A[i0 + k + 1, 3])
    return math.sqrt(np.mean(np.square(e)))
best = None
for d in (0, 10, 20, 30, 40):
    line = []
    for tau in (0, 10, 20, 40):
        r = err(d, tau); line.append(f"{r:5.2f}")
        if best is None or r < best[0]: best = (r, d, tau)
    print(f"delay {d:2d} ms | tau 0/10/20/40 ms -> rms th1 error deg: {' '.join(line)}")
print("best: rms %.2f deg at delay %d ms, lag tau %d ms" % best)
r0, d, tau = best
for kp in (0.5, 0.6, 0.7, 0.8, 0.9):
    print(f"  with that lag, Kp {kp}: rms {err(d, tau, kp):.2f}")
