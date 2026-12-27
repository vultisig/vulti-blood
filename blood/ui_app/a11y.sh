#!/bin/sh
# What a screen reader is told of each screen, and where Tab goes, with no window (tests/a11y.blood).
#   a11y.sh <folder made by workspace.sh> [faults|trees|known] [only screens with this in their name]
# faults: a line for each: group, file, screen, what is wrong (reports/ui/a11y-app.md says how to mend each kind).
# trees: the tree of each screen as well.  known: writes tests/a11y_known.blood anew, here and in the folder.
# The test itself (`test.sh`) fails only for a fault that is not in a11y_known.blood.
set -eu
here=$(cd "$(dirname "$0")" && pwd); how=${2:-faults}; cd "${1:?the workspace}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
out=$(mktemp); trap 'rm -f "$out" "$out".*' EXIT; export UI_A11Y="$out"
BLOOD_NO_VERDICT_CACHE=1 blood test app -k "screens as a screen reader" > "$out.log" 2>&1 || true
[ "$(ls "$out".[0-9] 2>/dev/null | wc -l)" = 10 ] || { cat "$out.log"; exit 2; }
cat "$out".[0-9] > "$out"
case $how in
faults) grep '^FAULT' "$out" | grep -F -- "| ${3:-}" | cut -c7- || true
    echo "$(grep -c '^FAULT' "$out") on $(grep -c '^== ' "$out") screens" ;;
trees) awk -v only="${3:-}" '/^== / { on = only == "" || index($0, only) } on' "$out" ;;
known) python3 - "$out" "$here/tests/a11y_known.blood" app/tests/a11y_known.blood <<'P'
import sys
all = [l[6:].rstrip('\n').split(' | ', 2)[1:] for l in open(sys.argv[1]) if l.startswith('FAULT ')]
q = lambda t: '"' + t.replace('\\', '\\\\').replace('"', '\\"').replace('$', '\\$') + '"'
body = '''/// What `a11y_tests.blood` finds and is known: the screen, the fault. Made by `a11y.sh <ws> known`. Mend one, take its line out.
namespace app.a11y

pub const KNOWN: [(str, str); %d] = [%s]
''' % (len(all), ''.join('\n    (%s, %s)' % (q(a), q(b)) for a, b in all) + ('\n' if all else ''))
for f in sys.argv[2:]: open(f, 'w').write(body)
print(len(all), 'known')
P
;;
esac
