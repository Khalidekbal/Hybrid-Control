"""hw_go.py MODE SECONDS NAME : one closed-loop run through the live hw_session (hw_session.m).
Zero (arm on its mark, pendulum hanging), select MODE (1 LQR, 2 PP, 3 PID), g, stop after SECONDS, save NAME.mat.
Watchdog on top of the controller's own 85 deg cutoff / 75 deg brake / 50 deg fallback / E-stop:
stop (hwRun = 0) if the arm has not moved 1 deg 1.5 s after g although |u| reached >= 6 V (frozen arm
encoder would make the 85 deg cutoff blind), or if th1 has not changed at all 3 s after g although the arm
moved >= 15 deg (a free pendulum always swings; frozen pendulum encoder = blind controller)."""
import sys, time, re, os
mode = sys.argv[1] if len(sys.argv) > 1 else '3'
secs = float(sys.argv[2]) if len(sys.argv) > 2 else 60
name = sys.argv[3] if len(sys.argv) > 3 else time.strftime('run_%H%M%S')
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'results', 'hw_session')
C, S = os.path.join(D, 'cmd.txt'), os.path.join(D, 'status.txt')
def cmd(s):
    with open(C, 'a') as f: f.write(s + '\n')
def status():
    try: txt = open(S).read()
    except OSError: return None
    num = r'(-?[\d.]+|NaN)'
    m = re.search(r'log mark\s+th0 min\s+'+num+r'\s+max\s+'+num+r'\s+\| th1 min\s+'+num+r'\s+max\s+'+num+r'.*\| u min\s+'+num+r'\s+max\s+'+num, txt)
    n = re.search(r'log now.*state\s+'+num, txt)
    ln = re.search(r'^log now.*$', txt, re.M)
    if not (m and n): return None
    return dict(th0min=float(m[1]), th0max=float(m[2]), th1min=float(m[3]), th1max=float(m[4]), umin=float(m[5]), umax=float(m[6]),
                state=n[1], line=ln[0] if ln else '')
cmd('hwRun = 0;'); cmd(f'hwMode = {mode};'); cmd('hwZero = hwZero + 1;'); time.sleep(1.5)
cmd('mark'); time.sleep(1.2)
cmd('hwRun = 1;'); t0 = time.time(); print(time.strftime('%H:%M:%S'), f'GO mode={mode} for {secs:.0f}s', flush=True)
last = None
while True:
    time.sleep(0.25); el = time.time() - t0; s = status()
    if s is None: continue
    if s['state'] != last:
        print(time.strftime('%H:%M:%S'), f't={el:5.1f}s state={s["state"]} |', s['line'], flush=True); last = s['state']
    if el > 1.5 and s['th0max'] - s['th0min'] < 1 and (s['umax'] >= 6 or s['umin'] <= -6):
        cmd('hwRun = 0;'); print(time.strftime('%H:%M:%S'), 'WATCHDOG: arm did not move', s, '-> STOPPED', flush=True); break
    if el > 3.0 and s['th1max'] - s['th1min'] < 0.01 and s['th0max'] - s['th0min'] >= 15:
        cmd('hwRun = 0;'); print(time.strftime('%H:%M:%S'), 'WATCHDOG: pendulum reading frozen', s, '-> STOPPED', flush=True); break
    if el > secs:
        cmd('hwRun = 0;'); print(time.strftime('%H:%M:%S'), 'time up -> s', flush=True); break
time.sleep(1.0); cmd(f'save {name}'); time.sleep(3)
print(time.strftime('%H:%M:%S'), f'saved {name}.mat'); print(open(S).read())
