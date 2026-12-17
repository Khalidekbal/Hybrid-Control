"""PID stabilizer design for the Furuta rig (session 5, 16 Dec 2026). LINEAR ANALYSIS, not hardware.

Law (firmware CTRL_PID, after the 20 ms predictor, same sign convention as LQR/PP):
  xi += th1*dt (clamped)
  u = -( KP_ARM*th0 + KD_ARM*dth0 + KP_PEN*th1 + KD_PEN*dth1 + KI_PEN*xi )
so with KI = 0 it is state feedback with K = [KP_ARM, KD_ARM, KP_PEN, KD_PEN].
Plant, ZOH and the full firmware loop (lag, 0.18 velocity filter, predictor) as in pp_design.py;
here the loop is augmented with the integrator state xi.
"""
import itertools
import sys

import numpy as np

from pp_design import NOM, TS, model, zoh, loop_matrix, K_LQR, dominant


def aug5(K, Ki, p=NOM):
    """5-state model x = [th0, dth0, th1, dth1, xi], xi' = th1, closed with the PID (continuous)."""
    A, B = model(**p)
    Aa = np.zeros((5, 5)); Aa[:4, :4] = A; Aa[4, 2] = 1
    Ba = np.vstack([B, [[0]]])
    return Aa, Ba, Aa - Ba @ np.r_[K, Ki][None, :]


def ctrb_rank5(p=NOM):
    Aa, Ba, _ = aug5(np.zeros(4), 0, p)
    C = np.hstack([np.linalg.matrix_power(Aa, i) @ Ba for i in range(5)])
    s = np.linalg.svd(C, compute_uv=False)
    return np.linalg.matrix_rank(C, tol=1e-8 * s[0]), s


def loop_matrix_pid(K, Ki, p, nd, pred=True, on="th1"):
    """Firmware loop with the integrator: extra last state xi(k-1). on = "th1" (predicted pendulum angle) or "th0" (arm angle)."""
    F = loop_matrix(K, p, nd, pred)
    n = F.shape[0]
    # rebuild the predicted-th1 row used by the integrator (same as in loop_matrix)
    from pp_design import PRED_N, PRED_KP, PRED_W2
    H = 9; T = PRED_N * TS
    m = np.zeros(n); m[3] = 1
    if pred:
        m = m * (1 + 0.5 * PRED_W2 * T * T); m[8] += T
        m[0] += PRED_KP; m[H + 3] -= PRED_KP; m[H + 4 + 3] -= PRED_KP * T
    if on == "th0":
        m = np.zeros(n); m[0] = 1
    # u_k = Ku z - Ki (xi_{k-1} + dt m z)
    du = np.r_[-Ki * TS * m, -Ki]            # extra control row on [z, xi]
    G = np.zeros((n + 1, n + 1)); G[:n, :n] = F
    Am, Bm = zoh(np.array([[0, 1], [0, -p["a"]]]), np.array([[0], [p["Bu"]]]))
    _, Bp = zoh(np.array([[-p["a"], 0, 0], [0, 0, 1], [-p["Kp"] * p["a"], p["w2"], -p["bp"]]]),
                np.array([[p["Bu"]], [0], [p["Kp"] * p["Bu"]]]))
    G[0:2, :] += Bm @ du[None, :]
    if nd:
        G[17, :] += du
    else:
        G[2:5, :] += Bp @ du[None, :]
    # velocity filters read the new positions: rows 7, 8 depend on rows 0, 3
    for vi, pi in ((7, 0), (8, 3)):
        G[vi, :] += 0.18 / TS * (G[pi, :] - np.r_[F[pi, :], 0])
    # history rows copy z values already in F: no extra term. Integrator:
    G[n, :n] = TS * m; G[n, n] = 1
    return G


def eig_info(G):
    z = np.linalg.eigvals(G)
    i1 = np.argmin(abs(z - 1))
    rest = np.delete(z, i1)
    return z[i1], max(abs(rest))


GRID = list(itertools.product((3, 4, 5), (.75, 1, 1.25), (.75, 1, 1.25), (.85, 1, 1.15), (.95, 1, 1.05)))


def worst_pid(K, Ki):
    w = 0.0; wn = 0.0
    for nd, fb, fa, fk, fw in GRID:
        p = dict(NOM, Bu=NOM["Bu"] * fb, a=NOM["a"] * fa, Kp=NOM["Kp"] * fk, w2=NOM["w2"] * fw)
        z1, r = eig_info(loop_matrix_pid(K, Ki, p, nd))
        w = max(w, r); wn = max(wn, abs(z1))
    return w, wn


def neutral_offset(K, Ki, th1c, dth1c, dth0c, p=NOM):
    """Invariant of the plant: c = dth1 + bp*th1 - w2*xi - Kp*dth0 is constant for ANY input.
    With xi = 0 at capture, at rest c = -w2*xi_ss, so xi_ss = -c/w2 and the arm settles at
    th0_ss = -Ki*xi_ss/K0 (rad)."""
    c = dth1c + p["bp"] * th1c - p["Kp"] * dth0c
    xi = -c / p["w2"]
    return xi, -Ki * xi / K[0]


def report(name, K, Ki):
    K = np.asarray(K, float)
    print(f"\n{name}: K = [{', '.join(f'{k:.3f}' for k in K)}], KI = {Ki}")
    _, _, Acl = aug5(K, Ki)
    ev = np.linalg.eigvals(Acl)
    print("  5-state continuous poles:", ", ".join(f"{v.real:.2f}{v.imag:+.2f}j" for v in sorted(ev, key=lambda v: v.real)))
    G = loop_matrix_pid(K, Ki, NOM, 4)
    z1, r = eig_info(G)
    print(f"  firmware loop 20 ms: neutral eigenvalue {z1.real:.6f}{z1.imag:+.1e}j, rho of the rest {r:.4f}")
    w, wn = worst_pid(K, Ki)
    print(f"  worst over grid (15/20/25 ms, Bu/a +/-25%, Kp +/-15%, w2 +/-5%): rho {w:.4f}, |neutral| max {wn:.6f}")
    for fb in (0.75, 1.0, 1.25):
        p = dict(NOM, Bu=NOM["Bu"] * fb)
        print(f"    Bu x{fb}: rho {eig_info(loop_matrix_pid(K, Ki, p, 4))[1]:.4f}")
    print("  dominant loop modes (20 ms, KI part ignored):", "; ".join(dominant(K)))
    xi, a = neutral_offset(K, Ki, np.radians(11), -3.0, 0.0)
    print(f"  catch at th1 11 deg, dth1 -3 rad/s: xi settles at {xi:.4f} rad*s -> arm offset {np.degrees(a):+.1f} deg")
    for b_deg in (0.3, 0.5):
        b = np.radians(b_deg)
        print(f"  pendulum zero bias {b_deg} deg: P-term arm offset {np.degrees(K[2] * b / -K[0]):+.1f} deg; "
              f"xi ramps {b:.4f} rad*s per s -> reaches the clamp")


if __name__ == "__main__":
    r, s = ctrb_rank5()
    print("5-state (with xi) controllability rank:", r, " singular values:", np.round(s, 6))
    Aa, Ba, _ = aug5(np.zeros(4), 0)
    print("open-loop 5-state poles:", np.round(np.linalg.eigvals(Aa), 3))
    report("old firmware PID with the sign fixed, KI 10", [-1.5, -0.8, 22.0, 2.2], 10.0)
    report("PD only (= hybrid_v1 LQR)", [-1.5, -0.8, 22.0, 2.2], 0.0)
    report("LQR v4 gains + KI 10", K_LQR, 10.0)
    # check: the OLD (wrong sign) law = state feedback with -K
    Kold = -np.array([-1.5, -0.8, 22.0, 2.2])
    print("\nOLD firmware law (signs reversed), 20 ms loop rho:", round(max(abs(np.linalg.eigvals(loop_matrix(Kold, NOM, 4)))), 3),
          " 4-state poles:", np.round(np.linalg.eigvals(model(**NOM)[0] - model(**NOM)[1] @ Kold[None, :]), 2))
