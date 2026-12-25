. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
bld seal; srun seal
seam="vs_seal vs_open_secret vs_open_shared vs_open_x vs_public_of_secret vs_random_scalar vs_deal vs_sum vs_interpolate"
# s_ret: only functions that return a secret by value
v seal s_ret; mark $S/s_ret rng.blood Scalar.from_bytes Scalar.limbs random_scalar; mark $S/s_ret p256_mont.blood from_mont to_mont; mark $S/s_ret seal.blood times PublicKey.from_bytes; mark $S/s_ret p256_point.blood mul to_affine; mark $S/s_ret pq_share.blood sum interpolate coeff eval; bld s_ret; srun s_ret
# s_seam: only the exports
v seal s_seam; mark $S/s_seam seam.blood $seam; bld s_seam; srun s_seam
# s_hold: exports, returners and every holder between; not the field arithmetic
v s_ret s_hold; mark $S/s_hold seam.blood $seam put_shares; mark $S/s_hold seal.blood seal cipher open_with_shared open_with_x open_with_secret PublicKey.of_secret PublicKey.put; mark $S/s_hold rng.blood Scalar.to_bytes; mark $S/s_hold p256_mont.blood limbs_of bytes_of; mark $S/s_hold p256_point.blood decode decode_key; mark $S/s_hold pq_share.blood Poly.new Poly.share_for deal set_coeff lagrange_at_zero;  bld s_hold; srun s_hold
# s_all: also the arithmetic
v s_hold s_all; mark $S/s_all p256_mont.blood mmul madd msub mpow; mark $S/s_all p256_point.blood add double fsqrt; bld s_all; srun s_all
bld passkey; prun passkey
v passkey p_ret; mark $S/p_ret p256_point.blood secret_of; bld p_ret; prun p_ret
v p_ret p_hold; mark $S/p_hold seam.blood vpk_assert; mark $S/p_hold passkey.blood assert scalar_into; mark $S/p_hold p256_ecdsa.blood sign_prehash sign_with drbg_step sign; mark $S/p_hold p256_mont.blood limbs_of bytes_of to_mont from_mont; mark $S/p_hold p256_point.blood mul to_affine; bld p_hold; prun p_hold
v p_hold p_all; mark $S/p_all p256_mont.blood mmul madd msub mpow; mark $S/p_all p256_point.blood add double; bld p_all; prun p_all
cp -r /home/user/vulti-blood/reports/fork/dropped-wipe/pkg $S/wc0 2>/dev/null; rm -rf $S/wc; cp -r $S/wc0 $S/wc; sed -i 's/@inline(never)/@scrub/' $S/wc/lib.blood
for d in wc0 wc; do bld $d; echo "== $d"; objdump -dr --no-show-raw-insn $S/$d/lib.a | awk '/^[0-9a-f]+ <.*(wc_|wipe_).*>:/{print} /call.*(wipe_|memset|scrub)|R_X86.*(wipe_|memset|scrub)/{print}'; done
