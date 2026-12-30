#!/bin/sh
# Reintroduce two behavioral differences into disposable proof inputs only.
set -eu
d=$(cd "${1:?pass the final proof build directory}" && pwd)
here=$(cd "$(dirname "$0")/.." && pwd)
root=$(cd "$here/../.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_STD_STORE=0
ulimit -s 65520
cd "$out"
mkdir pkg
cp -R "$d/std" .
cp -R "$d/pkg/verify" pkg/
echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' > workspace.blood
reject() {
    cert=$1
    target=$2
    python3 - "$3" "$4" <<'PY'
from pathlib import Path
import sys
path=Path('apps/vproof/body.blood')
before,after=sys.argv[1:]
text=path.read_text()
if text.count(before)!=1: raise RuntimeError('Mutation site changed')
path.write_text(text.replace(before,after))
PY
    if "$d/prover" prove --cic apps/vproof/specs --proofs apps/vproof/proofs \
        --prelude "$d/tools/verify/kernel-lean/reflect.bproof" --check-lock "$here/$cert.spec.lock" \
        --bproof wrong.bproof >negative.log 2>&1; then
        echo "Accepted changed $target" >&2
        exit 1
    fi
    grep -F "OPEN vproof.$target " negative.log || { head -c 1000 negative.log; exit 1; }
    grep -F 'SPEC_LOCK root=' negative.log
    test ! -e wrong.bproof
}
python3 -B "$here/iroh_port/stage.py" "$root" "$out"
reject iroh_port/evidence/iroh_port blood_action 'if answered { return 0 }; return 1' 'return 1'
rm -r apps/vproof
python3 -B "$here/backup_port/stage.py" "$root" merge
reject backup_port/evidence/backup_merge blood_apply 'if mine == 1 || mine == 2 { return mine }' 'if mine == 1 { return mine }'
