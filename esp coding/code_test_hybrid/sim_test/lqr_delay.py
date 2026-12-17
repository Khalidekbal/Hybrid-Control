"""Gains for the rig WITH the measured 20 ms pendulum-coupling delay (fit_lag.py, 15 Dec 2026).
The pendulum feels the motor-shaft arm motion D ms late (gearbox backlash). Firmware structure is
kept: u = -(K0 th0 + K1 v0 + K2 th1 + K3 v1), velocities from the 0.18 low-pass of encoder
differences, 5 ms ticks, dead band assumed compensated. Search K that minimises the worst
closed-loop spectral radius over delay 15/20/25 ms and motor gain +/-25%, coupling +/-15%.
"""
import itertools
import numpy as np
import scipy.linalg as L
from scipy.optimize import minimize

TS, ALPHA = 0.005, 0.18
NOM = dict(Bu=78.3, a=19.9, w2=107.6, Kp=0.70, bp=0.2)


def zoh(A, B):
    n, m = A.shape[0], B.shape[1]
    M = L.expm(np.block([[A, B], [np.zeros((m, n + m))]]) * TS)
    return M[:n, :n], M[:n, n:]


def closed_loop(K, Bu, a, w2, Kp, bp, nd):
    # motor (measured shaft): [th0, w0] <- u[k]
    Am, Bm = zoh(np.array([[0, 1], [0, -a]]), np.array([[0], [Bu]]))
    # delayed arm copy + pendulum: [w0c, th1, w1] <- u[k-nd]
    Ap, Bp = zoh(np.array([[-a, 0, 0], [0, 0, 1], [-Kp * a, w2, -bp]]), np.array([[Bu], [0], [Kp * Bu]]))
    # z = [th0, w0, w0c, th1, w1, p0prev, p1prev, v0f, v1f, u1..und]
    n = 9 + nd
    F = np.zeros((n, n))
    Ku = np.zeros(n)
    Ku[0], Ku[7], Ku[3], Ku[8] = -K[0], -K[1], -K[2], -K[3]  # u[k] = Ku . z
    F[0:2, 0:2] = Am
    F[0:2, :] += Bm @ Ku[None, :]
    F[2:5, 2:5] = Ap
    if nd:
        F[2:5, 9 + nd - 1] += Bp[:, 0]
        F[9, :] = Ku
        for i in range(1, nd):
            F[9 + i, 9 + i - 1] = 1.0
    else:
        F[2:5, :] += Bp @ Ku[None, :]
    F[5, 0] = 1.0
    F[6, 3] = 1.0
    for vi, pi in ((7, 0), (8, 3)):
        F[vi, :] = ALPHA / TS * F[pi, :]
        F[vi, pi] -= ALPHA / TS
        F[vi, vi] += 1 - ALPHA
    return max(abs(np.linalg.eigvals(F)))


def worst(K):
    w = 0.0
    for nd, fb, fk in itertools.product((3, 4, 5), (.75, 1, 1.25), (.85, 1, 1.15)):
        w = max(w, closed_loop(K, NOM["Bu"] * fb, NOM["a"], NOM["w2"], NOM["Kp"] * fk, NOM["bp"], nd))
    return w


if __name__ == "__main__":
    for name, K in (("current firmware", [-1.5, -0.8, 22, 2.2]), ("fitted design (no delay)", [-4.509, -2.085, 49.935, 4.787]),
                    ("handoff", [-5.5, -2.75, 81, 8.3])):
        print(f"{name:26s} K={K}  rho nominal(20 ms) {closed_loop(K, **NOM, nd=4):.4f}  worst {worst(K):.4f}")
    best = None
    for x0 in ([-1.5, -0.8, 22, 2.2], [-1, -0.5, 15, 1.5], [-3, -1.5, 35, 3.5], [-0.5, -0.3, 12, 0.8]):
        r = minimize(lambda k: worst(k), x0, method="Nelder-Mead", options=dict(maxiter=3000, xatol=1e-4, fatol=1e-6))
        print("  start", x0, "->", np.round(r.x, 3).tolist(), "worst rho %.4f" % r.fun)
        if best is None or r.fun < best.fun:
            best = r
    K = best.x
    print("BEST K =", np.round(K, 3).tolist(), "worst rho %.4f, nominal %.4f" % (best.fun, closed_loop(K, **NOM, nd=4)))
    for nd in (0, 2, 4, 6, 8):
        print(f"   delay {nd*5:2d} ms: rho {closed_loop(K, **NOM, nd=nd):.4f}")
