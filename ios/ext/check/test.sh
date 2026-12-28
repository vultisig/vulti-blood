#!/bin/sh
# test.sh NEWFOLDER [script that breaks <workspace>/app ...]      the iPhone's library as C calls it, on this machine over stand-ins: sheet_test.c, and the Mac's
# fill_test.c with the iPhone's words where they are others. No iPhone, no iOS and no Objective-C is in it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); fill=$here/../../../mac/ui-shell/extensions/fill; out=${1:?a new folder}; shift
"$here/../lib.sh" "$out" stand "$@" 2>&1 | grep -v '^ok: built' || true
[ -f "$out/libvulti_fill.a" ] || { echo "test: the library was not built" >&2; exit 2; }
sed -e 's/says(h, "Waiting for the code")/says(h, "Your other devices didn'"'"'t answer")/' -e 's/No vault on this device\./No vault on this device/g' "$fill/fill_test.c" > "$out/fill_test.c"
bad=0
for t in "$here/sheet_test.c" "$out/fill_test.c"; do
    n=$out/$(basename "$t" .c)
    clang -D_GNU_SOURCE -Wall -Wextra -Werror -O1 -Wl,--gc-sections -I "$out" "$t" "$out/libvulti_fill.a" -lm -lpthread -ldl -o "$n"
    stand=$(mktemp -d "$out/stand.XXXXXX"); VULTI_STAND=$stand "$n" || bad=1
done
ls -l "$out/sheet_test" | awk '{ print $5 " bytes, the program of the test, not stripped" }'
exit $bad
