"""Per-run swing-up report from a run_*_w.log: per-second swing size, arm range,
and the arm's phase relative to pendulum velocity (0 = best energy pumping).
Usage: python swing_report.py LOGFILE [w0sq]"""
import math
import re
import sys

PAT = re.compile(r"\[SWINGUP\|\w+\] th0:\s*(-?[\d.]+) deg \| th1:\s*(-?[\d.]+) deg"
                 r" \| dth1:\s*(-?[\d.]+) \| E:\s*(-?\d+)% \| u:\s*(-?[\d.]+)V")


def main():
    path = sys.argv[1]
    w = math.sqrt(float(sys.argv[2]) if len(sys.argv) > 2 else 107.6)
    rows = [[float(x) for x in m.groups()]
            for m in (PAT.search(l) for l in open(path, encoding="utf-8")) if m]
    if not rows:
        print("no SWINGUP rows")
        return
    print("sec  max|phi| from hanging  th0 min/max   E%max  sat%")
    for s in range(0, len(rows), 20):
        ch = rows[s:s + 20]
        phi = max(abs(180 - abs(r[1])) for r in ch)
        u = [abs(r[4]) for r in ch]
        print(f"{s // 20:3d}  {phi:6.1f}                {min(r[0] for r in ch):6.1f}/"
              f"{max(r[0] for r in ch):5.1f}   {max(r[3] for r in ch):4.0f}  "
              f"{100 * sum(x >= 11.9 for x in u) / len(u):4.0f}")
    c1 = c2 = n = 0
    for th0, th1, dth1, _, _ in rows:
        phi = math.radians(((th1 - 180) + 180) % 360 - 180)
        if math.hypot(phi, dth1 / w) < math.radians(15) or abs(phi) > math.radians(100):
            continue
        psi = math.atan2(-dth1 / w, phi)
        c1 += th0 * -math.sin(psi)
        c2 += th0 * math.cos(psi)
        n += 1
    if n:
        print(f"arm fundamental {2 * math.hypot(c1, c2) / n:.1f} deg, phase vs pendulum "
              f"velocity {math.degrees(math.atan2(-c2, c1)):+.0f} deg "
              f"(0 best, + = arm early, - = arm late), from {n} samples")


if __name__ == "__main__":
    main()
