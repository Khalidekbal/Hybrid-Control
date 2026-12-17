#!/bin/bash
# g (swing-up + LQR) for 40 s in the rig sim. SIMULATION ONLY. Usage: g_eval.sh "ENV=.. ENV=.." label
for s in 0 301 302 303 304 305 306 307 308 309; do env $1 ./sim_rig_pred $s g 0 40 | grep '^R'; done | python -c "
import sys,re
L=[dict(re.findall(r'(\w+)=(-?[\d.]+)',l)) for l in sys.stdin]
held=sum(float(d['maxstab'])>=10 for d in L); es=sum(d['state']=='3' for d in L)
print('$2: rigs holding >=10 s: %d/%d | E-stop %d | longest hold median %.1f s | time balanced median %.0f%% | arm max %s'%(held,len(L),es,sorted(float(d['maxstab']) for d in L)[len(L)//2],sorted(float(d['totstab']) for d in L)[len(L)//2]/40*100,max(int(d['maxarm']) for d in L)))"
