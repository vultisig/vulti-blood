#!/bin/sh
# Blood finite conformance models for complete production-source operations.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=${VULTI_ROOT:-"$here/../.."}
root=$(cd "$root" && pwd)
case "$(blood --version)" in
  "blood 0.0.22 (#609f4152,"*|"blood 0.0.22 (#22a8a91f,"*) ;;
  *) echo 'Use the Vulti Blood 0.0.22 #609f4152 or #22a8a91f pin' >&2; exit 1 ;;
esac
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
cd "$work"
echo 'Workspace { members: ["pkg/verify", "kat", "mlkem", "mldsa", "totp"] }' > workspace.blood
blood check kat
blood test kat --timeout 180 >run.log 2>&1 || { cat run.log; exit 1; }
cat run.log
grep -q 'passed=3 failed=0 skipped=0 refused=0' run.log
