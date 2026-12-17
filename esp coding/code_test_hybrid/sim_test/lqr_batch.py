"""Balance test in the rig-fitted simulator (sim_rig) from the real hardware capture states.
Each case: the state is set to a logged CAPTURE state, 'b' (balance only) is pressed, and the
run lasts 8 s. Success = still in STABILIZE at the end. SIMULATION RESULTS ONLY.
Usage: python lqr_batch.py   (edit CONFIGS below)"""
import os
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
SIM = os.path.join(HERE, "sim_rig.exe" if os.name == "nt" else "sim_rig")
STATES = [l.strip() for l in open(os.path.join(HERE, "capture_states.csv")) if l.strip()]
SEEDS = [0] + list(range(101, 110))  # nominal rig + 9 randomised rigs

CONFIGS = [
    ("R x4", "-2.643 -1.373 32.096 3.075"),
    ("handoff Q,R", "-4.509 -2.085 49.935 4.787"),
    ("handoff K", "-5.5 -2.75 81 8.3"),
]


def one(k, dzc, seed, st):
    env = dict(os.environ, K=k, DZC=str(dzc), INIT=st)
    out = subprocess.run([SIM, str(seed), "b", "0", "8"], env=env, capture_output=True, text=True).stdout
    line = [l for l in out.splitlines() if l.startswith("R")][-1]
    d = dict(re.findall(r"(\w+)=(-?[\d.]+)", line))
    return d


def main():
    dzcs = [float(x) for x in os.environ.get("DZCS", "0 4.5 5.5").split()]
    for name, k in CONFIGS:
        for dzc in dzcs:
            jobs = [(k, dzc, s, st) for s in SEEDS for st in STATES]
            with ThreadPoolExecutor(8) as ex:
                res = list(ex.map(lambda j: one(*j), jobs))
            ok = [d for d in res if d["state"] == "2"]
            arm = sorted(float(d["armrms"]) for d in ok)
            mx = max((float(d["maxarm"]) for d in res), default=0)
            print(f"{name:14s} DZC {dzc:3.1f} V: balanced {len(ok):3d}/{len(res)}"
                  + (f"  arm rms median {arm[len(arm)//2]:4.1f} deg" if ok else "")
                  + f"  arm max {mx:3.0f} deg", flush=True)


if __name__ == "__main__":
    main()
