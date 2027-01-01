#!/bin/bash
# cases_app.sh WORKSPACE OUT [NAMESPACE ...]      the app's own tests as OUT/cases.exe and their list, OUT/cases.tsv, for ARCH (windows/pkg/toolchain/cc.sh), from a copy of WORKSPACE (windows/ui_shell/
# workspace.sh). The compiler is asked again until it agrees: it says in which tests nothing can fail, and which ask for what the test runner alone may have: those are left out, and named
# (cases_left.txt has the ones that are known, so that fewer rounds are needed).
set -eu; here=$(cd "$(dirname "$0")" && pwd); ws=$1 out=$2; shift 2; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; : > "$t/calm"; grep -v "^#" "$here/cases_left.txt" > "$t/left"
for n in $(seq 12); do
    rm -rf "$t/ws"; cp -r "$ws" "$t/ws"; cp "$t/calm" "$t/left" "$t/ws/"; python3 -B "$here/cases_app.py" "$t/ws" "$@" > /dev/null
    if (cd "$t/ws" && blood build app.cases.main --target "windows-$ARCH" -o "$out/cases.exe") > "$t/log" 2>&1; then
        cp "$t/ws/cases.tsv" "$out/"; sed "s/^/  asked for too much: /" "$t/left" | grep -vxFf <(sed "s/^/  asked for too much: /" "$here/cases_left.txt") || true; echo "the app's tests as a program: $(wc -l < "$out/cases.tsv"), $(wc -l < "$t/left") left out:"; grep -P '\tleft\t' "$out/cases.tsv" | cut -f5 | sed 's/^/  /'; exit 0; fi
    grep -E '^\[(check|access)\] rejected|^error: \[lower\] rejected' "$t/log" > "$t/no" || break
    grep unreachable_catch_arm "$t/no" | grep -oE 'case_[0-9]+' | cut -d_ -f2 | sort -u > "$t/c"; grep -v unreachable_catch_arm "$t/no" | sed -nE 's/.*\((vulti_app:)?(app[A-Za-z0-9_.]*)\) at .*/\2/p' | sed -E 's/.*\.case_([0-9]+)\.main$/\1/' | sort -u > "$t/l" || true
    # A call that this system has not: by the function that makes it.
    sed -nE 's/.*reachable on .*\((vulti_app|ui_shell)_(.*)_[0-9a-f]{20,}\).*/\2/p' "$t/no" | sort -u >> "$t/l"
    [ -s "$t/c" ] || [ -s "$t/l" ] || break; sort -u "$t/c" "$t/calm" -o "$t/calm"; [ -s "$t/c" ] || sort -u "$t/l" "$t/left" -o "$t/left"; [ "$(wc -l < "$t/left")" -lt 80 ] || break
done
grep -v '^warning' "$t/log" | cut -c1-900 | head -60; exit 1
