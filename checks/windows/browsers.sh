#!/bin/bash
# browsers.sh PROGRAMS      in Git Bash on a real Windows with Chrome, Edge and Firefox, after installer.sh: what the app tells the browsers (browsers_win.blood),
# read back from the registry, and then by the browsers themselves: the extension's word on a page with a password field must come to the app's socket, as a
# browser's. For a machine that is thrown away: it writes in the account's registry, and makes and removes the app's own folder.
set -u; here=$(cd "$(dirname "$0")" && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); export MSYS2_ARG_CONV_EXCL='HKCU;/ve;/f'; HOST=com.vulti.blood.screens.host
D="$(cygpath -u "$LOCALAPPDATA")/Vulti Blood Screens"; [ ! -e "$D" ] || { echo "the app's folder is here: this test would take it away"; exit 2; }
mkdir -p "$D"; cp "$p/helpers/"*.exe "$D/"; cp -r "$p/extension" "$D/extension"; W=$(cygpath -w "$D")
ok() { if "${@:2}"; then echo "ok   $1"; else echo "FAIL $1"; fi | tee -a "$t/lines"; }
key() { reg query "HKCU\\Software\\$1\\NativeMessagingHosts\\$HOST" /ve 2>/dev/null | tr -d '\r' | sed -n 's/.*REG_SZ *//p'; }
"$p/keys-port.exe" browsers "$W" | tr -d '\r' | tee "$t/first"; "$p/keys-port.exe" browsers "$W" | tr -d '\r' > "$t/second"
ok "the first time nothing is replaced, nor the second" [ "$(grep -h ^replaced "$t/first" "$t/second" | sort -u)" = "replaced: false" ]
for b in 'Google\Chrome' 'Microsoft\Edge' 'BraveSoftware\Brave-Browser' Chromium; do ok "$b is told" [ "$(key "$b")" = "$W\\$HOST.json" ]; done
ok "Mozilla is told" [ "$(key Mozilla)" = "$W\\$HOST.firefox.json" ]
ok "the manifest names the helper" [ "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["path"])' "$W\\$HOST.json" | tr -d '\r')" = "$W\\vulti-native-host.exe" ]
for x in Chrome Edge Firefox; do ok "$x is seen here" grep -qx "$x: true" "$t/first"; done; ok "Vivaldi is not" grep -qx "Vivaldi: false" "$t/first"
"$p/keys-port.exe" door "$W" > "$t/said" 2>&1 & app=$!; sleep 2
for b in chrome edge firefox; do
    e="$W\\Vulti Extension"; [ $b != firefox ] || e="$e (Firefox)"; n=$(wc -l < "$t/said"); timeout 120 node "$here/browsers.mjs" $b "$e" 2>&1 | tail -20
    tail -n +$((n + 1)) "$t/said" | tr -d '\r' > "$t/$b"; cat "$t/$b"; ok "$b: the extension's word came to the app, as a browser's" grep -q '^heard browser+ .*"agent-fill".*"localhost"' "$t/$b"
    # The key that the app's texts name: a browser that keeps it for itself leaves the extension without one, and says nothing.
    k=chromium; case $b in chrome) x="$PROGRAMFILES\\Google\\Chrome\\Application\\chrome.exe";; edge) x="$(printenv 'ProgramFiles(x86)')\\Microsoft\\Edge\\Application\\msedge.exe";; *) k=firefox x="$PROGRAMFILES\\Mozilla Firefox\\firefox.exe";; esac
    timeout 90 node "$here/../ext/keys.mjs" $k "$x" "$e" | tee "$t/key"; ok "$b: the extension has the key that the app names" [ "$(grep -c '^ok ' "$t/key") $(grep -c '^FAIL' "$t/key")" = "$([ $k = firefox ] && echo 6 || echo 4) 0" ]
done
kill $app 2>/dev/null; wait $app 2>/dev/null
for b in 'Google\Chrome' 'Microsoft\Edge' 'BraveSoftware\Brave-Browser' Chromium Mozilla; do reg delete "HKCU\\Software\\$b\\NativeMessagingHosts\\$HOST" /f > /dev/null; done; sleep 1; powershell -NoProfile -c "Get-Process vulti-native-host,vulti-mcp,vulti -ErrorAction SilentlyContinue | Stop-Process -Force"; for _ in 1 2 3 4 5 6 7 8; do rm -rf "$D" 2> /dev/null; [ -e "$D" ] || break; sleep 1; done
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 17 ]
