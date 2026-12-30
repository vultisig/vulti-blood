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
fn union_sign(x: i32, y: i32) -> i32 { (x | y) >> 31 }
@overflow(wrap)
fn both_masks(x: i32, y: i32) -> i32 { x & y }
@overflow(wrap)
fn flip(x: i32, y: i32) -> i32 { x ^ y }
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
fn signed_bound(x: i16) -> i16 { x }
@overflow(wrap)
fn widen_nat(x: i16) -> u64 { x.to_u64() }
@overflow(wrap)
fn truncate(x: i64) -> i64 { x.to_i32().to_i64() }
@overflow(wrap)
fn product(x: i32) -> i32 { x * 2 }
@overflow(wrap)
fn increment(x: i32) -> i32 { x + 1 }
BLOOD
cat >apps/vproof/specs/signed_spec.blood <<'BLOOD'
namespace vproof
priv fn signed_domain(x: i16) -> bool { x >= 0 - 3328 && x <= 3328 }
priv fn signed_result(x: i16, ret: i16) -> bool { ret == x && ret <= 3328 }
priv fn nat_domain(x: i16) -> bool { x >= 0 }
priv fn nat_result(x: i16, ret: u64) -> bool { ret <= 32767 }
@derive(Copy)
@verify.Contract(target: signed_bound, pre: signed_domain, post: signed_result, total: true)
priv struct Bound {}
@derive(Copy)
@verify.Contract(target: widen_nat, pre: nat_domain, post: nat_result, total: true)
priv struct WidenNat {}
priv fn wide(x: i64) -> bool { x == 4294967295 }
priv fn truncated(x: i64, ret: i64) -> bool { ret + 1 == 0 }
priv fn maximum(x: i32) -> bool { x == 2147483647 }
priv fn doubled(x: i32, ret: i32) -> bool { ret + 2 == 0 }
@derive(Copy)
@verify.Contract(target: truncate, pre: wide, post: truncated, total: true)
priv struct Truncated {}
@derive(Copy)
@verify.Contract(target: product, pre: maximum, post: doubled, total: true)
priv struct Doubled {}
priv fn positives(x: i32, y: i32) -> bool { x >= 0 && y >= 0 }
priv fn no_sign(x: i32, y: i32, ret: i32) -> bool { ret == 0 }
priv fn masks(x: i32, y: i32) -> bool { x + 1 >= 0 && x <= 0 && y + 1 == 0 }
priv fn identity(x: i32, y: i32, ret: i32) -> bool { ret == x }
priv fn ones(x: i32, y: i32) -> bool { y + 1 == 0 }
priv fn complement(x: i32, y: i32, ret: i32) -> bool { ret + x + 1 == 0 }
@derive(Copy)
@verify.Contract(target: union_sign, pre: positives, post: no_sign, total: true)
priv struct Union {}
@derive(Copy)
@verify.Contract(target: both_masks, pre: masks, post: identity, total: true)
priv struct Both {}
@derive(Copy)
@verify.Contract(target: flip, pre: ones, post: complement, total: true)
priv struct Complement {}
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
for target in union_sign both_masks flip swapped classify half sign residue increment truncate product signed_bound widen_nat; do
    set -- "$@" --headline "Contracts.vproof.$target.verified:Proofs.vproof.$target.verified"
done
"$d/recheck" "$@" valid.bproof
sed 's/ret == x && ret <= 3328/ret >= 0/;s/bool { x >= 0 }/bool { x + 1 >= 0 }/;s/ret + 1 == 0/ret + 3 == 0/;s/ret + 2 == 0/ret + 4 == 0/;s/y >= 0/y + 1 >= 0/;s/x <= 0/x <= 1/;s/y + 1 == 0/y <= 0/;s/ret == 256/ret == 1/;s/x > 0 \&\& ret == 2/x > 1 \&\& ret == 2/;s/x < 2147483647/x <= 2147483647/;s/ret <= 27/ret <= 26/;s/ret <= 15/ret < 15/;s/ret \* 2 + 2/ret * 2 + 1/' apps/vproof/specs/signed_spec.blood > changed
mv changed apps/vproof/specs/signed_spec.blood
if prove invalid; then echo 'Unexpected success on false signed contracts' >&2; exit 1; fi
for target in union_sign both_masks flip swapped classify half sign residue increment truncate product signed_bound widen_nat; do grep -F "OPEN vproof.$target " invalid.log; done
grep -F 'open goal `vproof.increment.signed_high_' invalid.log
grep -F 'open goal `vproof.widen_nat.unsigned_input_' invalid.log
grep -F '(@Int.sub (@Int.ofNat 0) (@Int.ofNat 3328))' invalid.log
test ! -e invalid.bproof
