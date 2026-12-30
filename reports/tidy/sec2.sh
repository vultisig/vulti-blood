#!/bin/bash
# sec2.sh <label> <prefix>: the harnesses' other scripts (mutants, constant-time, no-compile, slices), each at most 15 minutes
. /opt/vt/env.sh
label=$1; H=$2
root=/home/user/vulti-blood; S=$SCRATCH
out=$S/sec2-$label; W=$S/w-$label; rm -rf "$out" "$W"; mkdir -p "$out" "$W"
cd "$root"
export VQ_PERCENT=1 VPK_PERCENT=2 VY_PERCENT=2 VQ_SCALE=1
run() { n=$1; shift; ( timeout 900 "$@" >"$out/$n.log" 2>&1; echo "$n rc=$? | $(grep -vE '^\s*$' "$out/$n.log" | tail -1 | cut -c1-150)" ) >>"$out/summary"; }
run keys-nocompile       sh ${H}keys/nocompile.sh
run actlog-broken        python3 -I ${H}actlog/broken.py $W/actlog
run seal-broken          python3 ${H}seal/tools/broken.py $W/seal 1
run cosign-broken        python3 -I ${H}cosign/tools/broken.py $W/cosign 0/40
run siterules-broken     python3 -I ${H}siterules/broken.py $W/siterules
run pqid-broken          sh ${H}pqid/broken.sh $W/pqid
run quick-broken         sh ${H}quick/broken.sh $W/quick
run passkey-broken       bash ${H}passkey/broken-copies.sh $W/passkey
run ct-check-p256        sh ${H}ct/check.sh p256 $W/ct
run sshroot-ct-check     sh ${H}sshroot/ct-check.sh $W/sshroot-ct
run sync-run-tests       python3 -I ${H}sync/run-tests.py
run shares-loops         sh ${H}shares/loops.sh $W/loops
run siterules-bench      sh ${H}siterules/bench.sh $W/sbench
run cosign-run-full      bash ${H}cosign/run-full.sh $W/full "" 1 4
run emergency-broken     python3 -I ${H}emergency/broken.py $W/emergency
run vault-broken         python3 -I ${H}vault/broken.py $W/vault
run p384-broken          python3 -I ${H}p384/tools/broken.py $W/p384
run kit-tests            cargo test -p vb-kit --locked
echo DONE >>"$out/summary"
