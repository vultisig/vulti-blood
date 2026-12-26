#!/bin/sh
# Runs a11y_mac.m and the input method's part of shell_mac.m on Linux: build.sh <checkout of the toolkit> <output folder>
# Needs clang and GCC's libobjc (libobjc-13-dev). See fake/Cocoa/Cocoa.h for what this proves.
set -eu
src=$(cd "$1" && pwd)/pkg/ui/mac; mkdir -p "$2"; out=$(cd "$2" && pwd); cd "$(dirname "$0")"
gcc=$(dirname "$(gcc -print-file-name=libobjc.so)")
mkdir -p "$out/inc"; ln -sfn "$gcc/include/objc" "$out/inc/objc"  # its other headers would hide clang's
f="-fobjc-runtime=objfw -fconstant-string-class=NSConstantString -Ifake -I$src -I$out/inc -std=gnu2x -g -Wall -Wextra -Wno-deprecated-declarations -Wno-unused-function -Wno-arc-bridge-casts-disallowed-in-nonarc"
python3 mrc.py "$src/a11y_mac.m" > "$out/a11y_mac_mrc.m"
clang $f -c "$out/a11y_mac_mrc.m" -o "$out/a11y.o"
clang $f -w -c fake/fake.m -o "$out/fake.o"
python3 mrc.py "$src/smoke_mac.m" make_ax_node ax_parent_chain_acyclic verify_a11y_row_updates verify_a11y_headless > "$out/upstream.inc"
clang $f -I"$out" -c rows.m -o "$out/rows.o"
clang "$out/fake.o" "$out/a11y.o" "$out/rows.o" -L"$gcc" -lobjc -lm -Wl,--wrap=__objc_exec_class -o "$out/rows"
"$out/rows"
if grep -q UI_IME_SECURE "$src/shell_mac.m"; then  # since the merge with the secret fields
    python3 cut.py "$src/shell_mac.m" > "$out/cut.inc"
    clang $f -I"$out" -c ime.m -o "$out/ime.o"
    clang "$out/fake.o" "$out/ime.o" -L"$gcc" -lobjc -lm -lpthread -Wl,--wrap=__objc_exec_class -o "$out/ime"
    "$out/ime"
fi
