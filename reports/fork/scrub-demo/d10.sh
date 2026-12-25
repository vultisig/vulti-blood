. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
r(){ [ -f $S/$1/lib.a ] || return; clang $P/cs.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run && echo "== $1" && python3 $P/cs.py $S/$1/run $S/$1/cases; }
uptime
for i in $(seq 25); do for v in cs cs_hold cs_mid; do echo $v $($S/$v/run $S/cs/cases/0.json $S/cs/cases/0.rnd - time); done; done > cs.time
uptime
sort -k1,1 -k2n cs.time | awk '{n[$1]++; a[$1,n[$1]]=$2} END{for(k in n) print k,"min",a[k,1],"2nd",a[k,2],"median",a[k,int((n[k]+1)/2)]}'
echo "== own tests"; (cd cs_mid && $O/blood-dev test --release . 2>&1 | tail -2 | cut -c1-300)
export BLOOD_RELEASE_CC=clang; for x in cs cs_mid; do rm -rf ${x}_cl; cp -r $x ${x}_cl; bld ${x}_cl; r ${x}_cl; done
for i in 1 2 3 4 5 6 7 8; do for v in cs_cl cs_mid_cl; do echo $v $($S/$v/run $S/cs/cases/0.json $S/cs/cases/0.rnd - time); done; done | sort -k1,1 -k2n | awk '!s[$1]++'
