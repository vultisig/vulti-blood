# cosign, all operations: cs_mid (prove_holds' marks) plus the P-256 path, the parts and the sealing -> cs_mid2
. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
r2(){ bld $1; [ -f $S/$1/lib.a ] || return; clang $P/cs2.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run2 && echo "== $1" && python3 $P/cs2.py residue $S/cases2 $S/$1/run2; }
v cs_mid cs_mid2; D=$S/cs_mid2
# the exports and cosign's own functions
mark $D seam.blood vco_enroll_part vco_enroll_finish vco_seal_part vco_open_part put_part put_share parts_of drop_all sealed opened put
mark $D cosign.blood enroll_part enroll_finish seal_part open_part EnrollPart.release EnrollPart.to_json EnrollPart.from_json part_of
# P-384 and P-256: what holds a share, a mask or a part
mark $D shares_group_p384.blood hash_to_scalar put_scalar_json same
mark $D shares_group_p256.blood hash_to_scalar put_scalar_json scalar_of_json
mark $D shares_json.blood put_hex
mark $D shares_sharing_p384.blood KeyShare.pq_scalar KeyShare.with_pq KeyShare.put_json KeyShare.to_json key_share
mark $D shares_p384_scalar.blood Scalar.reduce Scalar.neg
mark $D shares_p384_mont.blood mneg reduce_small
mark $D shares_p256_scalar.blood Scalar.from_bytes Scalar.reduce Scalar.to_bytes Scalar.limbs Scalar.add Scalar.mul Scalar.neg Scalar.wipe times
mark $D shares_p256_mont.blood to_mont from_mont limbs_of bytes_of canon_of lt mpow mneg reduce_small
mark $D shares_p256_point.blood mul to_affine add double scalar_of decode decode_key field_of curve_rhs fsqrt point_of
# the sealing
mark $D seal_rng.blood Scalar.from_bytes Scalar.to_bytes Scalar.limbs Scalar.wipe random_scalar
mark $D seal_seal.blood PublicKey.from_bytes PublicKey.put PublicKey.wipe wipe_point times cipher seal open_with_shared open_with_x open_with_device
python3 kept256.py cs_mid2
r2 cs_mid2
