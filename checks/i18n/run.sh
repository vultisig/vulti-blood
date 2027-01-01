#!/bin/sh
# words.pack against the translators' files, then broken copies that must be caught. The same environment as blood/ui_app/workspace.sh
# (BLOOD_SRC, BLOOD_STD_STORE), and:  run.sh <clone of vultisig/vulti at 3f6bfc16> <a folder to make>
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel)
mkdir -p "$2/words"; to=$(cd "$2" && pwd); words=$to/words
# The translators' texts and, after them, what the app says besides (blood/i18n/own), as pack.py joins them.
python3 - "$1/i18n/words" "$root/blood/i18n/own" "$words" <<'P'
import json, sys
from pathlib import Path
a, own, to = map(Path, sys.argv[1:])
for f in a.glob("*.json"):
    d, o = json.loads(f.read_text("utf-8")), own / f.name
    for k, v in (json.loads(o.read_text("utf-8")) if o.is_file() else {}).items(): d.setdefault(k, v)
    (to / f.name).write_text(json.dumps(d, ensure_ascii=False), "utf-8")
P
sh "$root/blood/ui_app/workspace.sh" "$to/ws" > "$to/workspace.said"
cp "$here/words_tests.blood" "$to/ws/app/tests/i18n_words_tests.blood"
python3 "$root/blood/i18n/pack.py" "$words" "$to/words.pack"
python3 "$here/fixtures.py" "$words" "$to/fix"
cd "$to/ws"; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
run() { VB_WORDS=$1 VB_PACK=$2 blood test app -k i18n_tests --show-output < /dev/null > "$to/$3.said" 2>&1; }
bad=0
for c in "real $words $to/words.pack" "stored $words $to/fix/stored.pack" "rtl $to/fix/rtl $to/fix/rtl.pack"; do
    set -- $c
    if run "$2" "$3" "$1"; then echo "$1: passes"; grep -E '^(languages|test result)|passed' "$to/$1.said" | tail -3; else echo "$1: FAILS"; tail -30 "$to/$1.said"; bad=1; fi
done
# Each against the true files: the test must fail, and say the language.
for c in wrong-value:ko wrong-plural:pl missing-key:ja swapped-language:es missing-language:nl; do
    n=${c%:*}; l=${c#*:}
    if run "$words" "$to/fix/$n.pack" "$n"; then echo "$n: NOT caught"; bad=1
    elif grep -qE "^$l(:| )" "$to/$n.said"; then echo "$n: caught: $(grep -E "^$l(:| )" "$to/$n.said" | head -1)"
    else echo "$n: failed, but not for this"; tail -20 "$to/$n.said"; bad=1; fi
done
exit $bad
