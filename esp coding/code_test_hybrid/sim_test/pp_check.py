import itertools, sys, numpy as np
from pp_design import design, pair, rho, loop_matrix, loop_modes, NOM, K_LQR
cands = {"LQR v4": K_LQR,
         "PP A wn28 z.9 -8 -1.5": design(pair(28, .9) + [-8, -1.5]),
         "PP B wn25 z.9 -8 -1.5": design(pair(25, .9) + [-8, -1.5]),
         "PP C wn28 z.9 -8 -2.1": design(pair(28, .9) + [-8, -2.1])}
for name, K in cands.items():
    bad = []
    for nd, fb, fa, fk, fw in itertools.product((3, 4, 5), (.75, 1, 1.25), (.75, 1, 1.25), (.85, 1, 1.15), (.95, 1, 1.05)):
        p = dict(NOM, Bu=NOM["Bu"] * fb, a=NOM["a"] * fa, Kp=NOM["Kp"] * fk, w2=NOM["w2"] * fw)
        r = rho(K, p, nd)
        if r > 1: bad.append((round(r, 4), nd, fb, fa, fk, fw))
    # motor gain only, 20 ms
    mg = [round(rho(K, dict(NOM, Bu=NOM["Bu"] * f), 4), 4) for f in (.75, 1, 1.25)]
    # linear transient from a capture state th1 10 deg, dth1 -2 rad/s (moving to upright), arm 0
    F = loop_matrix(K, NOM, 4); z = np.zeros(F.shape[0]); z[3] = np.radians(10); z[4] = -2; z[8] = -2; z[6] = z[3] + 2 * .005
    th0, th1 = [], []
    for k in range(600):
        z = F @ z; th0.append(z[0]); th1.append(z[3])
    th0 = np.degrees(th0); th1 = np.degrees(th1)
    st = next((i for i in range(600) if np.all(np.abs(th1[i:]) < 1) and np.all(np.abs(th0[i:]) < 5)), None)
    print(f"{name:24s} K=[{', '.join(f'{k:.2f}' for k in K)}] Bu x.75/1/1.25 rho {mg}  unstable corners {len(bad)}/243"
          f"  e.g. {bad[:2]}  catch: arm peak {np.abs(th0).max():.1f} deg, pend undershoot {th1.min():.1f}, settle {st*0.005 if st else None} s")
