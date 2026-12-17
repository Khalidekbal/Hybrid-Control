"""Scan 2: LQR-like structure: pendulum complex pair (wn, zeta) + fast real pole p3 + slow arm real pole p4."""
import itertools, numpy as np
from pp_design import design, pair, worst, rho, loop_modes, K_LQR
rows = []
for wn, z, p3, p4 in itertools.product((16, 18, 20, 22, 25, 28), (0.5, 0.6, 0.7, 0.8, 0.9), (-8, -10, -13.5, -18, -25), (-1.5, -2.1, -3, -4)):
    K = design(pair(wn, z) + [p3, p4])
    if K[3] < 1.6:
        continue
    zm, fz = loop_modes(K)
    rows.append((zm, fz, worst(K), rho(K), wn, z, p3, p4, K))
rows.sort(key=lambda r: -r[0])
print("LQR baseline loop zeta_min %.2f @ %.2f Hz, worst %.4f" % (*loop_modes(K_LQR), worst(K_LQR)))
for r in rows[:30]:
    print(f"zeta_min {r[0]:.2f} @ {r[1]:.2f} Hz  worst {r[2]:.4f} nom {r[3]:.4f}  wn {r[4]} z {r[5]} p3 {r[6]} p4 {r[7]}  K [{', '.join(f'{k:.2f}' for k in r[8])}]")
