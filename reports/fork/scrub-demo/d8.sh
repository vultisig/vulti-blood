. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
v v3_path v3_mid; mark $S/v3_mid shares_p384_mont.blood mpow; mark $S/v3_mid shares_p384_point.blood add double to_affine
bld v3_mid; clang $P/v3.o $S/v3_mid/lib.a -lpthread -lm -ldl -o $S/v3_mid/run; $S/v3_mid/run
for i in 1 2 3 4 5 6; do for v in v3 v3_path v3_mid v3_all; do echo $v $($S/$v/run time); done; done | sort -k1,1 -k2n | awk '!s[$1]++'
for d in s_mid p_fin v3_mid; do echo "== own tests $d"; (cd $S/$d && $O/blood-dev test --release . 2>&1 | tail -4 | cut -c1-300); done
