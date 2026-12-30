#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=${VULTI_ROOT:-"$here/../.."}
src=${BLOOD_SRC:-"$HOME/Dev/Vulti/blood-fork"}
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
case "$("$b" --version)" in "blood 0.0.23 (#219fa5d2,"*|"blood 0.0.23 (#304e45c1,"*) ;; *) echo 'Expected Blood 0.0.23 #219fa5d2 or #304e45c1' >&2; exit 2;; esac
export BLOOD_NO_VERDICT_CACHE=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/blood/net/iroh"
git -C "$src" archive f3fc22cb0beab5bef698feaf274a7d472deb61af pkg/verify pkg/cbor >"$work/deps.tar"
tar -xf "$work/deps.tar" -C "$work"
for mod in pairing mlkem xchacha net/secure net/tls net/wireguard net/iroh/quic net/derp net/relaymap net/tcaddr net/tcp6 net/disco net/nacl net/tailcat; do
    cp -R "$root/blood/$mod" "$work/blood/$mod"
done
cp "$here/tailcat_tests.blood" "$work/blood/net/tailcat/"
cp "$here/wireguard_tests.blood" "$work/blood/net/wireguard/"
cp "$here/pair_tests.blood" "$work/blood/pairing/"
cp "$here/tls_tests.blood" "$work/blood/net/secure/"
cp "$here/quic_tests.blood" "$work/blood/net/iroh/quic/tls/"
cd "$work"
echo 'Workspace { members: ["blood/mlkem","blood/xchacha","blood/pairing","blood/net/*","blood/net/iroh/quic","pkg/verify","pkg/cbor"] }' >workspace.blood
sed -i.bak 's/, source: .Blood//g' blood/net/iroh/quic/package.blood blood/net/tcaddr/package.blood
sed -i.bak 's/test_deps: \[Dep/test_deps: [Dep { name: "verify" }, Dep/' blood/net/tailcat/package.blood
for mod in derp tcp6; do mv "blood/net/$mod/tool.blood" "$mod.tool"; done
for file in blood/pairing/package.blood blood/net/secure/package.blood blood/net/wireguard/package.blood; do
    sed -i.bak '/^Package {/a\
    test_deps: [Dep { name: "verify" }]
' "$file"
done
"$b" --version
"$b" check blood/pairing blood/net/secure blood/net/wireguard blood/net/iroh/quic blood/net/tailcat
"$b" test blood/pairing/pair_tests.blood blood/net/secure/tls_tests.blood blood/net/iroh/quic/tls/quic_tests.blood blood/net/wireguard/wireguard_tests.blood blood/net/tailcat/tailcat_tests.blood --timeout 240 >results.log 2>&1 || { cat results.log; exit 1; }
cat results.log
grep -q '^ok listed=0 picked=8 executed=8 passed=8 failed=0 skipped=0 refused=0$' results.log
