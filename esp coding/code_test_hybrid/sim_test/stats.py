import sys,re,numpy as np
L=[dict(re.findall(r'(\w+)=(-?[\d.]+)',l)) for l in sys.stdin if l.startswith('R')]
ok=[d for d in L if d['ncap']!='0' and float(d['t'])<19.9]; g=lambda k:np.abs([float(d[k]) for d in ok])
es=sum(d['state']=='3' for d in L)
print(sys.argv[1],f"ok {len(ok)}/{len(L)} estop {es}",end=' ')
if ok: print("t med/95/max %.1f %.1f %.1f | armmax med/max %.0f %.0f | cap th0 med/max %.0f %.0f dth1 med %.1f"%(*np.percentile(g('t'),[50,95,100]),np.median(g('maxarm')),max(float(d['maxarm']) for d in L),np.median(g('th0')),g('th0').max(),np.median(g('dth1'))))
