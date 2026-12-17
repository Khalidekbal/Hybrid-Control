"""Push (disturbance) run with audible cues. g_run.py is unchanged; this is a separate tool.

Sends 'g' to the running furuta_serial session, waits for the first capture (SWINGUP -> STABILIZE),
then plays cues at fixed times AFTER THAT CAPTURE:
  push time - 2 s : one short high beep   = get ready
  push time       : one long beep         = PUSH NOW
  stop time       : sends 's' (two low beeps)
If the controller is not in STABILIZE at the ready beep or at the push time, or fell/re-caught in between,
the cue is replaced by three short low beeps = DO NOT PUSH, and that push is marked skipped.
An E-stop/SAFETY line ends the run at once (no more cues).

The cue times are printed and saved next to the run log as <runlog>.cues.json (read by sim_test/push_stats.py).

Usage (from tools/, only after the user's "ready", z, h ON and the controller key):
  python push_run.py                       # pushes at +15 +30 +45 s, s at +60 s
  python push_run.py --pushes 15,30,45 --stop 60 --max-wait 60
  python push_run.py --dry                 # NO serial: fake capture after 3 s, cues only (beeps + console)
"""
import argparse
import json
import os
import re
import subprocess
import sys
import time

try:
    import winsound
except ImportError:  # not Windows: print only
    winsound = None

HERE = os.path.dirname(os.path.abspath(__file__))
READY_LEAD = 2.0            # s before each push
BEEP_READY = (1500, 150)    # Hz, ms
BEEP_PUSH = (900, 700)
BEEP_SKIP = (400, 120)
BEEP_STOP = (600, 250)


def beep(f_ms, n=1, gap=0.08):
    f, ms = f_ms
    for i in range(n):
        if winsound:
            winsound.Beep(f, ms)
        else:
            time.sleep(ms / 1000)
        if i < n - 1:
            time.sleep(gap)


def send(k):
    out = subprocess.run([sys.executable, os.path.join(HERE, "furuta_serial.py"), "send", k],
                         capture_output=True, text=True).stdout.strip()
    print(out, flush=True)
    return out


class LogWatch:
    """Follows the run log; tracks the controller state from the '>> Transition' lines."""

    def __init__(self, path):
        self.path, self.pos = path, 0
        self.state, self.capture_line, self.estop = "SWINGUP", None, None
        self.n_trans = 0
        self.d_first_ms, self.d_last_ms, self.th0_seen = None, None, set()

    def poll(self):
        with open(self.path, encoding="utf-8", errors="replace") as f:
            f.seek(self.pos)
            chunk = f.read()
            self.pos = f.tell()
        for l in chunk.splitlines():
            if "D," in l:
                try:
                    v = l.split("D,")[1].split(",")
                    ms, th0 = float(v[0]), float(v[1])
                except (ValueError, IndexError):
                    continue
                if self.d_first_ms is None:
                    self.d_first_ms = ms
                self.d_last_ms = ms
                self.th0_seen.add(th0)
                continue
            if ">> CAPTURE" in l and self.capture_line is None:
                self.capture_line = l.strip()
            m = re.search(r"Transition: (\w+) -> (\w+)", l)
            if m:
                self.state = m.group(2)
                self.n_trans += 1
            if ("SAFETY" in l or "E-STOP" in l) and self.estop is None:
                self.estop = l.strip()


def say(t_rel, msg):
    print(f"[{time.strftime('%H:%M:%S')} cap{t_rel:+6.1f} s] {msg}", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pushes", default="15,30,45", help="push times in s after the capture")
    ap.add_argument("--stop", type=float, default=60.0, help="send s this many s after the capture")
    ap.add_argument("--max-wait", type=float, default=60.0, help="give up (send s) if no capture by then")
    ap.add_argument("--dry", action="store_true", help="no serial at all: fake capture after 3 s")
    a = ap.parse_args()
    pushes = [float(x) for x in a.pushes.split(",") if x.strip()]

    print("Cue plan (times after the capture):")
    for i, p in enumerate(pushes, 1):
        print(f"  push {i}: get-ready beep at +{p - READY_LEAD:.0f} s, PUSH (long beep) at +{p:.0f} s"
              f"  -> tap the PENDULUM near the tip, {'one way' if i % 2 else 'the OTHER way'}")
    print(f"  stop: s at +{a.stop:.0f} s", flush=True)

    watch, path = None, None
    if a.dry:
        print("DRY RUN: no g, no s, nothing sent to the board.", flush=True)
        t_g = time.time()
        while time.time() - t_g < 3.0:
            time.sleep(0.05)
        t_cap = time.time()
        say(0, "(fake) CAPTURE")
    else:
        out = send("g")
        if not out.startswith("OK"):
            sys.exit(1)
        path = out.split("run log ")[-1]
        watch = LogWatch(path)
        t_g = time.time()
        while True:
            time.sleep(0.05)
            watch.poll()
            if watch.estop:
                print("E-STOP/SAFETY before the capture:", watch.estop); sys.exit(2)
            # arm-encoder guard: a working arm moves within ~50 ms of g
            if (watch.d_first_ms is not None and watch.d_last_ms - watch.d_first_ms >= 500
                    and len(watch.th0_seen) <= 1):
                send("s")
                print("ARM ENCODER NOT COUNTING: th0 unchanged 0.5 s after g -> s sent, run aborted"); sys.exit(4)
            if time.time() - t_g > 3.0 and watch.d_first_ms is None:
                send("s")
                print("no D-lines 3 s after g (h OFF?) -> s sent, arm guard cannot run, run aborted"); sys.exit(5)
            if watch.capture_line and watch.state == "STABILIZE":
                t_cap = time.time(); break
            if time.time() - t_g > a.max_wait:
                print(f"no capture in {a.max_wait:.0f} s -> s"); send("s"); sys.exit(3)
        say(0, f"CAPTURE ({t_cap - t_g:.1f} s after g): {watch.capture_line}")

    events = []
    for i, p in enumerate(pushes, 1):
        events.append((p - READY_LEAD, "ready", i))
        events.append((p, "push", i))
    events.append((a.stop, "stop", 0))
    events.sort()
    cues = {"t_capture_pc": t_cap, "t_g_pc": t_g, "dry": a.dry, "pushes": [], "stop_s": a.stop}
    ready_ok, n_at_ready = {}, {}
    for t_ev, kind, i in events:
        while time.time() - t_cap < t_ev:
            time.sleep(0.01)
            if watch:
                watch.poll()
                if watch.estop:
                    break
        if watch and watch.estop:
            say(time.time() - t_cap, f"E-STOP/SAFETY: {watch.estop} -> no more cues")
            break
        rel = time.time() - t_cap
        state = watch.state if watch else "STABILIZE"
        if kind == "ready":
            ready_ok[i] = state == "STABILIZE"
            n_at_ready[i] = watch.n_trans if watch else None
            if state == "STABILIZE":
                say(rel, f"get ready for push {i}"); beep(BEEP_READY)
            else:
                say(rel, f"push {i}: state {state}, NOT balancing -> do not push"); beep(BEEP_SKIP, 3)
        elif kind == "push":
            # push only if balancing at the ready beep AND now AND no fall/re-catch in between
            ok = state == "STABILIZE" and ready_ok.get(i, False) and (not watch or watch.n_trans == n_at_ready.get(i))
            cues["pushes"].append({"n": i, "t_rel_s": round(rel, 3), "state": state, "cued": ok})
            if ok:
                say(rel, f"PUSH {i} NOW"); beep(BEEP_PUSH)
            else:
                say(rel, f"push {i} SKIPPED (state {state})"); beep(BEEP_SKIP, 3)
        else:
            say(rel, "stop")
            if not a.dry:
                send("s")
            beep(BEEP_STOP, 2)

    if path:
        time.sleep(1.0)
        with open(path + ".cues.json", "w") as f:
            json.dump(cues, f, indent=1)
        print("cues saved:", os.path.basename(path) + ".cues.json")
        print("analyse: python ..\\sim_test\\push_stats.py", path)
    else:
        print("dry run cues:", json.dumps(cues["pushes"]))


if __name__ == "__main__":
    main()
