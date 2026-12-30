#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
root=${1:-${VULTI_ROOT:-"$here/../.."}}
root=$(cd "$root" && pwd)
vt_core
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
vt_src
src=$BLOOD_SRC
git -C "$src" archive 0d07ddcf89721ce27cff19f8a346029fc0f28937 pkg/verify > "$work/verify.tar"
tar -xf "$work/verify.tar" -C "$work"
mkdir "$work/actlog" "$work/vault" "$work/seal" "$work/recovery"
for p in vault seal actlog; do cp "$root/blood/$p/"*.blood "$work/$p/"; done
cp "$here/"*.blood "$work/recovery/"
python3 - "$root" "$work" <<'PY'
from pathlib import Path
import sys
root, out = map(Path,sys.argv[1:])
code = (root/'mac/blood-ffi/opening.blood').read_text()
start = code.index('layer Shamir: vault.Up {')
end = code.index('\n', code.index('fn wipe_shares(',start))
(out/'recovery/mac.blood').write_text('namespace recovery\n' + code[start:end] + '\n')
PY
echo 'Workspace { members: ["pkg/verify", "seal", "vault", "actlog", "recovery"] }' > "$work/workspace.blood"
cd "$work"
blood check recovery
blood test recovery --timeout 240
