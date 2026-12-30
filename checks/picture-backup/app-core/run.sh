#!/bin/sh
# The storage half of a vault that opens with its picture alone, without the toolkit or a screen (README.md).
#   run.sh <new folder> [broken]
# BEFORE=<commit>: the core from before it, which must read what this one writes, and the other way round.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
BEFORE=${BEFORE:-64c6ff3be}
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
rm -rf "$out/old" "$out/new" "$out/src" "$out/x"; mkdir -p "$out/src" "$out/x/old" "$out/x/new"
# With its history, which make.sh asks for the ports.
git clone -q --shared --no-checkout "$root" "$out/src"
git -C "$out/src" checkout -q "$BEFORE"
VB_ROOT=$out/src sh "$here/make.sh" "$out/old"
sh "$here/make.sh" "$out/new"
tests=$root/blood/ui_app/tests bad=0
red() { bad=1; echo "RED: $1"; }
# core_tests' helpers, and the one of its tests that needs no screen and no picture.
sed '/^test "/,$d' "$tests/core_tests.blood" > "$out/core_tests.blood"
awk '/^test "made, saved, locked/{p=1} p{print} p&&/^}/{exit}' "$tests/core_tests.blood" >> "$out/core_tests.blood"
go() { (cd "$out/$1/app" && blood test $2 --show-output > "$out/$3.log" 2>&1) || red "$3"; grep '^ok\|^listed\|read:\|places:' "$out/$3.log" | sort -u; }
for w in old new; do
    [ $w = old ] && o=new || o=old
    t=$out/$w/app/tests; cp "$out/core_tests.blood" "$tests/picture_read_back.blood" "$t/"
    sed "s#@DIR@#$out/x/$w#" "$here/compat_write.blood" > "$t/compat_write_tests.blood"
    same=; [ $w = old ] || same='assert !o.stored.picture_only() \&\& o.stored.boxes()?.is_empty() \&\& app.backup.needs_code(app.backup.make(o, false, T0 + 22)?.data)?'
    sed "s#@DIR@#$out/x/$o#; s#@SAME@#$same#" "$here/compat_read.blood" > "$t/compat_read_tests.blood"
done
for w in old new; do go $w app.compat_write_tests "$w-writes"; done
for w in old new; do go $w app.compat_read_tests "$w-reads"; done
sed "s#@DIR@#$out/x/new#" "$here/compat_back.blood" > "$out/new/app/tests/compat_back_tests.blood"
go new app.compat_back_tests new-after-old
rm "$out"/new/app/tests/compat_*; cp "$tests/alone_key_tests.blood" "$out/new/app/tests/"
go new "" tests
[ "${2:-}" != broken ] || python3 "$here/broken.py" "$out" || red "broken copies"
exit $bad
