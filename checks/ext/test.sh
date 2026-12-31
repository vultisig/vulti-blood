#!/bin/sh
# test.sh [CLONE]      the browser extension's JavaScript, without a vault: its messages against the one list (blood/ui_app/tests/d_messages_tests.blood; the app's side is that test), and with a
# clone of vultisig/vulti at v26.9 also the released unit checks and which box is which on the released sites (15 minutes; QUICK=1: made-up forms alone). Needs node, and Playwright's Chromium
# for the last. EXTENSION=FOLDER: that one, not blood/ext/browser (own.py's, with its own names). The whole walk with an app: chrome/run.py.
set -u
here=$(cd "$(dirname "$0")" && pwd); x=${EXTENSION:-$here/../../blood/ext/browser}; bad=0
node "$here/messages/run.mjs" "$x" || bad=1
node "$here/messages/run.mjs" --broken || bad=1
# The key: with Playwright's Chromium, or the browser that BROWSER names. A copy with a key that Chromium keeps for itself must fail.
b=${BROWSER:-$(node -e 'console.log(require("playwright").chromium.executablePath())' 2> /dev/null)}
if [ -x "$b" ]; then
    node "$here/keys.mjs" chromium "$b" "$x" || bad=1
    t=$(mktemp -d); cp -r "$x/." "$t"; sed -i.was 's/"Alt+Shift+L"/"Ctrl+Shift+N"/' "$t/manifest.json"
    if node "$here/keys.mjs" chromium "$b" "$t" | grep -q '^FAIL the browser gives it the key: "" for'; then echo "ok   a key that the browser keeps is noticed"; else echo "FAIL a key that the browser keeps is not noticed"; bad=1; fi
    rm -r "$t"
else echo "FAIL the key was not looked at: no Chromium (BROWSER=)"; bad=1; fi
if [ -n "${1:-}" ]; then
    node "$here/unit/run.mjs" "$1" "$x" || bad=1
    node "$here/boxes/same.mjs" "$1" --extension "$x" ${QUICK:+--no-sites} || bad=1
    node "$here/boxes/same.mjs" "$1" --extension "$x" --no-sites --forms 1500 --seed 3 --broken || bad=1
fi
exit $bad
