#!/bin/bash
# probe.sh <22|23|23rel|dev|f22|f23>: what this compiler covers of what our fork carries.
cd "$(dirname "$0")"; H=$PWD; . ./use.sh $1; set -u
W=$(mktemp -d); trap 'rm -rf $W' EXIT; cp -r probes ../dropped-wipe/pkg ../mask-branches ../select-to-branch $W/
echo "== $1: $($B --version)"
calls(){ objdump -dr --no-show-raw-insn $1 | grep -cE "(call|jmp|R_X86_64_PLT32|R_X86_64_PC32).*$2"; }
jc(){ objdump -d --no-show-raw-insn $1 | awk -v p="branchy.$2\\$|m2b.$2\\$" '/^[0-9a-f]+ </{on=($0~p); f+=on} on&&/\tj[a-z]+ /&&!/\tjmp/{c++} END{print (f?c+0:"absent")}'; }
bld(){ (cd $1; shift; $B build . --release --symbols "$@" 2>&1 | grep -vE '^ok' | grep -m1 -E 'error|refus|reject|not |unsupported' | cut -c1-200); }
for a in '' '@constant_time' '@scrub'; do cp -r $W/probes/attrs $W/at; sed -i "s/^@ATTR@/$a/" $W/at/lib.blood; echo "attribute '${a:-none}': $(bld $W/at --emit staticlib -o $W/at.a; [ -f $W/at.a ] && echo builds)"; rm -rf $W/at $W/at.a; done
P=$W/probes/attrs; sed -i '/^@ATTR@/d' $P/lib.blood
for e in "ir" "ir --opt 3" "staticlib,ir" "staticlib,ir --opt 3" "cdylib,ir"; do rm -rf $W/ir; echo "--emit $e: $(bld $P --emit $e -o $W/ir) $(ls $W/ir 2>/dev/null | sed 's/.*\././' | sort | uniq -c | tr -s ' \n' ' ')"; done
for t in linux-arm64 windows-x64 windows-arm64 android-arm64 macos-x64 arm64_32-apple-watchos; do rm -f $W/t.a; m=$(bld $P --emit staticlib --target $t -o $W/t.a); echo "staticlib $t: $([ -f $W/t.a ] && echo "built, $(ar t $W/t.a | wc -l) members" || echo "no: $m")"; done
rm -f $W/t.a; (cd $P; strace -f -qq -e trace=execve -o $W/st $B build . --release --emit staticlib -o $W/t.a >/dev/null 2>&1); echo "archiver a staticlib build starts: $(grep -oE 'execve\("[^"]*/(llvm-)?ar[-0-9]*"' $W/st | sort -u | tr '
' ' ')(none if empty)"
for cc in libllvm clang; do export BLOOD_RELEASE_CC=$cc
 bld $W/pkg --emit staticlib -o $W/w.a; echo "wipe helper, $cc: wc_plain calls it $(calls $W/w.a wipe_plain), wc_slice $(calls $W/w.a wipe_slice), wc_kept $(calls $W/w.a wipe_kept)"
 bld $W/mask-branches --emit staticlib -o $W/m.a; echo "conditional jumps, $cc: loop_mask $(jc $W/m.a loop_mask) (opaque $(jc $W/m.a loop_mask_opaque)), carry_chain $(jc $W/m.a carry_chain) (opaque $(jc $W/m.a carry_chain_opaque))"
 bld $W/select-to-branch --emit staticlib -o $W/s.a; echo "  m2b_pick $(jc $W/s.a pick) (opaque $(jc $W/s.a pick_opaque))"
 bld $W/mask-branches --emit cdylib -o $W/m-$cc.so; done
echo "cdylib by BLOOD_RELEASE_CC: $(cmp -s $W/m-libllvm.so $W/m-clang.so && echo 'same file, the variable is ignored' || echo 'two files, the variable works')"; unset BLOOD_RELEASE_CC
bld $W/probes/trap --emit staticlib -o $W/tr.a; clang -O1 $W/probes/trap/host.c $W/tr.a -lm -lpthread -ldl -o $W/tr 2>&1 | grep -m2 error; echo "Secret at a trap: $($W/tr 2>/dev/null)"
# blood/actlog at 1501a750, before the P-384 product was written out by hand: are small helpers of a deep chain inlined? (Names must exist: a count beside no symbols says nothing.)
(cd ../../.. && git archive 1501a750 blood/actlog) | tar x -C $W; (cd $W/blood/actlog; for cc in libllvm clang; do rm -f $W/al.a; BLOOD_RELEASE_CC=$cc $B build . --release --symbols --emit staticlib -o $W/al.a >/dev/null 2>&1; echo "small helpers in a chain, $cc: $([ -f $W/al.a ] && echo "$(objdump -dr --no-show-raw-insn $W/al.a | grep -cE 'R_X86_64_P[A-Z0-9]*.*[._](row|add_row)\$') calls to row and add_row, $(nm $W/al.a 2>/dev/null | grep -cE ' [tT] .*[._](row|add_row)\$') bodies" || echo 'does not build')"; done)
echo "small gaps:"; . $W/probes/misc/run.sh
