"""LQR design on the rig-fitted model (15 Dec 2026 hardware logs).
States x = [th0, dth0, th1, dth1] (rad, rad/s), th1 = 0 upright; input u = volts above the
motor dead band (the dead band is assumed compensated). Controller u = -K x, at 5 ms.
Checks each design with the firmware velocity filter (VEL_LPF_ALPHA 0.18) and encoder
differencing in the loop, across +/-25% motor gain, +/-25% damping, +/-15% coupling, +/-5% w0sq.
"""
import itertools
import sys

import numpy as np
import scipy.linalg as L

TS, ALPHA = 0.005, 0.18
NOM = dict(Bu=78.3, a=19.9, w2=107.6, Kp=0.70, bp=0.2)


def model(Bu, a, w2, Kp, bp):
    A = np.array([[0, 1, 0, 0], [0, -a, 0, 0], [0, 0, 0, 1], [0, -Kp * a, w2, -bp]], float)
    B = np.array([[0], [Bu], [0], [Kp * Bu]], float)
    return A, B


def c2d(A, B):
    M = L.expm(np.block([[A, B], [np.zeros((1, 5))]]) * TS)
    return M[:4, :4], M[:4, 4:]


def dlqr(Q, R, p=NOM):
    Ad, Bd = c2d(*model(**p))
    P = L.solve_discrete_are(Ad, Bd, Q, R)
    return np.linalg.solve(R + Bd.T @ P @ Bd, Bd.T @ P @ Ad)[0]


def closed_loop_radius(K, p, delay=0):
    """Spectral radius with the firmware estimator: positions read each tick, velocity =
    low-pass of (pos[k]-pos[k-1])/Ts. Augmented state z = [x, pos0[k-1], pos1[k-1], v0f, v1f, u_prev*delay]."""
    Ad, Bd = c2d(*model(**p))
    n = 9 if delay else 8
    # build z[k+1] = F z[k]
    F = np.zeros((n, n))
    # filtered velocities at k: v = (1-a) v_prev + a*(pos[k]-pos[k-1])/Ts
    # control u[k] = -(K0 th0 + K1 v0 + K2 th1 + K3 v1)
    # express v[k] in terms of z[k]: we keep v as the value computed at step k (already includes pos[k])
    # z = [th0, w0, th1, w1, p0prev, p1prev, v0, v1, (uprev)]
    Ku = np.zeros(n)
    Ku[0], Ku[2], Ku[6], Ku[7] = -K[0], -K[2], -K[1], -K[3]
    if delay:
        uvec = np.zeros(n); uvec[8] = 1.0
    else:
        uvec = Ku
    F[:4, :4] = Ad
    F[:4, :] += Bd @ uvec[None, :]
    # previous positions become current positions
    F[4, 0] = 1.0
    F[5, 2] = 1.0
    # v_next = (1-a) v + a/Ts * (pos_next - pos)   with pos_next = rows 0 / 2 of F
    for vi, pi, ppi in ((6, 0, 4), (7, 2, 5)):
        F[vi, :] = ALPHA / TS * F[pi, :]
        F[vi, pi] -= ALPHA / TS
        F[vi, vi] += 1 - ALPHA
    if delay:
        F[8, :] = Ku
    return max(abs(np.linalg.eigvals(F)))


def robustness(K, delay=0):
    worst = 0.0
    for fBu, fa, fKp, fw in itertools.product((.75, 1, 1.25), (.75, 1, 1.25), (.85, 1, 1.15), (.95, 1, 1.05)):
        p = dict(NOM, Bu=NOM["Bu"] * fBu, a=NOM["a"] * fa, Kp=NOM["Kp"] * fKp, w2=NOM["w2"] * fw)
        worst = max(worst, closed_loop_radius(K, p, delay))
    return worst


def gain_margin(K):
    lo = hi = None
    for g in np.arange(0.2, 4.01, 0.05):
        st = closed_loop_radius(K * g, NOM) < 1
        if st and lo is None:
            lo = g
        if st:
            hi = g
    return lo, hi


if __name__ == "__main__":
    A, B = model(**NOM)
    print("A =", np.round(A, 2).tolist())
    print("B =", np.round(B.ravel(), 2).tolist())
    print("open-loop poles", np.round(np.linalg.eigvals(A), 2))
    designs = [
        ("handoff Q, R", [2, .05, 20, .2], .05),
        ("R x4", [2, .05, 20, .2], .2),
        ("R x10", [2, .05, 20, .2], .5),
        ("arm x5, R x4", [10, .05, 20, .2], .2),
        ("pend x5, R x4", [2, .05, 100, .5], .2),
    ]
    for name, q, r in designs:
        K = dlqr(np.diag(q), np.array([[r]]))
        print(f"{name:16s} K = [{', '.join(f'{k:7.3f}' for k in K)}]  "
              f"rho nominal {closed_loop_radius(K, NOM):.4f} (with 1-tick delay {closed_loop_radius(K, NOM, 1):.4f})  "
              f"worst over grid {robustness(K):.4f} / delayed {robustness(K, 1):.4f}  gain range {gain_margin(K)}")
    print("old firmware K [-1.5,-0.8,22,2.2]: rho", round(closed_loop_radius(np.array([-1.5, -0.8, 22, 2.2]), NOM), 4))
    print("handoff K [-5.5,-2.75,81,8.3]: rho", round(closed_loop_radius(np.array([-5.5, -2.75, 81, 8.3]), NOM), 4))
