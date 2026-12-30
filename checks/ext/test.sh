#!/bin/sh
# test.sh [CLONE]      the browser extension's JavaScript, without a vault: its messages against the one list (blood/ui_app/tests/d_messages_tests.blood; the app's side is that test), and with a
# clone of vultisig/vulti at v26.9 also the released unit checks and which box is which on the released sites (15 minutes; QUICK=1: made-up forms alone). Needs node, and Playwright's Chromium
# for the last. EXTENSION=FOLDER: that one, not blood/ext/browser (own.py's, with its own names). The whole walk with an app: chrome/run.py.
set -u
here=$(cd "$(dirname "$0")" && pwd); x=${EXTENSION:-$here/../../blood/ext/browser}; bad=0
node "$here/messages/run.mjs" "$x" || bad=1
node "$here/messages/run.mjs" --broken || bad=1
if [ -n "${1:-}" ]; then
    node "$here/unit/run.mjs" "$1" "$x" || bad=1
    node "$here/boxes/same.mjs" "$1" --extension "$x" ${QUICK:+--no-sites} || bad=1
    node "$here/boxes/same.mjs" "$1" --extension "$x" --no-sites --forms 1500 --seed 3 --broken || bad=1
fi
exit $bad
