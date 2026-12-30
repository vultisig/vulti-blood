# speed.sh <rounds> <tag=program> ... : compare.sh, one run each, the programs in turn; waits up to 3 minutes for a load under 4 before each
. SCRATCH/e100/env.sh
n=$1; shift; mkdir -p $E/speed; r=1
while [ $r -le $n ]; do
  for x in "$@"; do t=${x%%=*}; p=${x#*=}; i=0
    while [ $(uptime | sed 's/.*averages: //; s/[ ,.].*//') -ge 4 ] && [ $i -lt 18 ]; do sleep 10; i=$((i+1)); done
    d=$E/speed/$t-$r${S:-}; rm -rf $d; $V/blood/ui_app/compare.sh $p $d 1 "1000 10000" > $d.log 2>&1 || { echo "$t $r failed"; tail -3 $d.log; }
    echo "$t $r $(uptime | sed 's/.*averages: //')"
  done; r=$((r+1))
done
