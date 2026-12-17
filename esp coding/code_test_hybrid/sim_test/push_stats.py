"""Push-test analysis of one run log (100 Hz D-lines, 'h' ON).

Usage: python push_stats.py RUNLOG [--cues 15,30,45] [--csv OUT.csv]
Cue times come from RUNLOG.cues.json (written by tools/push_run.py), else --cues (s after the first capture).

Per push (searched from cue-1.5 s to cue+3 s, only while in STABILIZE):
  onset   = first sample where the 30 ms change of dth1 exceeds max(JUMP_MIN, 6 x its pre-push sd)
  (the first 1 s after any capture is excluded from the search)
  dir     = sign of that dth1 change (+ = th1 increasing)
  kick    = peak |th1 - pre-push th1 mean| in the first 0.5 s (how hard the tap was)
  peak |th1|, peak |th0|, peak |u| from the onset until the next push - 2 s (or the end)
  recovery = time from the onset until |th1| < 1 deg AND |th0 - pre-push arm mean| < 5 deg, held 1 s
  fall    = STABILIZE -> SWINGUP inside that window; re-catch = time from the fall to the first capture held >= 3 s
  onset   = the LARGEST 30 ms dth1 jump over the threshold in the window, walked back to where it started
  E-stop  = SAFETY / E-STOP line in the window
Pre-push steady state: from max(capture+2 s, previous push+recovery) to onset-0.3 s: pend rms (sqrt mean th1^2),
pend mean, arm mean, |u| mean, and the fraction of it already inside the recovery band (to show whether the band
is reachable undisturbed).
"""
import argparse
import json
import os
import re
import sys

import numpy as np

JUMP_MIN = 0.8          # rad/s in 30 ms
TH1_BAND, TH0_BAND, HOLD_S = 1.0, 5.0, 1.0


def load(path):
    rows, states, events = [], [], []   # events: (fw_ms, text)
    state, last_ms = "IDLE", None
    for l in open(path, encoding="utf-8", errors="replace"):
        if "D," in l:
            try:
                v = [float(x) for x in l.split("D,")[1].split(",")[:9]]
            except ValueError:
                continue
            rows.append(v); states.append(state); last_ms = v[0]
            continue
        if "STARTED" in l:
            state = "SWINGUP"
        m = re.search(r"Transition: (\w+) -> (\w+)", l)
        if m:
            state = m.group(2)
            events.append((last_ms, "T", m.group(1), m.group(2)))
        if ">> CAPTURE" in l:
            events.append((last_ms, "C", l.strip()[13:], ""))
        if "SAFETY" in l or "E-STOP" in l:
            state = "ESTOP"
            events.append((last_ms, "E", l.strip()[13:], ""))
    a = np.array(rows)
    return a, np.array(states), events


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("--cues", default=None)
    ap.add_argument("--csv", default=None)
    o = ap.parse_args()
    a, st, ev = load(o.log)
    if len(a) == 0:
        sys.exit("no D-lines (was h ON?)")
    t = (a[:, 0] - a[0, 0]) / 1000.0
    th0, dth0, th1, dth1, u = a[:, 1], a[:, 2], a[:, 3], a[:, 4], a[:, 6]
    t_of = lambda ms: (ms - a[0, 0]) / 1000.0
    caps = [t_of(e[0]) for e in ev if e[1] == "T" and e[3] == "STABILIZE"]
    falls = [t_of(e[0]) for e in ev if e[1] == "T" and e[2] == "STABILIZE" and e[3] == "SWINGUP"]
    estops = [(t_of(e[0]) if e[0] is not None else 0.0, e[2]) for e in ev if e[1] == "E"]
    if not caps:
        sys.exit("no capture in this log")
    t_cap = caps[0]
    cj = o.log + ".cues.json"
    if o.cues:
        cues = [float(x) for x in o.cues.split(",")]
    elif os.path.exists(cj):
        cues = [p["t_rel_s"] for p in json.load(open(cj))["pushes"]]
    else:
        cues = [15.0, 30.0, 45.0]
    print(f"{os.path.basename(o.log)}: first capture at {t_cap:.2f} s after g; cues +" + " +".join(f"{c:.1f}" for c in cues))
    print(f"captures at {', '.join(f'{c:.2f}' for c in caps)} s; falls at {', '.join(f'{f:.2f}' for f in falls) or '-'};"
          f" E-stop {'YES ' + str(estops) if estops else 'no'}")

    d30 = np.zeros_like(dth1); d30[3:] = dth1[3:] - dth1[:-3]
    stab = st == "STABILIZE"
    res, prev_end = [], t_cap + 2.0
    for i, c in enumerate(cues):
        tc = t_cap + c
        nxt = t_cap + cues[i + 1] - 2.0 if i + 1 < len(cues) else t[-1]
        pre = stab & (t >= max(prev_end, tc - 10.0)) & (t < tc - 1.5)
        r = {"n": i + 1, "cue_s": c}
        if pre.sum() < 50:
            pre = stab & (t >= tc - 5.0) & (t < tc - 1.5)
        if pre.sum() < 20:
            r["note"] = "not balancing before the cue"; res.append(r); print(f" push {i+1}: {r['note']}"); continue
        thr = max(JUMP_MIN, 6 * np.std(d30[pre]))
        settled = np.ones_like(stab)              # skip the first 1 s after any capture (catch transient)
        for c2 in caps:
            settled &= ~((t >= c2 - 0.05) & (t < c2 + 1.0))
        win = np.where(stab & settled & (t >= tc - 1.5) & (t <= tc + 3.0) & (np.abs(d30) > thr))[0]
        if len(win) == 0:
            r["note"] = f"no push found (threshold {thr:.2f} rad/s per 30 ms)"; res.append(r)
            print(f" push {i+1}: {r['note']}"); continue
        km = win[np.argmax(np.abs(d30[win]))]   # largest jump in the window = the push
        k0 = km
        while k0 > 0 and abs(d30[k0 - 1]) > thr / 2 and stab[k0 - 1]:
            k0 -= 1
        k0 = max(k0 - 3, 0)                       # d30 looks 30 ms back: onset = start of that interval
        t0 = t[k0]
        pre = stab & (t >= max(prev_end, t0 - 10.0)) & (t < t0 - 0.3)
        if pre.sum() < 50:
            pre = stab & (t >= t0 - 5.0) & (t < t0 - 0.3)
        p_mean, a_mean = th1[pre].mean(), th0[pre].mean()
        inband = (np.abs(th1[pre]) < TH1_BAND) & (np.abs(th0[pre] - a_mean) < TH0_BAND)
        r.update(t_onset_s=round(t0 - t_cap, 2), dir="+" if d30[km] > 0 else "-", jump=abs(d30[km]),
                 pre_pend_rms=np.sqrt(np.mean(th1[pre] ** 2)), pre_pend_mean=p_mean, pre_arm_mean=a_mean,
                 pre_u_mean=np.abs(u[pre]).mean(), pre_inband=inband.mean(),
                 pre_stall=bool(np.std(th0[pre]) < 0.3 and np.std(th1[pre]) < 0.2))
        nxt = max(nxt, t0 + 3.0)
        post = (t >= t0) & (t <= nxt)
        early = (t >= t0) & (t <= t0 + 0.5)
        r["kick"] = np.max(np.abs(th1[early] - p_mean))
        r["peak_th1"] = np.max(np.abs(th1[post & stab])) if (post & stab).any() else np.nan
        r["peak_th0"] = np.max(np.abs(th0[post]))
        r["peak_th0_rel"] = np.max(np.abs(th0[post] - a_mean))
        r["peak_u"] = np.max(np.abs(u[post]))
        fl = [f for f in falls if t0 <= f <= nxt]
        r["fall"] = bool(fl)
        r["recatch_s"] = None
        if fl:
            # first re-capture that then held >= 3 s (or to the end of the log)
            for c2 in [c for c in caps if c > fl[0]]:
                nf = [f for f in falls if f > c2]
                if (nf[0] if nf else t[-1] + 3.0) - c2 >= 3.0:
                    r["recatch_s"] = round(c2 - fl[0], 2); break
            r["n_falls"] = len(fl)
        es = [e for e in estops if t0 <= e[0] <= nxt + 2.0]
        r["estop"] = bool(es)
        # recovery: band held HOLD_S, in STABILIZE, after the onset (searched after a fall too)
        ok = (np.abs(th1) < TH1_BAND) & (np.abs(th0 - a_mean) < TH0_BAND) & stab
        idx = np.where(post)[0]
        r["recovery_s"] = None
        n_hold = int(round(HOLD_S * 100))
        run = 0
        for k in idx:
            run = run + 1 if ok[k] else 0
            if run >= n_hold:
                r["recovery_s"] = round(t[k - n_hold + 1] - t0, 2); break
        prev_end = t0 + (r["recovery_s"] or 0) + HOLD_S
        res.append(r)

    print("\n push | onset | dir | kick | pk|th1| | pk|th0| (rel) | pk|u| | recovery | fall (re-catch) | E-stop || pre: pend rms (mean), arm mean, |u| mean, in-band, stall")
    for r in res:
        if "note" in r:
            print(f"  {r['n']}   | {r['note']}"); continue
        rec = f"{r['recovery_s']:.2f} s" if r["recovery_s"] is not None else "none"
        fall = ("YES (" + (f"{r['recatch_s']:.1f} s" if r["recatch_s"] is not None else "no re-catch") + ")") if r["fall"] else "no"
        print(f"  {r['n']}   | {r['t_onset_s']:5.2f} | {r['dir']}   | {r['kick']:4.1f} | {r['peak_th1']:6.1f}  | {r['peak_th0']:5.1f} ({r['peak_th0_rel']:4.1f})  |"
              f" {r['peak_u']:4.1f} | {rec:8} | {fall:15} | {'YES' if r['estop'] else 'no'}    ||"
              f" {r['pre_pend_rms']:.2f} ({r['pre_pend_mean']:+.2f}), {r['pre_arm_mean']:+.1f}, {r['pre_u_mean']:.2f} V,"
              f" {100*r['pre_inband']:.0f}%, {'STALL' if r['pre_stall'] else '-'}")
    if o.csv:
        import csv
        keys = ["n", "cue_s", "t_onset_s", "dir", "kick", "peak_th1", "peak_th0", "peak_th0_rel", "peak_u", "recovery_s",
                "fall", "recatch_s", "estop", "pre_pend_rms", "pre_pend_mean", "pre_arm_mean", "pre_u_mean", "pre_inband",
                "pre_stall", "note"]
        new = not os.path.exists(o.csv)
        with open(o.csv, "a", newline="") as f:
            w = csv.DictWriter(f, fieldnames=["log"] + keys)
            if new:
                w.writeheader()
            for r in res:
                w.writerow({"log": os.path.basename(o.log), **{k: (round(r[k], 3) if isinstance(r.get(k), float) else r.get(k)) for k in keys}})


if __name__ == "__main__":
    main()
