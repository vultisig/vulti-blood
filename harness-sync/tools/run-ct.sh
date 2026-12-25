#!/bin/sh
# The machine-code side of the review, for one back end (reports/crypto/sync.md).
#   harness-sync/tools/run-ct.sh <llvm|clang> <work dir>
# Builds blood/sync with Blood's own LLVM or with clang, links src/bin/secrets.rs
# with it, and writes into the work dir: residue.txt; taint.txt (harness-ct's
# tools/taint.py, unchanged); overwrite.txt (that the stack overwrite and the
# calls of it are in the library); budget.txt (harness-ct's branch_budget.py,
# unchanged: it knows P-384 as a package of its own, so it is shown the
# disassembly with this package's prefix taken off).
set -eu
cc=$1; mkdir -p "$2/lib" "$2/bin"; out=$(cd "$2" && pwd)
cd "$(dirname "$0")/../.."
case $cc in clang) export BLOOD_RELEASE_CC=clang ;; llvm) unset BLOOD_RELEASE_CC || true ;; *) echo "llvm or clang" >&2; exit 1 ;; esac
# A package folder of its own, so that two back ends can build at once.
rm -rf "$out/src"; mkdir "$out/src"; cp blood/sync/*.blood "$out/src/"
VY_PKG=$out/src VY_OUT=$out/lib harness-sync/build-blood.sh > "$out/build.log" 2>&1 || { tail -5 "$out/build.log"; exit 1; }
(cd harness-sync && VY_BLOOD_LIB_DIR=$out/lib CARGO_TARGET_DIR=$out/target cargo build --offline --release --bin secrets >> "$out/build.log" 2>&1) || { tail -20 "$out/build.log"; exit 1; }
exe=$out/target/release/secrets
"$exe" residue > "$out/residue.txt"
python3 -I harness-ct/tools/taint.py "$exe" blood > "$out/taint.txt"
objdump -d --no-show-raw-insn "$out/lib/libvy_sync.a" > "$out/dis.txt"
{ echo "overwrite, and who calls it:"
  awk '/^[0-9a-f]+ <.*>:$/ {f=$2} /call.*overwrite/ {print f, $0}' "$out/dis.txt" | sed 's/\$[0-9a-f]\{32\}//g' | sort | uniq -c
  objdump -dr --no-show-raw-insn "$out/lib/libvy_sync.a" | awk '/^[0-9a-f]+ <.*>:$/ {f=$2} /R_X86.*overwrite/ {print f, $NF}' | sed 's/\$[0-9a-f]\{32\}//g' | sort | uniq -c
  echo "in overwrite:"
  awk '/^[0-9a-f]+ <.*overwrite.*>:$/ {on=1} /^$/ {on=0} on' "$out/dis.txt" | grep -E 'memset|rep stos|sub .*rsp|>:$|vmov.*rsp' | head -20
} > "$out/overwrite.txt"
printf '#!/bin/sh\n/usr/bin/objdump "$@" | sed "s/<blood\\$sync_sync\\.vault\\.shares\\.p384\\./<blood\\$p384_p384./g"\n' > "$out/bin/objdump"; chmod +x "$out/bin/objdump"
PATH=$out/bin:$PATH python3 -I harness-ct/tools/branch_budget.py p384 "$out/lib/libvy_sync.a" > "$out/budget.txt" || echo "budget: something failed, see $out/budget.txt"
echo "$cc: done"
