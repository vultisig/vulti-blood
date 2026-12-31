#!/bin/sh
# Where the time goes from Road.open to a relay: start.sh OUT [public]. Prints each step with its ms, no key and no address of this machine;
# all of it is in OUT/start.txt too. `public`: two starts by the public relays besides, with a key made for it.
# First as a program, then the same inside `blood test`. Needs `blood` on PATH, openssl, and upstream's cbor in the package cache.
set -u
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
"$here/../tailcat/stage.sh" "$out/ws" || exit 1
rm -rf "$out/ws/checks"; mkdir -p "$out/ws/checks/net/start"; cp "$here"/*.blood "$out/ws/checks/net/start/"
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "checks/net/start"] }' >"$out/ws/workspace.blood"
openssl req -x509 -newkey rsa:2048 -nodes -keyout /dev/null -out "$out/any.pem" -days 9 -subj /CN=any >/dev/null 2>&1
export BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/cache}
cd "$out/ws" || exit 1
[ "${BLOOD_OFFLINE:-0}" = 1 ] || blood pkg fetch || { rm -f package.lock; blood pkg fetch; }  # the lock is 0.0.23's: another Blood brings its own cbor
blood --db "$out/db" build start_check.main.main --dev -o "$out/start" || exit 1
{
    uname -sr; blood --version
    echo "#### as a program"; "$out/start" "$out/any.pem" ${2:-} 2>&1; echo "ends with $?"
    echo "#### inside blood test"; blood --db "$out/db" test --show-output checks/net/start 2>&1; echo "ends with $?"
} | tee "$out/start.txt"
