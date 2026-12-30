#!/bin/sh
# Test the patched signed producer and the independent unmodified checker.
set -eu
d=$(cd "${1:?pass the signed proof build}" && pwd)
here=$(cd "$(dirname "$0")/.." && pwd)
o=$(mktemp -d)
trap 'rm -rf "$o"' EXIT
cd "$o"
ulimit -s 65520
export BLOOD_STD_STORE=0
mkdir -p pkg apps/vproof/specs
cp -R "$d/std" .
cp -R "$d/pkg/verify" pkg/
cp "$here/time/package.blood" apps/vproof/
echo 'Workspace { members: ["std", "pkg/verify", "apps/vproof"] }' >workspace.blood
cat >apps/vproof/body.blood <<'BLOOD'
namespace vproof
@overflow(wrap)
fn swapped(x: u16) -> u16 { x.swap_bytes() }
@overflow(wrap)
fn classify(x: i32) -> i32 {
    if x == 0 { return 1 }
    if x > 0 { 2 } else { 0 }
}
@overflow(wrap)
fn half(x: i32) -> i32 { x >> 1 }
@overflow(wrap)
fn sign(x: i32) -> i32 { (x >> 31) & 27 }
@overflow(wrap)
fn residue(x: i32) -> i32 { x & 15 }
@overflow(wrap)
fn increment(x: i32) -> i32 { x + 1 }
BLOOD
cat >apps/vproof/specs/signed_spec.blood <<'BLOOD'
namespace vproof
priv fn one(x: u16) -> bool { x == 1 }
priv fn exchanged(x: u16, ret: u16) -> bool { ret == 256 }
@derive(Copy)
@verify.Contract(target: swapped, pre: one, post: exchanged, total: true)
priv struct Exchanged {}
priv fn classified(x: i32, ret: i32) -> bool {
    (x == 0 && ret == 1) || (x > 0 && ret == 2) || (x < 0 && ret == 0)
}
@derive(Copy)
@verify.Contract(target: classify, post: classified, total: true)
priv struct Classification {}
priv fn halves(x: i32, ret: i32) -> bool { ret * 2 <= x && x < ret * 2 + 2 }
priv fn signs(x: i32, ret: i32) -> bool { ret >= 0 && ret <= 27 }
priv fn range_ok(x: i32, ret: i32) -> bool { ret >= 0 && ret <= 15 }
priv fn room(x: i32) -> bool { x < 2147483647 }
priv fn increases(x: i32, ret: i32) -> bool { ret == x + 1 }
@derive(Copy)
@verify.Contract(target: half, post: halves, total: true)
priv struct Half {}
@derive(Copy)
@verify.Contract(target: sign, post: signs, total: true)
priv struct Sign {}
@derive(Copy)
@verify.Contract(target: residue, post: range_ok, total: true)
priv struct Residue {}
@derive(Copy)
@verify.Contract(target: increment, pre: room, post: increases, total: true)
priv struct Increment {}
BLOOD
prove() {
    "$d/prover" prove --cic apps/vproof/specs --prelude "$d/tools/verify/kernel-lean/reflect.bproof" --bproof "$1.bproof" >"$1.log" 2>&1
}
prove valid || { cat valid.log; exit 1; }
set -- --spec-prefix Specs --contract-prefix Contracts
for target in swapped classify half sign residue increment; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$d/recheck" "$@" valid.bproof
sed 's/ret == 256/ret == 1/;s/x > 0 \&\& ret == 2/x > 1 \&\& ret == 2/;s/x < 2147483647/x <= 2147483647/;s/ret <= 27/ret <= 26/;s/ret <= 15/ret < 15/;s/ret \* 2 + 2/ret * 2 + 1/' apps/vproof/specs/signed_spec.blood > changed
mv changed apps/vproof/specs/signed_spec.blood
if prove invalid; then echo 'Unexpected success on false signed contracts' >&2; exit 1; fi
for target in swapped classify half sign residue increment; do grep -F "OPEN vproof.$target " invalid.log; done
grep -F 'open goal `vproof.increment.signed_high_' invalid.log
test ! -e invalid.bproof
