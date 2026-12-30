#!/bin/sh
# Blood finite conformance models for complete production-source operations.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
root=${VULTI_ROOT:-"$here/../.."}
root=$(cd "$root" && pwd)
vt_core
blood --version
echo "Vulti $(git -C "$root" rev-parse HEAD) plus working tree"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rev=0d07ddcf89721ce27cff19f8a346029fc0f28937
if [ -n "${BLOOD_SRC:-}" ]; then
    git -C "$BLOOD_SRC" archive "$rev" pkg/verify > "$work/source.tar"
    tar -xf "$work/source.tar" -C "$work"
else
    curl -fsSL --retry 3 "https://codeload.github.com/anomalyco/blood/tar.gz/$rev" -o "$work/source.tar.gz"
    tar -xzf "$work/source.tar.gz" -C "$work" --strip-components 1 "blood-$rev/pkg/verify"
fi
vectors=${ACVP_DIR:-"$work/vectors"}
python3 - "$root/vectors/acvp/SHA256SUMS" <<'PY'
import hashlib, sys
from pathlib import Path
if hashlib.sha256(Path(sys.argv[1]).read_bytes()).hexdigest() != '7bedd3a2a5174dff6dc169f3e184345ed22f8e2862ca3300528d2b10bb5b67f6':
    sys.exit("ACVP manifest changed. Review the new inputs first.")
PY
sh "$root/vectors/acvp/fetch.sh" "$vectors"
for mod in mlkem mldsa totp; do
    mkdir "$work/$mod"
    cp "$root/blood/$mod/"*.blood "$work/$mod/"
done
mkdir "$work/kat"
cp "$here/"*.blood "$work/kat/"
python3 "$here/vectors.py" "$vectors" "$work/kat/fixture_tests.blood"
python3 "$here/codes.py" "$work/kat/codes_tests.blood"
wycheproof=${WYCHEPROOF_DIR:-"$work/wycheproof"}
sh "$here/../../vectors/wycheproof/fetch.sh" "$wycheproof"
python3 "$here/wycheproof.py" "$wycheproof" "$work/kat/wycheproof_rows_tests.blood"
cd "$work"
echo 'Workspace { members: ["pkg/verify", "kat", "mlkem", "mldsa", "totp"] }' > workspace.blood
blood check kat
blood test kat --timeout 180 >run.log 2>&1 || { cat run.log; exit 1; }
cat run.log
grep -q 'passed=5 failed=0 skipped=0 refused=0' run.log
