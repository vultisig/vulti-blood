#!/bin/sh
# A small stand-in for the two links. Exercise both rejection paths without a vault.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
keys=$here/../../mac/ui-shell/keys
LLD=${LLD:-$(command -v ld.lld-19 || command -v ld.lld)}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
cat > main.c <<'C'
#include <stdio.h>
extern int vulti_app_words(void);
int vulti_app_driver(void) {
    static const char usage[] = "walk FOLDER SCRIPT";
    return puts(usage);
}
#ifndef EXIT_CODE
#define EXIT_CODE 2
#endif
int main(void) { return vulti_app_words() < 0 ? EXIT_CODE : 0; }
C
link() {
    clang --ld-path="$LLD" -O2 -ffunction-sections -fdata-sections main.c "$keys/$1.c" -Wl,--gc-sections,--emit-relocs,--no-relax "-Wl,-Map,$2.map" -o "$2" "$3"
}
link driver walks -DEXIT_CODE=2
link no_driver app -DEXIT_CODE=2
link no_driver changed -DEXIT_CODE=3
python3 "$here/same.py" app walks
if python3 "$here/same.py" changed walks > error 2>&1; then exit 1; fi
grep -q 'changed or missing: main' error
if python3 "$here/same.py" walks walks > error 2>&1; then exit 1; fi
grep -q 'wrong entry points' error
echo "rejected a changed main and a retained driver"
