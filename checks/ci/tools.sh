#!/bin/bash
# tools.sh      for .github/workflows/gate.yml, and for any new Linux x86-64 machine: what the app's gate needs, in $VT (default /opt/vt-gate). What is there stays.
#   - Blood 0.0.23, upstream's own release (the gate's compiler until the pins move), by its SHA-256
#   - a clone of github.com/vultisig/blood with the toolkit's commit that blood/ui_app/workspace.sh names for it, and that commit's std store
# Then: . $VT/env.sh
# Some two minutes and 0.5 GB the first time; nothing is built that is there. No secret is used; both sources are public.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); V=${VT:-/opt/vt-gate}; mkdir -p "$V"/{dl,seed}; cd "$V"
URL=https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-linux-x86_64.tar.gz
SUM=22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a
BIN=94a976eface5c6d2aa6e47ecc67791e0efbd041c6cc01b56c430428855e3d654
# The first PIN= of workspace.sh is the toolkit of 0.0.23.
PIN=$(sed -n 's/^PIN=\([0-9a-f]\{40\}\)$/\1/p' "$root/blood/ui_app/workspace.sh" | head -1); [ -n "$PIN" ] || { echo "tools: workspace.sh names no toolkit" >&2; exit 1; }
[ -e dl/blood.tgz ] || { curl -fsSL --retry 4 --proto '=https' -o dl/blood.tgz.part "$URL"; echo "$SUM  dl/blood.tgz.part" | sha256sum -c --quiet; mv dl/blood.tgz.part dl/blood.tgz; }
[ -x seed/blood ] || { tar xzf dl/blood.tgz -C seed; f=$(find seed -name blood -type f -perm -u+x | head -1); [ "$f" = seed/blood ] || ln -s "$V/$f" seed/blood; }
[ "$(sha256sum < seed/blood | cut -c1-64)" = $BIN ] || { echo "tools: $V/seed/blood is not Blood 0.0.23 as released" >&2; exit 1; }
[ -d src/.git ] || { git init -q src; git -C src remote add origin https://github.com/vultisig/blood; }
git -C src cat-file -e "$PIN^{commit}" 2> /dev/null || git -C src fetch -q --depth 1 origin "$PIN"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; unset BLOOD_STD_STORE BLOOD_DB
if [ "$(cat std-of 2> /dev/null)" != "$PIN" ]; then
    git -C src checkout -q --detach "$PIN"; rm -rf std
    (cd src && BLOOD_CACHE_DIR=$V/cache-std ../seed/blood build --std-store "$V/std" > "$V/std.out" 2>&1) || { tail -5 "$V/std.out" >&2; exit 1; }
    echo "$PIN" > std-of; rm -rf cache-std
fi
mkdir -p bin; ln -sfn "$V/seed/blood" bin/blood
cat > env.sh <<E
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_SRC=$V/src BLOOD_STD_STORE=$V/std BLOOD_CACHE_DIR=\${BLOOD_CACHE_DIR:-$V/cache} PATH=$V/bin:\$PATH
E
echo "tools: $(bin/blood --version), toolkit $PIN, in $V"
