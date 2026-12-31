#!/bin/sh
# broken.sh WORKSPACE      a workspace of blood/ui_app/workspace.sh. The app's side of the list with one fault for each kind of message, all in one copy: the test has to say a line of each kind.
# The extension's side: node run.mjs --broken.
set -eu
w=$(cd "$1" && pwd); f=$w/app/screens/d_browser.blood; cp "$f" "$w/d_browser.kept"; trap 'mv "$w/d_browser.kept" "$f"' EXIT
python3 - "$f" <<'P'
import sys
s = open(sys.argv[1]).read()
for a, b in [('"status" => .Ok(.Status)', '"state" => .Ok(.Status)'), ('"front" => { let mark = text(m, "mark")', '"front" => { let mark = text(m, "vault")'), ('o.name("credentials")', 'o.name("rows")'), ('text(m, "query")', 'text(m, "text")'),
             ('url: text(m, "url")', 'url: text(m, "page")'), ('m.get("new_username")', 'm.get("newUsername")'), ('o.text("username", username)', 'o.text("user", username)'), ('o.text("cvv", k.cvv)', 'o.text("cvc", k.cvv)'),
             ('whole(s, "max", 0)', 'whole(s, "most", 0)'), ('o.text("codeId", code)', 'o.text("code", code)'), ('.Asked { id } => o.text("id", id)', '.Asked { id } => o.text("ask", id)'), ('o.text("state", "declined")', 'o.text("state", "denied")'),
             ('o.text("current", f.current)', 'o.text("password", f.current)'), ('o.name("sites")', 'o.name("hosts")'), ('yes(f, "current_password")', 'yes(f, "password")')]:
    if s.count(a) != 1: sys.exit(f"broken: {s.count(a)} times: {a}")
    s = s.replace(a, b)
open(sys.argv[1], "w").write(s)
P
cd "$w"; blood test app.messages_tests --show-output < /dev/null > broken.txt 2>&1 || true
n=0; for k in status front query find save edit add-code cards generate used code-ask code-ask-status agent-fill agent-sites agent-filled; do
    if grep -q "LINE [0-9]* {\"type\":\"$k\"" broken.txt; then n=$((n + 1)); else echo "NOT CAUGHT: $k"; fi; done
echo "$n of 15 kinds of message: a fault is noticed"; [ $n = 15 ]
