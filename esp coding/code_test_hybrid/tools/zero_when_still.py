"""Send 'z' only when the pendulum hangs still (z defines the current pendulum angle as -180 deg).
Reads the newest IDLE status lines from the running furuta_serial session log.
Usage: python zero_when_still.py [timeout_s]"""
import glob, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
timeout = float(sys.argv[1]) if len(sys.argv) > 1 else 30.0
pat = re.compile(r"\[IDLE\|\w+\] th0:\s*(-?[\d.]+) deg \| th1:\s*(-?[\d.]+) deg \| dth1:\s*(-?[\d.]+)")
t_end = time.time() + timeout
while True:
    log = max(glob.glob(os.path.join(HERE, "logs", "session_*.log")), key=os.path.getmtime)
    with open(log, encoding="utf-8", errors="replace") as f:
        lines = f.readlines()[-40:]
    rows = [tuple(map(float, m.groups())) for m in map(pat.search, lines) if m][-8:]
    if len(rows) >= 8:
        th1 = [r[1] for r in rows]
        spread = max(abs(((a - th1[0]) + 180) % 360 - 180) for a in th1)
        if spread < 0.3 and max(abs(r[2]) for r in rows) < 0.03:
            break
    if time.time() > t_end:
        print("NOT ZEROED: pendulum still moving after %.0f s (last th1 %s)" % (timeout, rows[-1][1] if rows else "?"))
        sys.exit(1)
    time.sleep(0.5)
print("pendulum still (spread %.2f deg) -> sending z" % spread)
subprocess.run([sys.executable, os.path.join(HERE, "furuta_serial.py"), "send", "z"], check=True)
