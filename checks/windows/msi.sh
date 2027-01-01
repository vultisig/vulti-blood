#!/bin/bash
# msi.sh OLD.msi NEW.msi SETUP.exe      the app by its MSI (windows/pkg/msi.py): on, a newer one over it, off, and beside the EXE. As installer.sh: in a new Wine prefix, or with
# NATIVE=1 in Git Bash on a real Windows, in the account's own folders, for a machine that has no such app.
set -u; W=${WIN:-/opt/win} old=$(realpath "$1") new=$(realpath "$2") exe=$(realpath "$3"); P=$(mktemp -d); export WINEPREFIX=$P/prefix MSYS2_ARG_CONV_EXCL='*'; good=0 bad=0; N="Vulti Blood Screens" K='HKCU\Software\org.vulti.blood.screens'
if [ -n "${NATIVE:-}" ]; then wine() { timeout 200 "$@" 2>/dev/null; }; at() { cygpath -w "$1"; }; L=$(cygpath -u "$LOCALAPPDATA"); else wine() { timeout 200 "$W/wine.sh" "$@" 2>/dev/null; }; at() { echo "Z:$1" | tr / '\\'; }; wine wineboot -i > /dev/null; L=$(ls -d "$WINEPREFIX"/drive_c/users/*/AppData/Local | grep -v Public | head -1); fi
ok() { if "${@:2}"; then good=$((good + 1)); echo "ok   $1"; else bad=$((bad + 1)); echo "FAIL $1"; fi; }; no() { ! "$@"; }
# What Windows' list of programs says of it: the one number that a person is shown (decision 103).
V=$(sed -n 's/^VERSION=//p' "$(dirname "$0")/../../release/version"); X=${V%.*}.$((${V##*.} + 1))
# Windows keeps an MSI's line under HKLM, for one account too; from 26.256 on ours is under HKCU and that one hidden (msi.py).
listed() { for r in HKCU HKLM; do wine reg query "$r\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall" /s; echo; done | tr -d '\r' | awk -v n="$N" '/^HKEY/ { if (mine && !hid) print v; v = ""; mine = hid = 0 } / DisplayVersion / { v = $NF } / SystemComponent .*0x1$/ { hid = 1 } / DisplayName / { sub(/.*REG_SZ */, ""); if ($0 == n) mine = 1 } END { if (mine && !hid) print v }'; }
D="$L/Programs/$N" U=$(dirname "$(dirname "$L")"); menu="$U/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/$N.lnk"
[ ! -e "$D" ] && [ ! -e "$L/$N" ] || { find "$D" "$L/$N" 2>/dev/null | head; echo "the app is here already: this test would take it off"; exit 2; }
msi() { wine msiexec "$1" "$(at "$2")" /qn /norestart '/l*v' "$(at "$P")\\msi.log"; local r=$?; echo "     msiexec $1 $(basename "$2"): $r"; return $r; }
# What Windows Installer says of a failure, when it was not the wished one.
why() { [ -s "$P/msi.log" ] && tr -d '\0' < "$P/msi.log" | grep -aiE "error|return value 3|condition|not installed|failed" | grep -avE "ErrorDialog|^Property\(" | head -${1:-12} | cut -c1-300; }
hosts() { local n=0; for b in 'Google\Chrome' 'BraveSoftware\Brave-Browser' 'Microsoft\Edge' Chromium Mozilla; do wine reg query "HKCU\\Software\\$b\\NativeMessagingHosts\\com.vulti.blood.screens.host" /ve > /dev/null && n=$((n + 1)); done; echo $n; }
files="vulti.exe vulti-native-host.exe vulti-mcp.exe symbols.otf vulti.ico LICENSE.txt NOTICE THIRD-PARTY-NOTICES.md extension/manifest.json"
ok "a silent install ends well" msi /i "$old"; [ $bad = 0 ] || { why 40; tr -d '\0' < "$P/msi.log" | tail -30 | cut -c1-300; echo "$good went well, $bad did not"; exit 1; }
for f in $files; do ok "$f is there" test -s "$D/$f"; done; ok "the Start menu has it" test -s "$menu"; ok "the desktop has it" test -s "$U/Desktop/$N.lnk"
ok "Windows' list of programs has its version" test "$(listed)" = "$V"
ok "the program runs from there: a walk with no script" wine "$(at "$D/vulti.exe")" walk "$(at "$P/w")"
mkdir -p "$L/$N/slots"; echo vault > "$L/$N/slots/a"; for b in 'Google\Chrome' 'Microsoft\Edge'; do wine reg add "HKCU\\Software\\$b\\NativeMessagingHosts\\com.vulti.blood.screens.host" /ve /d x /f > /dev/null; done
ok "the EXE refuses beside it" no wine "$exe" /S; ok "and has changed nothing" test -s "$D/vulti.exe"
ok "the same again over itself" msi /i "$old"
was=$(sha256sum < "$D/vulti.exe"); b=$bad; ok "a newer one over it" msi /i "$new"; [ $bad = $b ] || why; ok "the program is the newer one's" no test "$was" = "$(sha256sum < "$D/vulti.exe")"; for f in $files; do ok "$f is there still" test -s "$D/$f"; done
ok "and the list has the newer one's alone" test "$(listed)" = "$X"
ok "the browsers still know the app" test "$(hosts)" = 2
ok "an older one is refused" no msi /i "$old"
b=$bad; ok "off again" msi /x "$new"; [ $bad = $b ] || why; for f in $files; do ok "$f is gone" no test -e "$D/$f"; done; ok "its folder is gone" no test -e "$D"
ok "the shortcuts are gone" no test -e "$menu"; ok "and the desktop's" no test -e "$U/Desktop/$N.lnk"; ok "what the browsers were told is gone" test "$(hosts)" = 0
ok "nothing of it is in the registry" no wine reg query "$K"; ok "the vault's folder stays" test "$(cat "$L/$N/slots/a")" = vault
ok "the EXE installs now" wine "$exe" /S; ok "and the MSI refuses beside it" no msi /i "$new"; ok "and has changed nothing here either" test -s "$D/uninstall.exe"
wine "$(at "$D/uninstall.exe")" /S; for _ in $(seq 20); do wine reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\org.vulti.blood.screens' > /dev/null 2>&1 || break; sleep 1; done
# Past 26.255, where Windows Installer's second place ends (windows/pkg/msi_version.py): with the two MSIs beside the others, which runner-build.sh makes when ONLY has "past".
p=$(dirname "$old"); if [ -f "$p/setup-255.msi" ]; then
    ok "26.255 goes on" msi /i "$p/setup-255.msi"; ok "and is in the list" test "$(listed)" = 26.255; was=$(sha256sum < "$D/vulti.exe"); ok "26.256 over it" msi /i "$p/setup-256.msi"; ok "and its program is there" no test "$was" = "$(sha256sum < "$D/vulti.exe")"
    l=$(listed); ok "and is in the list by the number that a person knows, alone: $(echo $l)" test "$l" = 26.256; ok "26.255 is refused now" no msi /i "$p/setup-255.msi"
    ok "26.256 again over itself" msi /i "$p/setup-256.msi"; ok "and the list says the same" test "$(listed)" = 26.256; ok "off again" msi /x "$p/setup-256.msi"; ok "and the list has nothing" test -z "$(listed)"
fi
# Each older one that is beside it (runner-build.sh, when ONLY has "from"), straight to this one.
for f in "$p"/from-*.msi; do [ -f "$f" ] || continue; x=$(basename "$f" .msi); x=${x#from-}
    ok "$x goes on" msi /i "$f"; ok "and is in the list" test "$(listed)" = "$x"; ok "$V over $x" msi /i "$old"; ok "and the list has it alone" test "$(listed)" = "$V"; ok "$x is refused now" no msi /i "$f"
    ok "the vault's folder is as it was" test "$(cat "$L/$N/slots/a")" = vault; ok "off again" msi /x "$old"; ok "and the list has nothing" test -z "$(listed)"; done
rm "$L/$N/slots/a"; rmdir "$L/$N/slots" "$L/$N" "$D"; find "$D" "$L/$N" 2>/dev/null | head; echo "$good went well, $bad did not"; [ $bad = 0 ]
