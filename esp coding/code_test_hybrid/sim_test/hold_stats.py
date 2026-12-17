"""Per-5 s stats of every STABILIZE stretch in a run log: pend/arm rms, arm mean, wobble Hz, |u| mean, settle."""
import sys, numpy as np
lines = open(sys.argv[1], encoding="utf-8", errors="ignore").read().splitlines()
st, cur = [], None
for l in lines:
    if "SWINGUP -> STABILIZE" in l: cur = []
    elif cur is not None and ("STABILIZE -> SWINGUP" in l or "SAFETY" in l or "STOP" in l):
        st.append(cur); cur = None
    elif cur is not None and "D," in l:
        try: cur.append([float(x) for x in l.split("D,")[1].split(",")[:7]])
        except ValueError: pass
if cur: st.append(cur)
for i, r in enumerate(st, 1):
    a = np.array(r); t = (a[:, 0] - a[0, 0]) / 1000
    print(f"stretch {i}: {t[-1]:.1f} s, catch th1 {a[0,3]:.1f} dth1 {a[0,4]:.2f}")
    ok = (np.abs(a[:, 3]) < 3) & (np.abs(a[:, 1]) < 15)
    settle = next((t[k] for k in range(len(t)) if ok[k:k + 100].all() and k + 100 <= len(t)), None)
    print(f"  settle (|th1|<3, |th0|<15 for 1 s): {settle}")
    m = t > 2
    if m.sum() > 200:
        x = a[m, 3] - a[m, 3].mean(); f = np.fft.rfftfreq(len(x), 0.01); P = np.abs(np.fft.rfft(x)); P[f < 0.3] = 0
        print(f"  after 2 s: pend mean {a[m,3].mean():.2f} rms {np.sqrt(np.mean(a[m,3]**2)):.2f}, arm mean {a[m,1].mean():.2f} "
              f"rms {np.sqrt(np.mean(a[m,1]**2)):.2f}, wobble {f[P.argmax()]:.2f} Hz, |u| mean {np.abs(a[m,6]).mean():.2f} V")
    for t0 in np.arange(0, t[-1], 5):
        w = (t >= t0) & (t < t0 + 5)
        if w.sum() > 50:
            print(f"   {t0:4.0f}-{t0+5:.0f} s: pend rms {np.sqrt(np.mean(a[w,3]**2)):.2f} arm rms {np.sqrt(np.mean(a[w,1]**2)):.1f} arm range {a[w,1].min():.0f}..{a[w,1].max():.0f}")
