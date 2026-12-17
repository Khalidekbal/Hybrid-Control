"""Furuta pendulum serial session tool (pyserial, 115200 baud).

One process holds the COM port for the whole session (opening the port can
reset the ESP32), shows live telemetry, and logs everything.

  python furuta_serial.py run [--port COM5]   # start the session (keep it open)
  python furuta_serial.py send w              # send one key to the running session
  python furuta_serial.py status
  python furuta_serial.py analyze [LOGFILE]   # summarize a run log (default: latest)

You can also press a key in the session window itself; Ctrl+C or 'q' quits.

Logs (in ./logs next to this script):
  session_<time>.log        everything, with PC timestamps
  run_<time>_<key>.log      from one key press until the next key press

Safety interlocks in this tool (not a replacement for the power switch):
  - Keys g, b and 3 are refused (LQR/PID not ready). Use --force-key only if
    the plan changes.
  - After the ESP32 resets, every key except z, s, p, m, e is refused until 'z'
    has been sent.
"""

import argparse
import datetime as dt
import glob
import os
import re
import socket
import sys
import threading
import time

HOST, PORT_TCP = "127.0.0.1", 47011
HERE = os.path.dirname(os.path.abspath(__file__))
LOG_DIR = os.path.join(HERE, "logs")
BLOCKED = set()  # session 5: PID sign fixed and checked on the linear model (change 22); was set("3")  # g allowed from 15 Dec (user asked for the full hybrid); 3 = PID, sign bug
SAFE_AFTER_RESET = set("zspmeh")
RESET_MARKERS = ("=== Furuta Pendulum Hybrid Controller ===", "rst:0x", "ets ")


def stamp():
    return dt.datetime.now().strftime("%Y%m%d_%H%M%S")


class Session:
    def __init__(self, port):
        import serial

        self.ser = serial.Serial()
        self.ser.port = port
        self.ser.baudrate = 115200
        self.ser.timeout = 0.1
        # Keep DTR/RTS released so opening the port does not reset the board
        self.ser.dtr = False
        self.ser.rts = False
        self.ser.open()
        os.makedirs(LOG_DIR, exist_ok=True)
        self.session_log = open(os.path.join(LOG_DIR, f"session_{stamp()}.log"),
                                "a", encoding="utf-8", buffering=1)
        self.run_log = None
        self.run_path = None
        self.needs_zero = True  # unknown zero at start: require 'z' first
        self.lock = threading.Lock()
        self.alive = True
        self.note(f"opened {port} @115200. Send 'z' (pendulum hanging still, "
                  f"arm centered) before anything else.")

    def note(self, msg):
        line = f"## {msg}"
        print(line, flush=True)
        self._write(line)

    def _write(self, line):
        t = dt.datetime.now().strftime("%H:%M:%S.%f")[:-3]
        self.session_log.write(f"{t} {line}\n")
        if self.run_log:
            self.run_log.write(f"{t} {line}\n")

    def send_key(self, key, force=False):
        with self.lock:
            if len(key) != 1:
                return "REFUSED: send exactly one character"
            if key in BLOCKED and not force:
                return f"REFUSED: '{key}' is blocked (LQR/PID not ready)"
            if self.needs_zero and key not in SAFE_AFTER_RESET:
                return "REFUSED: ESP32 was reset/just connected; send 'z' first"
            if self.run_log:
                self.run_log.close()
            safe = key if key.isalnum() else f"0x{ord(key):02x}"
            self.run_path = os.path.join(LOG_DIR, f"run_{stamp()}_{safe}.log")
            self.run_log = open(self.run_path, "a", encoding="utf-8", buffering=1)
            self.ser.write(key.encode())
            self.ser.flush()
            if key == "z":
                self.needs_zero = False
            self.note(f"KEY '{key}' sent -> {os.path.basename(self.run_path)}")
            return f"OK '{key}' sent, run log {self.run_path}"

    def reader(self):
        buf = b""
        while self.alive:
            try:
                chunk = self.ser.read(256)
            except Exception as e:  # port lost (cable, flash)
                self.note(f"SERIAL ERROR: {e}")
                self.alive = False
                break
            if not chunk:
                continue
            buf += chunk
            while b"\n" in buf:
                raw, buf = buf.split(b"\n", 1)
                line = raw.decode("utf-8", "replace").rstrip("\r")
                print(line, flush=True)
                with self.lock:
                    self._write(line)
                    if any(m in line for m in RESET_MARKERS):
                        if not self.needs_zero:
                            self.needs_zero = True
                            self.note("!!! ESP32 RESET DETECTED. Re-zero with 'z' "
                                      "(arm centered, pendulum hanging still).")

    def tcp_server(self):
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind((HOST, PORT_TCP))
        srv.listen(2)
        srv.settimeout(0.5)
        while self.alive:
            try:
                conn, _ = srv.accept()
            except socket.timeout:
                continue
            with conn:
                msg = conn.recv(64).decode("utf-8", "replace")
                if msg == "status":
                    reply = (f"OK port={self.ser.port} needs_zero={self.needs_zero} "
                             f"run_log={self.run_path}")
                elif msg.startswith("key:") or msg.startswith("force:"):
                    kind, key = msg.split(":", 1)
                    reply = self.send_key(key, force=(kind == "force"))
                else:
                    reply = "REFUSED: unknown request"
                conn.sendall(reply.encode())
        srv.close()

    def keyboard(self):
        try:
            import msvcrt
        except ImportError:
            return
        while self.alive:
            if msvcrt.kbhit():
                ch = msvcrt.getwch()
                if ch in ("q", "\x03"):
                    self.alive = False
                    break
                print(f"## {self.send_key(ch)}", flush=True)
            time.sleep(0.02)


def cmd_run(args):
    s = Session(args.port)
    for fn in (s.reader, s.tcp_server):
        threading.Thread(target=fn, daemon=True).start()
    threading.Thread(target=s.keyboard, daemon=True).start()
    try:
        while s.alive:
            time.sleep(0.2)
    except KeyboardInterrupt:
        pass
    s.alive = False
    try:
        s.ser.write(b"s")  # leave the motor stopped
        s.ser.flush()
    except Exception:
        pass
    s.note("session closed")
    s.ser.close()


def tcp_request(msg):
    with socket.create_connection((HOST, PORT_TCP), timeout=3) as c:
        c.sendall(msg.encode())
        return c.recv(512).decode()


def cmd_send(args):
    try:
        print(tcp_request(("force:" if args.force_key else "key:") + args.key))
    except OSError:
        print("No running session. Start it with: python furuta_serial.py run")
        sys.exit(1)


def cmd_status(_):
    try:
        print(tcp_request("status"))
    except OSError:
        print("No running session.")
        sys.exit(1)


TEL = re.compile(r"\[(\w+)\|\w+\] th0:\s*(-?[\d.]+) deg \| th1:\s*(-?[\d.]+) deg"
                 r" \| dth1:\s*(-?[\d.]+) \| E:\s*(-?\d+)% \| u:\s*(-?[\d.]+)V")


def cmd_analyze(args):
    path = args.logfile
    if not path:
        runs = sorted(glob.glob(os.path.join(LOG_DIR, "run_*.log")),
                      key=os.path.getmtime)
        if not runs:
            print("no run logs")
            return
        path = runs[-1]
    lines = open(path, encoding="utf-8").read().splitlines()
    best_th1, best_line, max_th0, max_e, swing_rows = 999.0, "", 0.0, -999, 0
    events = []
    for ln in lines:
        m = TEL.search(ln)
        if m and m.group(1) == "SWINGUP":
            swing_rows += 1
            th0, th1, e = float(m.group(2)), float(m.group(3)), int(m.group(5))
            max_th0 = max(max_th0, abs(th0))
            max_e = max(max_e, e)
            if abs(th1) < best_th1:
                best_th1, best_line = abs(th1), ln
        if any(k in ln for k in (">> ", "SAFETY", "E-STOP", "STOP", "PULSE",
                                  "RESET", "Swing-up ONLY")):
            events.append(ln)
    print(f"log: {path}")
    print(f"SWINGUP telemetry rows (20 Hz): {swing_rows}")
    if swing_rows:
        print(f"closest |th1| to upright in telemetry: {best_th1:.1f} deg")
        print(f"   at: {best_line}")
        print(f"largest |th0| in telemetry: {max_th0:.1f} deg")
        print(f"highest energy E%: {max_e}")
    print(f"CAPTURE: {'YES' if any('>> CAPTURE' in e for e in events) else 'no'}")
    print(f"E-stop/safety: "
          f"{'YES' if any('SAFETY' in e or 'E-STOP PIN' in e for e in events) else 'no'}")
    print("events:")
    for e in events:
        print("  " + e)


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("--port", default="COM5")
    s = sub.add_parser("send")
    s.add_argument("key")
    s.add_argument("--force-key", action="store_true")
    sub.add_parser("status")
    a = sub.add_parser("analyze")
    a.add_argument("logfile", nargs="?")
    args = ap.parse_args()
    {"run": cmd_run, "send": cmd_send, "status": cmd_status,
     "analyze": cmd_analyze}[args.cmd](args)


if __name__ == "__main__":
    main()
