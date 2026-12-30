#!/bin/bash
# Only synthetic times and URLs. No socket, resolver, network or app provider.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-home.XXXXXXXX")
printf 'Home relay report workspace %s\n' "$dir"
mkdir "$dir/relay"
cp "$here"/../../../blood/net/iroh/relay/*.blood "$dir/relay/"
cd "$dir"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
printf 'Workspace { members: ["relay"] }\n' >workspace.blood
blood --version
for mode in debug release; do
    flags=()
    if [[ $mode = release ]]; then flags=(--release); fi
    blood test relay -k 'home report:' "${flags[@]}" </dev/null 2>&1 | tee "$mode.log"
    grep -q 'picked=6 executed=6 passed=6 failed=0 skipped=0 refused=0' "$mode.log"
done

# The same URL, slot and timestamp can recur on a different network.
# Require an executed failing test, never a compile error.
python3 - <<'PY'
from pathlib import Path
p = Path("relay/home.blood")
s = p.read_text()
guard = "p.round != h.round || "
if s.count(guard) != 1:
    raise SystemExit("expected one network generation check")
p.write_text(s.replace(guard, ""))
PY
if blood test relay -k 'home report: network changes' </dev/null >stale.log 2>&1; then
    echo 'missed an obsolete report' >&2
    exit 1
fi
grep -q 'picked=1 executed=1 passed=0 failed=1 skipped=0 refused=0' stale.log
echo 'The stale network response was detected.'
