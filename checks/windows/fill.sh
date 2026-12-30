#!/bin/bash
# fill.sh PROGRAMS      in Git Bash on a real Windows with Chrome and Edge, as an administrator: the app itself with its window, a test vault with one login, its helper
# and its extension, and a page that is filled. The app's keys are the stand-in, which asks nobody. It may reach nothing but this machine (a rule of the firewall's).
# For a machine that is thrown away: it makes and removes the app's own folder, and the app writes in the account's registry.
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); export MSYS2_ARG_CONV_EXCL='HKCU;/ve;/f'; HOST=com.vulti.blood.screens.host
D="$(cygpath -u "$LOCALAPPDATA")/Vulti Blood Screens"; [ ! -e "$D" ] || { echo "the app's folder is here, and this test would take it away: $(ls -A "$D" | paste -sd' ')"; exit 2; }
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${3:0:300}\", not \"$2\""; fi | tee -a "$t/lines"; }
A="$t/app"; mkdir -p "$A"; cp "$p/vulti.exe" "$p/helpers/"*.exe "$p/symbols.otf" "$A/"; cp -r "$p/extension" "$A/extension"
powershell -NoProfile -c "New-NetFirewallRule -DisplayName vulti-fill-test -Direction Outbound -Action Block -Program '$(cygpath -wl "$A/vulti.exe")' | Out-Null" || { echo "no rule of the firewall's: the app is not started"; exit 2; }
# The vault, by the app's own scripts.
mkdir "$t/make"; cd "$t/make"; "$A/vulti.exe" plain "$(cygpath -m "$t/make")/42-totp.png"; "$A/vulti.exe" walk "$(cygpath -m "$t/make")" "$(cygpath -m "$root/blood/ui_app/scripts/create.txt")" > "$t/create" 2>&1; "$A/vulti.exe" walk "$(cygpath -m "$t/make")" "$(cygpath -m "$here/fill-login.txt")" > "$t/login" 2>&1
is "a vault with one login" "0 yes" "$(cat "$t/create" "$t/login" | grep -c '^FAIL') $(grep -q 'waitentries 1  1 entries' "$t/login" && echo yes)"
cp -r "$t/make" "$D"; VULTI_TEST_KEYS=1 "$A/vulti.exe" > "$t/said" 2>&1 & app=$!
for _ in $(seq 60); do [ -e "$D/browser.sock" ] && break; sleep 0.5; done
[ -e "$D/browser.sock" ] || { ls -la "$D"; tail -5 "$t/said"; powershell -NoProfile -c "Get-Process vulti | Format-List Id,Path,MainWindowTitle,CPU,Threads"; }
# What the button of Settings, Browsers does (`Now.InstallExtension`), by the same function.
"$p/keys-port.exe" browsers "$(cygpath -w "$A")" > /dev/null
is "the app opens its door, and the browsers are told of it" "yes yes" "$([ -e "$D/browser.sock" ] && echo yes) $(reg query "HKCU\\Software\\Google\\Chrome\\NativeMessagingHosts\\$HOST" /ve 2> /dev/null | grep -q REG_SZ && echo yes)"
E="$(cygpath -wl "$A")\\Vulti Extension"
for b in chrome edge; do
    timeout 240 node "$here/fill.mjs" $b "$E" > "$t/$b" 2>&1; cat "$t/$b"
    is "$b: the login's fields are filled" "localhost: 1 login, filled; username ok, password ok" "$(grep '^localhost' "$t/$b" | tr -d '\r')"
    is "$b: another site gets none" "username empty, password empty" "$(sed -n 's/^127.0.0.1: .*; //p' "$t/$b" | tr -d '\r')"
done
is "the app is still there" yes "$(kill -0 $app 2> /dev/null && echo yes)"
# The helper starts the app that stands beside it; here none does.
kill $app; wait $app 2> /dev/null; for _ in 1 2 3 4 5 6 7 8 9 10; do rm "$A/vulti.exe" 2> /dev/null && break; sleep 1; done; timeout 240 node "$here/fill.mjs" chrome "$E" > "$t/off" 2>&1; cat "$t/off"
is "without the app nothing is filled" "username empty, password empty" "$(sed -n 's/^localhost: .*; //p' "$t/off" | tr -d '\r')"
powershell -NoProfile -c "Remove-NetFirewallRule -DisplayName vulti-fill-test"
for b in 'Google\Chrome' 'Microsoft\Edge' 'BraveSoftware\Brave-Browser' Chromium Mozilla; do reg delete "HKCU\\Software\\$b\\NativeMessagingHosts\\$HOST" /f > /dev/null; done; cd /; sleep 1; powershell -NoProfile -c "Get-Process vulti-native-host,vulti-mcp,vulti -ErrorAction SilentlyContinue | Stop-Process -Force"; for _ in 1 2 3 4 5 6 7 8; do rm -rf "$D" 2> /dev/null; [ -e "$D" ] || break; sleep 1; done; rm -rf "/c/Users/Public/Vulti Blood Screens"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 8 ]
