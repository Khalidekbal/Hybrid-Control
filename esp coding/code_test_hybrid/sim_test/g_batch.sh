#!/bin/bash
# Full chain in the rig-fitted sim: 'g' = swing-up then LQR, 25 s, 30 rigs. SIMULATION ONLY.
for K in "-4.509 -2.085 49.935 4.787" "-5.5 -2.75 81 8.3"; do for D in 0 1; do
  r=$(for s in 0 $(seq 201 229); do K="$K" DZC=5.5 DELAY=$D ./sim_rig $s g 0 25 | grep '^R'; done)
  ok=$(echo "$r" | grep -c 'state=2'); es=$(echo "$r" | grep -c 'state=3')
  st=$(echo "$r" | grep 'state=2' | sed -E 's/.*stab=([0-9.]+).*/\1/' | sort -n | head -1)
  echo "K=[$K] delay=${D}tick: balanced at 25 s $ok/30, E-stop $es, shortest final balance ${st}s"
done; done
