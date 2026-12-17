"""One acceptance-series run: send 'w' to the running session, wait for the end,
print the result and append a row to TUNING_LOG.md.
Usage: python series_run.py SERIES_NUMBER   (only after the user's yes)"""
import glob
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
LOG = os.path.join(HERE, "..", "TUNING_LOG.md")
END = (">> BRAKE", "SAFETY", "E-STOP PIN", "STOP -> IDLE")


def main():
    n = sys.argv[1]
    out = subprocess.run([sys.executable, os.path.join(HERE, "furuta_serial.py"), "send", "w"],
                         capture_output=True, text=True).stdout.strip()
    print(out)
    if not out.startswith("OK"):
        sys.exit(1)
    path = out.split("run log ")[-1]
    for _ in range(50):
        time.sleep(0.5)
        txt = open(path, encoding="utf-8").read()
        if any(k in txt for k in END):
            time.sleep(0.5)
            break
    txt = open(path, encoding="utf-8").read()
    ev = [l for l in txt.splitlines() if ">> " in l or "SAFETY" in l or "E-STOP" in l]
    print("\n".join(ev))
    cap = re.search(r">> CAPTURE t=([\d.]+)s .*armMax=(\d+)", txt)
    tmo = re.search(r">> TIMEOUT closest=([\d.]+) deg from upright armMax=(\d+)", txt)
    estop = "yes" if ("SAFETY" in txt or "E-STOP PIN" in txt) else "no"
    if cap:
        row = f"| {n} | {os.path.basename(path)} | yes | {cap.group(1)} s | {cap.group(2)} | {estop} |"
    elif tmo:
        row = f"| {n} | {os.path.basename(path)} | **no** (closest {tmo.group(1)}) | 20 s | {tmo.group(2)} | {estop} |"
    else:
        row = f"| {n} | {os.path.basename(path)} | **no** (ended early) | - | - | {estop} |"
    subprocess.run([sys.executable, os.path.join(HERE, "add_series_row.py"), LOG, row])
    print("ROW", row)
    d = subprocess.run([sys.executable, os.path.join(HERE, "diag_report.py"), path],
                       capture_output=True, text=True).stdout.splitlines()
    print("\n".join(d[:2]))


if __name__ == "__main__":
    main()
