#!/bin/sh
# Controls for scan_ir.py, in COPIES of two ports: a carried pair loop planted in
# frost and a checked simd<u8, 32> addition planted in xchacha, each behind an
# export. The scan must find both, by the same route as the real ports.
#   plant.sh OUT [TARGET] [BLOOD]     OUT: a new folder
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..
mkdir -p "$1"; out=$(cd "$1" && pwd); target=${2:-aarch64-unknown-linux-gnu}; blood=${3:-blood}
mkdir -p "$out/src/blood" "$out/src/checks/miscompile"
cp "$here/emit_all.sh" "$out/src/checks/miscompile/"
for m in frost xchacha; do
    mkdir "$out/src/blood/$m"; cp "$root/blood/$m"/*.blood "$out/src/blood/$m/"; done
cat >> "$out/src/blood/frost/seam.blood" <<'B'

@export("planted_pairs")
pub fn planted_pairs(mut s: [u64], rounds: u64) -> u64 {
    let a: [u64; 8] = [0; 8]
    for k in 0..8u64 { if k < s.len() { a[k] = s[k] } }
    let i: u64 = 0
    let n: u64 = 1
    while n <= rounds && n <= 8 {
        while i < n {
            let j = i + 1
            while j < n {
                a[i] = a[i] ^ a[j]
                j += 1
            }
            i += 1
        }
        n += 1
    }
    for k in 0..8u64 { if k < s.len() { s[k] = a[k] } }
    n
}
B
cat >> "$out/src/blood/xchacha/seam.blood" <<'B'

@export("planted_simd")
pub fn planted_simd(a: [u8], b: [u8], mut out: [u8]) -> i64 {
    if a.len() < 32 || b.len() < 32 || out.len() < 32 { return -1 }
    let s = std.simd.u8x32.load_slice(a, 0) + std.simd.u8x32.load_slice(b, 0)
    std.simd.u8x32.store_slice(s, mut out, 0)
    32
}
B
sed -i 's/^    ffi: Ffi { symbols: \[/&\n        "planted_pairs",/' "$out/src/blood/frost/package.blood"
sed -i 's/^    ffi: Ffi { symbols: \[/&\n        "planted_simd",/' "$out/src/blood/xchacha/package.blood"
"$out/src/checks/miscompile/emit_all.sh" "$out/ir" "$target" "$blood"
python3 -I "$here/scan_ir.py" "$out/ir"
