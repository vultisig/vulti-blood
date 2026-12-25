. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
v s_hold s_mid; mark $S/s_mid p256_mont.blood mpow; mark $S/s_mid p256_point.blood add double fsqrt; bld s_mid; srun s_mid
v s_mid s_mids; python3 smart.py s_mids; bld s_mids; srun s_mids
v p_hold p_mid; mark $S/p_mid p256_mont.blood mpow; mark $S/p_mid p256_point.blood add double; bld p_mid; prun p_mid
v p_mid p_mids; python3 smart.py p_mids; bld p_mids; prun p_mids
