"""Analyze the 100 Hz D,... lines of a [h] swing-up run.
D,ms,th0,dth0,th1,dth1,ref,u,E,pumpScale  (angles in deg, rates in rad/s, E in m*g*l)
Usage: python diag_report.py LOGFILE"""
import math
import sys


def reversals(x):
    return sum(1 for i in range(2, len(x)) if (x[i] - x[i - 1]) * (x[i - 1] - x[i - 2]) < 0)


def main():
    rows = []
    for line in open(sys.argv[1], encoding="utf-8"):
        i = line.find("D,")
        if i < 0:
            continue
        try:
            rows.append([float(v) for v in line[i + 2:].strip().split(",")])
        except ValueError:
            pass
    if not rows:
        print("no D lines (was [h] on?)")
        return
    t = [r[0] for r in rows]
    gaps = sum(1 for a, b in zip(t, t[1:]) if b - a > 15)
    dur = (t[-1] - t[0]) / 1000
    th0 = [r[1] for r in rows]
    ref = [r[5] for r in rows]
    print(f"{len(rows)} samples over {dur:.1f} s, {gaps} gaps > 15 ms")
    print(f"closest |th1| to upright {min(abs(r[3]) for r in rows):.1f} deg, max |th0| "
          f"{max(abs(x) for x in th0):.1f} deg, max E {max(r[7] for r in rows):+.2f} "
          f"(0 = upright), final pumpScale {rows[-1][8]:.2f}")
    print(f"direction reversals/s: ref {reversals(ref) / dur:.1f}, arm {reversals(th0) / dur:.1f}"
          f" (pendulum half-swings about 3.3/s)")
    jumps = [abs(b - a) for a, b in zip(ref, ref[1:])]
    print(f"ref step per 10 ms: median {sorted(jumps)[len(jumps) // 2]:.1f}, 95% "
          f"{sorted(jumps)[int(len(jumps) * .95)]:.1f}, max {max(jumps):.1f} deg")
    if len(rows[0]) > 9:
        raw = [r[9] for r in rows]
        rj = [abs(y - x) for x, y in zip(raw, raw[1:])]
        print(f"raw (unfiltered) ref: reversals/s {reversals(raw) / dur:.1f}, step per 10 ms "
              f"95% {sorted(rj)[int(len(rj) * .95)]:.1f}, max {max(rj):.1f} deg")
    err = [a - b for a, b in zip(th0, ref)]
    print(f"tracking error th0-ref: rms {math.sqrt(sum(e * e for e in err) / len(err)):.1f} deg")
    best = max(range(0, 21), key=lambda L: sum(ref[i - L] * th0[i] for i in range(L, len(th0))))
    print(f"arm follows ref with lag about {best * 10} ms")
    sat = sum(1 for r in rows if abs(r[6]) >= 11.9) / len(rows)
    print(f"voltage saturated {100 * sat:.0f}% of the time")
    print("per second: max|phi| from hanging, E max, ref reversals, arm reversals")
    for s in range(0, len(rows), 100):
        ch = rows[s:s + 100]
        print(f"  {s // 100:2d}  {max(180 - abs(r[3]) for r in ch):6.1f}  {max(r[7] for r in ch):+.2f}"
              f"  {reversals([r[5] for r in ch]):3d}  {reversals([r[1] for r in ch]):3d}")


if __name__ == "__main__":
    main()
