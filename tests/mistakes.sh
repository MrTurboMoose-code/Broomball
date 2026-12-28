#!/bin/bash
# The computer's mistakes in a normal game (12 minutes), from many short pieces at once. tests/mistakes.sh [medium] [how many] [first seed]
cd "$(dirname "$0")/.."; L=${1:-medium}; N=${2:-10}; F=${3:-1}
for s in $(seq $F $((F+N-1))); do T=110 tests/h.sh mistakes.gd seed=$s skill=$L mins=5 & done | grep -E "MISTAKES|ERROR|FAIL|exit [1-9]|at:" | python -c "
import sys,json
t={}
for l in sys.stdin:
    if not l.startswith('MISTAKES'): print(l.strip()); continue
    for k,v in json.loads(l[9:]).items(): t[k]=t.get(k,0)+v
m=t.pop('mins',1); print('$L, per 12 minutes:', ', '.join('%s %.1f'%(k,v*12/m) for k,v in sorted(t.items())))"
