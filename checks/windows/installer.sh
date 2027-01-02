#!/bin/bash
# installer.sh OLD-SETUP.exe NEW-SETUP.exe     puts the app on, over itself, over an older one, and off again, in a new Wine prefix. WINE IS NOT WINDOWS.
# WIN: the tools. NATIVE=1, in Git Bash on a real Windows: with no Wine, in the account's own folders, for a machine that has no such app. The setups: runner-build.sh's: release/version's VERSION, and the next.
set -u; W=${WIN:-/opt/win} old=$(realpath "$1") new=$(realpath "$2"); P=$(mktemp -d); export WINEPREFIX=$P/prefix; good=0 bad=0; N="Vulti Blood Screens"
V=$(sed -n 's/^VERSION=//p' "$(dirname "$0")/../../release/version") || exit 2; X=${V%.*}.$((${V##*.} + 1))   # the one number that a person is shown (decision 103)
if [ -n "${NATIVE:-}" ]; then export MSYS2_ARG_CONV_EXCL='/S;/v;/ve;/d;/f;HKCU'; wine() { [ "$1" != wineboot ] || return 0; timeout 100 "$@" 2>/dev/null; }
else wine() { timeout 100 "$W/wine.sh" "$@" 2>/dev/null; }; fi
ok() { if "${@:2}"; then good=$((good + 1)); echo "ok   $1"; else bad=$((bad + 1)); echo "FAIL $1"; fi; }
no() { ! "$@"; }
wine wineboot -i > /dev/null; if [ -n "${NATIVE:-}" ]; then L=$(cygpath -u "$LOCALAPPDATA") C=$(cygpath -u "$PROGRAMFILES"); else L=$(ls -d "$WINEPREFIX"/drive_c/users/*/AppData/Local | grep -v Public | head -1) C="$WINEPREFIX/drive_c/Program Files"; fi; D="$L/Programs/$N"
[ ! -e "$D" ] && [ ! -e "$L/$N" ] || { echo "the app is here already: this test would take it off"; exit 2; }
U=$(dirname "$(dirname "$L")"); menu="$U/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/$N.lnk"
reg() { wine reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\org.vulti.blood.screens' /v "$1" | tr -d '\r' | sed -n 's/.*REG_[A-Z]* *//p'; }
tables() {
    local packaged
    packaged=$(dirname "$1")
    if [ -f "$packaged/words.pack" ]; then
        ok "$2 keeps the translation pack" cmp -s "$packaged/words.pack" "$D/words.pack"
        ok "$2 keeps English plurals" cmp -s "$packaged/words/en.json" "$D/words/en.json"
    fi
}
# What the released app has on a PC, made up here at the places its own source names (desktop/build.gradle.kts, WindowsPlatform.kt): the two are apart (decision 73).
theirs() { for f in "$L/Programs/Vulti/Vulti.exe" "$L/Vulti/main.vault" "$L/Vulti/secrets/a.bin" "$L/Vulti/com.vulti.host.json" "$U/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Vulti/Vulti.lnk"; do echo "$f"; done; }
BESIDE=; if [ ! -e "$L/Vulti" ] && [ ! -e "$L/Programs/Vulti" ]; then BESIDE=1
    theirs | while read -r f; do mkdir -p "$(dirname "$f")"; echo "released $f" > "$f"; done
    for b in 'Google\Chrome' 'Microsoft\Edge' Mozilla; do wine reg add "HKCU\\Software\\$b\\NativeMessagingHosts\\com.vulti.host" /ve /d released /f > /dev/null; done; fi
beside() { [ -n "$BESIDE" ] || return 0
    ok "$1: the released app's files are as they were" test "$(theirs | while read -r f; do [ "$(cat "$f" 2>/dev/null)" = "released $f" ] && echo y; done | wc -l | tr -d ' ')" = 5
    ok "$1: and what it told the browsers" test "$(for b in 'Google\Chrome' 'Microsoft\Edge' Mozilla; do wine reg query "HKCU\\Software\\$b\\NativeMessagingHosts\\com.vulti.host" /ve; done | grep -c 'REG_SZ *released')" = 3; }
ok "a silent install ends well" wine "$old" /S
beside "installed"
for f in vulti.exe vulti-native-host.exe vulti-mcp.exe symbols.otf vulti.ico LICENSE.txt uninstall.exe; do ok "$f is there" test -s "$D/$f"; done
tables "$old" "install"
for f in NOTICE THIRD-PARTY-NOTICES.md; do ok "$f is there" test -s "$D/$f"; done
ok "the Start menu has it" test -s "$menu"
ok "the desktop has it" test -s "$U/Desktop/$N.lnk"
ok "Windows' list of programs has its version" test "$(reg DisplayVersion)" = "$V"
ok "it installs for this account alone" no test -e "$C/$N"
ok "the browser extension is there" test -s "$D/extension/manifest.json"
mkdir -p "$L/$N/slots"; echo vault > "$L/$N/slots/a"; echo mine > "$D/mine.txt"
ok "the program runs from there: a walk with no script" wine "$D/vulti.exe" walk "$P/w"
ok "the same again over itself" wine "$old" /S
# A helper that runs, as a browser's does: it waits at its stdin.
sleep 30 | wine "$D/vulti-mcp.exe" & sleep 2
ok "a newer one over it, with a helper open" wine "$new" /S
tables "$new" "upgrade"
ok "the helper is there anew" test -s "$D/vulti-mcp.exe"
ok "the version is the newer one's" test "$(reg DisplayVersion)" = "$X"
if [ -n "${SIGNS:-}" ]; then ok "Windows finds its icon, its name and the version in it" test "$(wine "$SIGNS" "$(if [ -n "${NATIVE:-}" ]; then cygpath -w "$D/vulti.exe"; else echo "Z:$D/vulti.exe"; fi)" | tr -d '\r')" = "$N | $X, not reviewed by an outside cryptographer | $X.0.0 | 1 icon, its largest picture 67624 bytes | manifest there"; fi
ok "the vault's folder is as it was" test "$(cat "$L/$N/slots/a")" = vault
ok "off again" wine "$D/uninstall.exe" /S; for _ in $(seq 20); do wine reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\org.vulti.blood.screens' > /dev/null 2>&1 || break; sleep 1; done   # its last deed
for f in vulti.exe vulti-native-host.exe vulti-mcp.exe symbols.otf vulti.ico LICENSE.txt uninstall.exe; do ok "$f is gone" no test -e "$D/$f"; done
ok "the translation pack is gone" no test -e "$D/words.pack"
ok "English plurals are gone" no test -e "$D/words/en.json"
for f in NOTICE THIRD-PARTY-NOTICES.md; do ok "$f is gone" no test -e "$D/$f"; done
ok "the extension is gone" no test -e "$D/extension"
ok "the shortcuts are gone" no test -e "$menu"; ok "and the desktop's" no test -e "$U/Desktop/$N.lnk"
ok "Windows' list has it no more" test -z "$(reg DisplayVersion)"
ok "a file that is not ours stays" test -s "$D/mine.txt"
ok "the vault's folder stays" test "$(cat "$L/$N/slots/a")" = vault
beside "off again"
# Each older one that is beside it (runner-build.sh, when ONLY has "from"), straight to this one.
gone() { for _ in $(seq 20); do wine reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\org.vulti.blood.screens' > /dev/null 2>&1 || return 0; sleep 1; done; return 1; }
for f in "$(dirname "$old")"/from-*.exe; do [ -f "$f" ] || continue; x=$(basename "$f" .exe); x=${x#from-}
    ok "$x goes on" wine "$f" /S; ok "and is in the list" test "$(reg DisplayVersion)" = "$x"; ok "$V over $x" wine "$old" /S; ok "and the list says it" test "$(reg DisplayVersion)" = "$V"
    ok "the vault's folder is as it was" test "$(cat "$L/$N/slots/a")" = vault; ok "off again" wine "$D/uninstall.exe" /S; ok "and the list has nothing" gone; done
# What this test made, by name.
if [ -n "$BESIDE" ]; then theirs | while read -r f; do rm "$f"; done; rmdir "$L/Vulti/secrets" "$L/Vulti" "$L/Programs/Vulti" "$U/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Vulti" 2>/dev/null
    for b in 'Google\Chrome' 'Microsoft\Edge' Mozilla; do wine reg delete "HKCU\\Software\\$b\\NativeMessagingHosts\\com.vulti.host" /f > /dev/null; done; fi
rm "$L/$N/slots/a" "$D/mine.txt"; rmdir "$L/$N/slots" "$L/$N" "$D"; find "$D" "$L/$N" 2>/dev/null | head
echo "$good went well, $bad did not"; [ $bad = 0 ]
