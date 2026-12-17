#!/bin/bash
# usage: g_eval2.sh BINARY "ENV" label  -> catches per run, share of catches that hold >= 5 s
for s in ${SEEDS:-0 301 302 303 304 305 306 307 308 309}; do env $2 $1 $s g 0 40 | grep '^R'; done | python -c "
import sys,re
L=[dict(re.findall(r'(\w+)=(-?[\d.]+)',l)) for l in sys.stdin]
nc=sum(int(d['ncap']) for d in L); held=sum(float(d['maxstab'])>=10 for d in L)
print('$3: catches %d in 10 runs, rigs holding >=10 s %d/%d, time balanced median %.0f%%, E-stop %d'%(nc,held,len(L),sorted(float(d['totstab']) for d in L)[5]/40*100,sum(d['state']=='3' for d in L)))"
