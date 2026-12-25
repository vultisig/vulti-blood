. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh >/dev/null; . /home/user/wt/p.env; S=/tmp/claude-0/s/624822273889/scratchpad/scrub; P=$S/probe; use all; O=/home/user/wt/all-out; cd $S; set +e
rm -rf i_*; for x in seal passkey cosign; do cp -r /home/user/vulti-blood/blood/$x i_$x; rm -rf i_$x/.blood; done
for x in s_mid p_fin cs_mid2; do cp -r $x i_$x; rm -rf i_$x/.blood; done
for x in i_seal i_s_mid i_passkey i_p_fin i_cosign i_cs_mid2; do echo "own tests $x: $(cd $S/$x; $B test --release . 2>&1 | tail -1 | cut -c1-160)"; bld $x; done
srun i_seal; srun i_s_mid; prun i_passkey; prun i_p_fin
for x in i_cosign i_cs_mid2; do clang $P/cs.o $S/$x/lib.a -lpthread -lm -ldl -o $S/$x/run; echo "== $x"; python3 $P/cs.py $S/$x/run $S/$x/cases; done
