. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
clang -O1 -Wall -c $P/cs.c -o $P/cs.o
r(){ bld $1; [ -f $S/$1/lib.a ] || return; clang $P/cs.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run && echo "== $1" && python3 $P/cs.py $S/$1/run $S/$1/cases; }
v cs cs_hold
mark $S/cs_hold seam.blood vco_prove_holds; mark $S/cs_hold cosign.blood prove_holds
mark $S/cs_hold shares_sharing_p384.blood KeyShare.secret_scalar KeyShare.from_json key_share_of KeyShare.release
mark $S/cs_hold shares_group_p384.blood times public scalar random_scalar scalar_of_json
mark $S/cs_hold shares_json.blood hex_of
mark $S/cs_hold shares_p384_scalar.blood Scalar.from_bytes Scalar.limbs Scalar.add Scalar.mul Scalar.wipe times Scalar.to_bytes
mark $S/cs_hold shares_p384_mont.blood to_mont from_mont limbs_of bytes_of canon_of lt
mark $S/cs_hold shares_p384_point.blood mul to_affine
r cs_hold
v cs_hold cs_mid; mark $S/cs_mid shares_p384_mont.blood mpow; mark $S/cs_mid shares_p384_point.blood add double; python3 kept384.py cs_mid; r cs_mid
