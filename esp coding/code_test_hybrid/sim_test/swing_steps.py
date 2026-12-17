"""Per half-swing energy change vs pumping stroke in SWINGUP (rig logs).
E at each turning point = cos(th1) - 1 (velocity zero there, no filter error)."""
import sys, math, numpy as np
out=[]
for f in sys.argv[1:]:
    L=open(f,encoding='utf-8').read().splitlines(); st='S'; rows=[]
    for l in L:
        if 'SWINGUP -> STABILIZE' in l: st='B'
        elif 'STABILIZE -> SWINGUP' in l: st='S'
        elif 'D,' in l:
            v=[float(x) for x in l.split('D,')[1].split(',')[:10]]; rows.append(v+[st=='S'])
    A=np.array(rows); th1=np.radians(A[:,3]); d1=A[:,4]; raw=A[:,9]; th0=A[:,1]; sw=A[:,10]>0
    tp=np.where((np.sign(d1[1:])!=np.sign(d1[:-1]))&(np.cos(th1[1:])>-0.2)&sw[1:])[0]+1
    for a,b in zip(tp[:-1],tp[1:]):
        if not sw[a:b].all() or b-a>150: continue
        Ea=math.cos(th1[a])-1; Eb=math.cos(th1[b])-1
        out.append((Ea, Eb-Ea, np.abs(raw[a:b]).max(), np.abs(th0[a:b]).max()))
O=np.array(out); print(len(O),'half swings with both turning points above horizontal')
for lo,hi in ((0,3),(3,6),(6,9),(9,13),(13,20),(20,46)):
    m=(O[:,2]>=lo)&(O[:,2]<hi)&(O[:,0]<-0.02)
    if m.sum(): print('arm target %2d-%2d deg: n %3d  dE mean %+.3f  (std %.3f)  arm actually moved max %.1f deg'%(lo,hi,m.sum(),O[m,1].mean(),O[m,1].std(),O[m,3].mean()))
m=O[:,0]<-0.02; print('E at turning points below target: share of half swings with dE<0.005: %.0f%%'%(100*(O[m,1]<0.005).mean()))
