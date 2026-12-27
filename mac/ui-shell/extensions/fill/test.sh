#!/bin/sh
# The extension's library as C calls it, on this machine over stand-ins (fill_stand.blood), by fill_test.c. No Mac, no macOS and no Objective-C is in it.
#   BLOOD_SRC=… BLOOD_STD_STORE=… test.sh <a workspace of its own> [script that breaks <workspace>/app ...]
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}
shift; "$here/lib.sh" "$ws" stand "$@" 2>&1 | grep -v '^ok: built' || true
[ -f "$ws/libvulti_fill.a" ] || { echo "test: the library was not built" >&2; exit 2; }
clang -Wall -Wextra -Werror -O1 -I "$ws" "$here/fill_test.c" "$ws/libvulti_fill.a" -lm -lpthread -ldl -o "$ws/fill_test"
stand=$(mktemp -d); trap 'rm -rf "$stand"' EXIT
VULTI_STAND=$stand "$ws/fill_test"
