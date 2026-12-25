. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
clang -O1 -c $P/v3.c -o $P/v3.o
r(){ bld $1; clang $P/v3.o $S/$1/lib.a -lpthread -lm -ldl -o $S/$1/run && echo "== $1" && $S/$1/run; }
rm -rf v3; cp -r /home/user/vulti-blood/blood/vault3 v3; r v3
v v3 v3_top; mark $S/v3_top seam.blood vk3_keys dumped dump; r v3_top
v v3_top v3_path; mark $S/v3_path vault3.blood p384_scalar entry_of retire_pq_of Keys.from_m Keys.with_k Keys.public times
mark $S/v3_path shares_p384_scalar.blood Scalar.from_bytes Scalar.reduce Scalar.to_bytes Scalar.limbs times
mark $S/v3_path shares_p384_mont.blood from_mont to_mont limbs_of bytes_of canon_of reduce_wide
mark $S/v3_path shares_p384_point.blood mul
mark $S/v3_path shares_group_p384.blood scalar hash_to_scalar; r v3_path
