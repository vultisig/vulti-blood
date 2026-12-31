#!/bin/sh
# app-on.sh WORKSPACE DB [TESTS ...]   the app's own tests with every device of theirs knowing more than one way (blood/ui_app/core/lanes.blood), in a workspace of
# blood/ui_app/workspace.sh, which it changes: what is sent then goes by the numbered link, and must do what it did. In lanes_tests the one with a device that does
# not know of it has to fail, and in auto_tests the one that counts the frames for one save: the link's own acknowledgements come on top. `blood` is the pinned one.
set -eu
w=$1 db=$2; shift 2; [ $# -gt 0 ] || set -- auto link share member two joined two_vaults asks renaming
cd "$w"
python3 - <<'P'
p = "app/core/link.blood"; s = open(p).read()
a = '-> Vec<u8> { f.get("ways.$called") ?? [] }'
b = '-> Vec<u8> { f.get("ways.$called") ?? std.bytes.of_str("${called}xxxxxxxx"[0..8]) }'
assert s.count(a) + s.count(b) == 1
open(p, "w").write(s.replace(a, b))
P
for t in "$@"; do [ ! -f "app/tests/${t}_tests.blood" ] || echo "$t: $(blood --db "$db" test "app.${t}_tests" 2>&1 | grep '^  fail\|^listed\|^ok listed' | cut -c1-240)"; done
