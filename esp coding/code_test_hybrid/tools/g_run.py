"""One hybrid run: send 'g' to the running session, wait, stop with 's' (unless it already
E-stopped), and summarise the swing-up, the captures and every STABILIZE stretch.
Usage: python g_run.py [SECONDS]   (only after the user's yes)"""
import os
import re
import subprocess
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))


def send(k):
    out = subprocess.run([sys.executable, os.path.join(HERE, "furuta_serial.py"), "send", k],
                         capture_output=True, text=True).stdout.strip()
    print(out)
    return out


def main():
    dur = float(sys.argv[1]) if len(sys.argv) > 1 else 40.0
    out = send("g")
    if not out.startswith("OK"):
        sys.exit(1)
    path = out.split("run log ")[-1]
    t0 = time.time()
    while time.time() - t0 < dur:
        time.sleep(0.5)
        if re.search(r"SAFETY|E-STOP", open(path, encoding="utf-8").read()):
            break
    txt = open(path, encoding="utf-8").read()
    if not re.search(r"SAFETY|E-STOP", txt):
        send("s")
        time.sleep(1.0)
        txt = open(path, encoding="utf-8").read()
    lines = txt.splitlines()
    for l in lines:
        if ">> " in l or "STARTED" in l or "SAFETY" in l or "E-STOP" in l:
            print(l)
    # STABILIZE stretches: from each "SWINGUP -> STABILIZE" to the next transition/stop
    stretches, cur = [], None
    for l in lines:
        if "SWINGUP -> STABILIZE" in l:
            cur = []
        elif cur is not None and ("STABILIZE -> SWINGUP" in l or "SAFETY" in l):
            stretches.append((cur, l)); cur = None
        elif cur is not None and "D," in l:
            cur.append([float(x) for x in l.split("D,")[1].split(",")[:9]])
    if cur is not None:
        stretches.append((cur, "stopped with s (still balancing)"))
    total = 0.0
    for i, (rows, end) in enumerate(stretches, 1):
        if not rows:
            print(f"  stretch {i}: no samples, ended: {end.strip()[-70:]}"); continue
        a = np.array(rows); t = (a[:, 0] - a[0, 0]) / 1000; dur_s = t[-1]; total += dur_s
        m = t > 1.0
        tail = (f" | after 1 s: pend rms {np.sqrt(np.mean(a[m,3]**2)):.2f} max {abs(a[m,3]).max():.1f} deg,"
                f" arm rms {np.sqrt(np.mean(a[m,1]**2)):.1f} max {abs(a[m,1]).max():.1f} deg") if m.sum() > 10 else ""
        print(f"  stretch {i}: balanced {dur_s:.1f} s{tail} | ended: {end.strip()[13:90]}")
    print(f"TOTAL balanced {total:.1f} s in {len(stretches)} catch(es); log {os.path.basename(path)}")


if __name__ == "__main__":
    main()
