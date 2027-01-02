#!/bin/sh
# The page's words and help, from the released app at the pin (release/pins, VULTI_SRC): web-demo/page/words.pack and help.json. To be run whenever that pin or
# blood/i18n/own changes. A text that the app shows and no table has stops it, and so does a line of our own help that is out of step. The page is stamped by its next build.
#   words.sh <clone of vultisig/vulti that holds the commit>
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/..; from=${1:?a clone of vultisig/vulti}
pin=$(sed -n 's/^VULTI_SRC=//p' "$root/release/pins")
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
git -C "$from" archive "$pin" i18n/words site/help.json | tar -xf - -C "$w"
python3 -B "$root/blood/ui_app/words.py" --tables "$w/i18n/words"
python3 -B "$root/blood/ui_app/help-check.py" "$w"
python3 -B "$root/blood/i18n/pack.py" "$w/i18n/words" "$here/page/words.pack"
cp "$w/site/help.json" "$here/page/help.json"
