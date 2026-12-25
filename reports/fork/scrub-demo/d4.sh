. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
r(){ bld $1; clang $P/v3.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run && echo "== $1" && $S/$1/run; }
v v3_path v3_all; mark $S/v3_all shares_p384_mont.blood mmul madd msub mpow; mark $S/v3_all shares_p384_point.blood add double to_affine; r v3_all
