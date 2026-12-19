"""hw_stats.py NAME [detail] : summary of a hw_session run (results/hw_session/NAME.mat). RIG data."""
import sys, os, numpy as np, scipy.io as sio
name = sys.argv[1]; detail = len(sys.argv) > 2
d = sio.loadmat(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'results', 'hw_session', name + '.mat'))
t = d['hwLogT'].ravel(); L = d['hwLog'].astype(float)
st = L[:, 9]
starts = [k for k in range(1, len(st)) if st[k-1] == 0 and st[k] > 0]   # the file holds the whole session:
k0 = starts[-1]; k1 = k0                                                  # take the last run (0 -> active)
while k1 + 1 < len(st) and st[k1 + 1] > 0: k1 += 1
t = t - t[k0]; seg = slice(k0, k1 + 1)
print(f'{name}: mode {L[k0,10]:.0f}, active {t[k1]:.1f} s')
p = None; ev = []
for k in range(k0, k1 + 2 if k1 + 1 < len(t) else k1 + 1):
    if st[k] != p:
        ev.append(k); print(f'  {t[k]:6.2f} s state {st[k]:.0f}  th0 {L[k,0]:6.1f} th1 {L[k,2]:7.1f} dth1 {L[k,3]:6.2f} u {L[k,5]:6.2f}'); p = st[k]
S = (st == 2); S[:k0] = False; S[k1+1:] = False
caps = [k for k in ev if st[k] == 2]
print(f'  first catch {t[caps[0]]:.2f} s' if caps else '  no catch', f'| catches {len(caps)} | time in STABILIZE {S.sum()*0.01:.1f} s')
if S.any():
    # longest hold
    runs = []; k = k0
    while k <= k1:
        if S[k]:
            j = k
            while j <= k1 and S[j]: j += 1
            runs.append((k, j)); k = j
        else: k += 1
    k, j = max(runs, key=lambda r: r[1] - r[0])
    h = slice(k + 100, j) if j - k > 200 else slice(k, j)   # skip the first 1 s (capture transient)
    th1 = L[h, 2]; th0 = L[h, 0]
    print(f'  longest hold {(j-k)*0.01:.1f} s from {t[k]:.1f} s; after its first 1 s: pend rms {np.sqrt(np.mean(th1**2)):.2f} deg, '
          f'arm mean {th0.mean():.1f}, arm rms {np.sqrt(np.mean(th0**2)):.1f} deg, u rms {np.sqrt(np.mean(L[h,5]**2)):.2f} V')
if detail:
    for k in [e for e in ev if st[e] == 1 and e > k0]:
        print(f'  -- before fallback at {t[k]:.2f} s:')
        for q in range(k - 40, k + 1, 4):
            print(f'     {t[q]:6.2f} th0 {L[q,0]:6.1f} dth0 {L[q,1]:6.2f} th1 {L[q,2]:6.1f} dth1 {L[q,3]:6.2f} u {L[q,5]:6.2f} st {st[q]:.0f}')
