"""List every near-top pass during SWINGUP in rig logs: closest angle, energy, arm state, and why capture did not happen."""
import sys, math, numpy as np
W=107.6; w0=math.sqrt(W)
for f in sys.argv[1:]:
    L=open(f,encoding='utf-8').read().splitlines()
    # mark samples by state: SWINGUP until a SWINGUP->STABILIZE line, then STABILIZE until back
    st='S'; rows=[]
    for l in L:
        if 'SWINGUP -> STABILIZE' in l: st='B'
        elif 'STABILIZE -> SWINGUP' in l: st='S'
        elif 'D,' in l:
            v=[float(x) for x in l.split('D,')[1].split(',')[:9]]; rows.append(v+[st=='S'])
    A=np.array(rows); t=(A[:,0]-A[0,0])/1000
    th0=np.radians(A[:,1]); d0=A[:,2]; th1=np.radians(A[:,3]); d1=A[:,4]; sw=A[:,9]>0
    near=(np.abs(th1)<math.radians(40))&sw
    idx=np.where(near)[0]
    if not len(idx): continue
    groups=np.split(idx,np.where(np.diff(idx)>1)[0]+1)
    print('==',f.split('run_')[-1], 'passes:')
    for g in groups:
        i=g[np.argmin(np.abs(th1[g]))]
        E=0.5*d1[i]**2/W+math.cos(th1[i])-1
        inz=[j for j in g if abs(th1[j])<math.radians(12)]
        why=[]
        if not inz: why.append('max %.0f deg short'%math.degrees(abs(th1[i])) if abs(th1[i])>math.radians(12) else '')
        else:
            j=inz[0]
            Ej=0.5*d1[j]**2/W+math.cos(th1[j])-1
            if abs(th1[j]+d1[j]/w0)>=0.25: why.append('z %.2f'%(th1[j]+d1[j]/w0))
            if abs(th0[j])>=math.radians(25): why.append('arm %.0f'%math.degrees(th0[j]))
            if abs(d0[j])>=8: why.append('armvel %.1f'%d0[j])
            if Ej<=0.01: why.append('E low %.3f'%Ej)
            if not why: why.append('CAPTURE-OK E %.3f'%Ej)
        print('  t %5.1f min|th1| %5.1f E %6.3f arm %5.1f  %s'%(t[i],math.degrees(abs(th1[i])),E,math.degrees(th0[i]),' '.join(why)))
