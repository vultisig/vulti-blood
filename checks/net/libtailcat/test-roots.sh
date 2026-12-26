#!/bin/sh
# A library built with --test-roots does not link into anything by mistake, and does with its allow-test-roots.o:
# test-roots.sh FOLDER_OF_TAILCAT_H SCRATCH
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$2"; d=$(cd "$2" && pwd); h=$(cd "$1" && pwd)
"$here/build.sh" "$h" "$d/t" --test-roots; "$here/build.sh" "$h" "$d/r"
echo '#include <stdio.h>
#include "tailcat.h"
int main(void) { char *s; tc_handle h; if (tc_build_info(&s, 0)) return 1; puts(s); return tc_client_new((char *)"{}", &h, 0) != TC_INVALID_ARGUMENT; }' >"$d/p.c"
l="${LDLIBS:--pthread -lm}"
if cc -I"$h" "$d/p.c" "$d/t/libtailcat.a" $l -o "$d/bad" 2>"$d/link.txt"; then echo "FAILED  it links without allow-test-roots.o"; exit 1; fi
grep -q link_allow_test_roots_o "$d/link.txt" || { echo "FAILED  another reason:"; cat "$d/link.txt"; exit 1; }
cc -I"$h" "$d/p.c" "$d/t/allow-test-roots.o" "$d/t/libtailcat.a" $l -o "$d/ok"; "$d/ok" | grep '"test_roots":true'
cc -I"$h" "$d/p.c" "$d/r/libtailcat.a" $l -o "$d/rel"; "$d/rel" | grep -v test_roots
[ ! -e "$d/r/allow-test-roots.o" ]; ! nm "$d/r/libtailcat.a" 2>/dev/null | grep link_allow_test_roots_o
echo "ok"
