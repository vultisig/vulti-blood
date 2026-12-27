import sys
U=2**64-2
R=[[int(x) for x in l.split(',')] for l in open(sys.argv[1]) if l[0].isdigit()]
t0=R[0][4]; prev=None; run=0
for r in R:
    seq,kind,after,clock,sub,shown=r[:6]
    if shown==U: run+=1; continue
    if shown in(0,2**64-1): print('no time',seq,shown); continue
    if prev:
        g=(shown-prev)/1e6
        if g>8.9 or run: print('at %.3f s: gap on the display %.1f ms, frames held back between %d, hand-over to display %.1f ms'%((sub-t0)/1e9,g,run,(shown-sub)/1e6))
    prev=shown; run=0
