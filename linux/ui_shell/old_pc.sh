#!/bin/sh
# old_pc.sh PROGRAM...     refuses a program that has an instruction of AVX or later in it: every one of those is named by a register of 256 bits or more, or by
# a "v" before the name of an older one. Blood builds for PCs with AVX2 unless BLOOD_CPU says x86-64-v2; on one without, such a program ends at once.
# Left out: the functions of the Rust maths library that it calls only after it has asked the processor (in libwgpu_native.so, before it is stripped of its names).
set -eu
[ $# -gt 0 ] || { echo "old_pc: no program" >&2; exit 2; }
for x in "$@"; do
    # An empty answer of objdump is no answer.
    n=$(objdump -d --no-show-raw-insn "$x" | awk -F'\t' '/^[0-9a-f]+ </ { asks = /<_ZN(4libm4math|17compiler_builtins4math9libm_math)4arch3x863fma[0-9]+fmaf?_with_fma[^>]*>:/ } NF > 1 { all++ } NF > 1 && !asks && ($0 ~ /%[yz]mm[0-9]/ || ($2 ~ /^v[a-z]/ && $2 ~ /%xmm/)) { n++ } END { print all + 0, n + 0 }')
    [ "${n% *}" -gt 1000 ] || { echo "old_pc: $x: no code was read" >&2; exit 1; }
    [ "${n#* }" = 0 ] || { echo "old_pc: $x: ${n#* } instructions that a PC without AVX does not have" >&2; exit 1; }
    echo "$x: ${n% *} instructions, none of AVX"
done
