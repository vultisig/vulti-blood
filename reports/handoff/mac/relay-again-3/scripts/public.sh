#!/bin/zsh
E=SCRATCH/mac3/e75; cd $E/r
n() { cat runs/T-*.conns runs/lib-public-*.conns 2>/dev/null | grep -c '	'; }
while pgrep -f e75/series.sh >/dev/null; do sleep 2; done; ../quiet.sh ${1:-900}; uptime
for s in blood go; do LIM=3 ./libs.sh $s public; sleep 3; done; echo "so far: $(n)"
for x in "nb T-blood" "ng T-go"; do a=(${=x}); [ $(n) -gt 12 ] && [ $a[1] = ng ] && { echo "too many so far: not run"; break; }; CONNS=7 ./app.sh $a[1] $a[2] public; echo "so far: $(n)"; sleep 5; done; uptime
