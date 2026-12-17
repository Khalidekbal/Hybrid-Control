"""Pole-placement design for the Furuta rig (session 4, 16 Dec 2026).

Model: rig fit (lqr_rig.py model(), 5 ms ZOH), states x = [th0, dth0, th1, dth1], u = volts
above the motor dead band (dead band compensated in firmware).
Design: place the poles of (Ad - Bd K) with Ackermann's formula on the 4-state model.
Check: the full firmware loop as a linear discrete system:
  - pendulum feels the arm nd ticks late (nd 3/4/5 = 15/20/25 ms coupling lag),
  - velocities = 0.18 low-pass of encoder differences,
  - the firmware 20 ms pendulum predictor (STAB_PRED_STEPS 4, KP 0.70, w0sq 107.6) in the loop,
across +/-25% motor gain, +/-25% arm damping, +/-15% coupling, +/-5% w0sq.
Linear analysis only: no dead band, backlash, friction or saturation.
"""
import itertools
import sys

import numpy as np
import scipy.linalg as L
from scipy.signal import place_poles

TS, ALPHA = 0.005, 0.18
NOM = dict(Bu=78.3, a=19.9, w2=107.6, Kp=0.70, bp=0.2)
PRED_N, PRED_KP, PRED_W2 = 4, 0.70, 107.6
K_LQR = np.array([-1.5, -1.2, 22.0, 2.2])


def model(Bu, a, w2, Kp, bp):
    A = np.array([[0, 1, 0, 0], [0, -a, 0, 0], [0, 0, 0, 1], [0, -Kp * a, w2, -bp]], float)
    B = np.array([[0], [Bu], [0], [Kp * Bu]], float)
    return A, B


def zoh(A, B):
    n, m = A.shape[0], B.shape[1]
    M = L.expm(np.block([[A, B], [np.zeros((m, n + m))]]) * TS)
    return M[:n, :n], M[:n, n:]


def ackermann(Ad, Bd, zpoles):
    n = Ad.shape[0]
    C = np.hstack([np.linalg.matrix_power(Ad, i) @ Bd for i in range(n)])
    coeff = np.real(np.poly(zpoles))  # z^n + a1 z^(n-1) + ... + an
    phi = sum(c * np.linalg.matrix_power(Ad, n - i) for i, c in enumerate(coeff))
    e = np.zeros((1, n)); e[0, -1] = 1
    return (e @ np.linalg.solve(C, phi)).ravel()


def s_poles(K, p=NOM):
    Ad, Bd = zoh(*model(**p))
    z = np.linalg.eigvals(Ad - Bd @ K[None, :])
    return np.log(z.astype(complex)) / TS


def loop_matrix(K, p, nd, pred=True):
    """Closed-loop transition matrix of the firmware loop (see module doc)."""
    Bu, a, w2, Kp, bp = p["Bu"], p["a"], p["w2"], p["Kp"], p["bp"]
    Am, Bm = zoh(np.array([[0, 1], [0, -a]]), np.array([[0], [Bu]]))
    Ap, Bp = zoh(np.array([[-a, 0, 0], [0, 0, 1], [-Kp * a, w2, -bp]]), np.array([[Bu], [0], [Kp * Bu]]))
    # z = [th0 0, w0 1, w0c 2, th1 3, w1 4, p0prev 5, p1prev 6, v0f 7, v1f 8,
    #      hth(k-1..k-4) 9-12, hv(k-1..k-4) 13-16, u(k-1..k-nd) 17..]
    H = 9
    n = 17 + nd
    T = PRED_N * TS
    # control law at step k as a row vector on z
    m_th1 = np.zeros(n); m_th1[3] = 1
    m_w1 = np.zeros(n); m_w1[8] = 1
    if pred:
        m_th1 = m_th1 * (1 + 0.5 * PRED_W2 * T * T)
        m_th1[8] += T
        m_th1[0] += PRED_KP; m_th1[H + 3] -= PRED_KP; m_th1[H + 4 + 3] -= PRED_KP * T
        m_w1 = m_w1.copy(); m_w1[3] += PRED_W2 * T
        m_w1[7] += PRED_KP; m_w1[H + 4 + 3] -= PRED_KP
    Ku = -(K[0] * np.eye(n)[0] + K[1] * np.eye(n)[7] + K[2] * m_th1 + K[3] * m_w1)
    F = np.zeros((n, n))
    F[0:2, 0:2] = Am
    F[0:2, :] += Bm @ Ku[None, :]
    F[2:5, 2:5] = Ap
    if nd:
        F[2:5, 17 + nd - 1] += Bp[:, 0]
        F[17, :] = Ku
        for i in range(1, nd):
            F[17 + i, 17 + i - 1] = 1.0
    else:
        F[2:5, :] += Bp @ Ku[None, :]
    F[5, 0] = 1.0
    F[6, 3] = 1.0
    for vi, pi in ((7, 0), (8, 3)):
        F[vi, :] = ALPHA / TS * F[pi, :]
        F[vi, pi] -= ALPHA / TS
        F[vi, vi] += 1 - ALPHA
    # history shift: hth1 <- th0, hth_i <- hth_{i-1}; hv1 <- v0f, ...
    F[H, 0] = 1.0
    F[H + 4, 7] = 1.0
    for i in range(1, 4):
        F[H + i, H + i - 1] = 1.0
        F[H + 4 + i, H + 4 + i - 1] = 1.0
    return F


def rho(K, p=NOM, nd=4, pred=True):
    return max(abs(np.linalg.eigvals(loop_matrix(K, p, nd, pred))))


def worst(K, nds=(3, 4, 5)):
    w = 0.0
    for nd, fb, fa, fk, fw in itertools.product(nds, (.75, 1, 1.25), (.75, 1, 1.25), (.85, 1, 1.15), (.95, 1, 1.05)):
        p = dict(NOM, Bu=NOM["Bu"] * fb, a=NOM["a"] * fa, Kp=NOM["Kp"] * fk, w2=NOM["w2"] * fw)
        w = max(w, rho(K, p, nd))
    return w


def gain_range(K, nd=4):
    ok = [g for g in np.arange(0.2, 4.001, 0.05) if rho(K * g, NOM, nd) < 1]
    return (round(ok[0], 2), round(ok[-1], 2)) if ok else None


def dominant(K, p=NOM, nd=4):
    """Slowest / least damped closed-loop modes of the full firmware loop, in s-plane terms."""
    z = np.linalg.eigvals(loop_matrix(K, p, nd))
    z = z[np.abs(z) > 0.6]
    s = np.log(z.astype(complex)) / TS
    out = []
    for si in sorted(s, key=lambda v: -v.real)[:6]:
        wn = abs(si); zeta = -si.real / wn if wn else 1
        if si.imag >= 0:
            out.append(f"{si.real:6.1f}{si.imag:+6.1f}j (zeta {zeta:.2f}, {si.imag / 2 / np.pi:.2f} Hz)")
    return out


def loop_modes(K, p=NOM, nd=4):
    """(min damping, its frequency Hz) over loop modes slower than 30 rad/s."""
    z = np.linalg.eigvals(loop_matrix(K, p, nd))
    z = z[np.abs(z) > 0.6]
    s = np.log(z.astype(complex)) / TS
    s = s[np.abs(s) < 30]
    zeta = [(-v.real / abs(v), abs(v.imag) / 2 / np.pi) for v in s if abs(v) > 1e-6]
    return min(zeta) if zeta else (1.0, 0.0)


def design(spoles):
    Ad, Bd = zoh(*model(**NOM))
    z = np.exp(np.array(spoles, complex) * TS)
    K = ackermann(Ad, Bd, z)
    K2 = place_poles(Ad, Bd, z).gain_matrix.ravel()
    assert np.allclose(K, K2, rtol=1e-5, atol=1e-6), (K, K2)
    return K


def pair(wn, zeta):
    return [complex(-zeta * wn, wn * np.sqrt(1 - zeta ** 2)), complex(-zeta * wn, -wn * np.sqrt(1 - zeta ** 2))]


def report(name, K):
    print(f"{name}")
    print(f"  K = [{', '.join(f'{k:.3f}' for k in K)}]")
    sp = s_poles(K)
    print("  4-state model poles (s):", ", ".join(f"{v.real:.1f}{v.imag:+.1f}j" for v in sorted(sp, key=lambda v: v.real)))
    print(f"  firmware loop rho: no lag {rho(K, nd=0, pred=False):.4f} | 20 ms lag, predictor {rho(K):.4f} | "
          f"20 ms lag, no predictor {rho(K, pred=False):.4f}")
    print(f"  worst over grid (15/20/25 ms, Bu +/-25%, a +/-25%, Kp +/-15%, w2 +/-5%): {worst(K):.4f}")
    print(f"  stable gain scaling range (20 ms, predictor): {gain_range(K)}")
    print("  dominant loop modes (20 ms):", "; ".join(dominant(K)))


if __name__ == "__main__":
    A, B = model(**NOM)
    print("open-loop poles (s):", np.round(np.linalg.eigvals(A), 2))
    Ad, Bd = zoh(A, B)
    print("Ad =", np.round(Ad, 5).tolist())
    print("Bd =", np.round(Bd.ravel(), 6).tolist())
    print("controllability rank:", np.linalg.matrix_rank(np.hstack([np.linalg.matrix_power(Ad, i) @ Bd for i in range(4)])))
    report("LQR baseline (hybrid_v4)", K_LQR)
    report("placeholder K_PP", np.array([-1.8, -1.0, 26, 2.6]))
    if len(sys.argv) > 1 and sys.argv[1] == "scan":
        print("\nscan: pendulum pair (wn_p, zeta_p), arm pair (wn_a, zeta_a)")
        rows = []
        for wp, zp, wa, za in itertools.product((12, 14, 16, 18, 20, 24), (0.5, 0.7, 0.9), (2, 3, 4, 6), (0.7, 0.9)):
            K = design(pair(wp, zp) + pair(wa, za))
            zm, fz = loop_modes(K)
            rows.append((worst(K), rho(K), wp, zp, wa, za, K, zm, fz))
        rows.sort(key=lambda r: r[0])
        for r in rows[:40]:
            print(f"  worst {r[0]:.4f} nom {r[1]:.4f} loop zeta_min {r[7]:.2f} @ {r[8]:.2f} Hz  pend wn {r[2]} z {r[3]}  arm wn {r[4]} z {r[5]}  K [{', '.join(f'{k:.2f}' for k in r[6])}]")
