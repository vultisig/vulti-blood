#!/bin/bash
# run.sh <blood> <std-store>: every reproducer on one compiler. Linux x86-64; needs objdump and strace.
set -u; B=$1; export BLOOD_STD_STORE=$2 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$(mktemp -d); W=$(mktemp -d)
cp -r "$(dirname "$0")"/*/ "$W"; cd "$W"; $B --version; clang --version | head -1
echo "== view-escapes: blood check"; (cd view-escapes; $B check . 2>&1); echo "-- the same with Doc { src: Vec<u8> }:"; (cd view-escapes-ok; $B check . 2>&1)
echo "== wipe: calls to clear in entry, --release staticlib"
for cc in libllvm clang; do (cd wipe; BLOOD_RELEASE_CC=$cc $B build . --release --symbols --emit staticlib -o ../w.a >/dev/null); echo "$cc: $(objdump -dr --no-show-raw-insn w.a | grep -cE 'R_X86_64_P[A-Z0-9]*.*repro\.clear')"; done
(cd wipe; $B build . --dev --emit cdylib -o ../w.so >/dev/null); echo "--dev, for comparison: $(objdump -d --no-show-raw-insn w.so | grep -cE '(call|jmp) .*repro\.clear')"
echo "== mask: conditional jumps in add_masked's own code, --release --emit staticlib"
for cc in libllvm clang; do (cd mask; BLOOD_RELEASE_CC=$cc $B build . --release --symbols --emit staticlib -o ../m-$cc.a >/dev/null); echo "$cc:"; objdump -d --no-show-raw-insn m-$cc.a | awk '/^[0-9a-f]+ </{on=($0~/repro\.add_masked\$/); next} on' | grep -B1 -E '\sj[a-z]+ ' | grep -v '^--' | sed 's/<blood\$[^>]*>//'; done
echo "== cdylib-cc: does BLOOD_RELEASE_CC=libllvm keep clang from compiling?"
for cc in clang libllvm; do (cd cdylib-cc; BLOOD_CACHE_DIR=$(mktemp -d) BLOOD_RELEASE_CC=$cc strace -f -qq -e trace=execve -o ../t-$cc $B build . --release --emit cdylib -o ../c-$cc.so >/dev/null 2>&1); echo "$cc: clang -c processes started: $(grep 'execve("[^"]*clang' t-$cc | grep '"-c"' | grep -c '= 0$'); $(sha256sum c-$cc.so | cut -c1-12)"; done
echo "== lib-ir"; for a in "--emit ir" "--emit ir --opt 3" "--emit staticlib,ir"; do echo "blood build . --release $a: $(cd lib-ir; $B build . --release $a -o ../ir 2>&1 | head -2)"; done
echo "== win-lib"; for t in windows-x64 windows-arm64 macos-x64; do echo "$t: $(cd win-lib; $B build . --release --emit staticlib --target $t -o ../x.a 2>&1 | head -1 | cut -c1-150)"; done
