. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
for x in cs cs_mid2; do echo "== own tests $x"; (cd $S/$x && $O/blood-dev test --release . 2>&1 | tail -3 | cut -c1-300); done
export BLOOD_RELEASE_CC=clang; for x in cs cs_mid2; do rm -rf ${x}_cl; cp -r $x ${x}_cl; bld ${x}_cl; clang $P/cs2.o ${x}_cl/lib.a -lpthread -lm -ldl -o ${x}_cl/run2 && echo "== ${x}_cl" && python3 $P/cs2.py residue $S/cases2 $S/${x}_cl/run2; done
