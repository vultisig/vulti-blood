#!/bin/bash
# beside.sh RELEASED.msi PROGRAMS      on a real Windows, in Git Bash: the released app's own installer and this one on one account (decision 73), then both measured: start, memory, size.
# PROGRAMS: runner-build.sh's. For a machine that has neither: it puts both on and takes both off. Made-up files alone stand for the released app's vault.
set -u; old=$(realpath "$1") p=$(realpath "$2") t=$(mktemp -d) good=0 bad=0; L=$(cygpath -u "${LOCALAPPDATA:?}") N="Vulti Blood"; O=$L/ProgramsVulti D=$L/Programs/$N; export MSYS2_ARG_CONV_EXCL='*'
ok() { if "${@:2}"; then good=$((good + 1)); echo "ok   $1"; else bad=$((bad + 1)); echo "FAIL $1"; fi; }; no() { ! "$@"; }
for x in "$O" "$D" "$L/Vulti" "$L/$N"; do [ ! -e "$x" ] || { echo "$x is here already: this check would take it off"; exit 2; }; done
# An app that a person starts looks for its other devices: from here it reaches nothing but this machine. No rule of the firewall's, no start.
for x in "$O/Vulti.exe" "$D/vulti.exe"; do powershell -NoProfile -c "New-NetFirewallRule -DisplayName vulti-beside-test -Direction Outbound -Action Block -Program '$(cygpath -w "$x")' | Out-Null" || { echo "no rule of the firewall's: neither app is started"; exit 2; }; done
msi() { msiexec "$1" "$(cygpath -w "$2")" /qn /norestart; }
hosts() { for b in 'Google\Chrome' 'Microsoft\Edge' 'BraveSoftware\Brave-Browser' Mozilla; do reg query "HKCU\\Software\\$b\\NativeMessagingHosts" /s 2>/dev/null; done; }
# All that is the released app's: its files, its store, its entries in the registry, its shortcuts.
theirs() { (cd "$L" && find ProgramsVulti Vulti -type f -print0 | sort -z | xargs -0 sha256sum); hosts | grep -v blood; reg query 'HKCU\Software\Classes\vulti' /s 2>/dev/null; reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall' /s 2>/dev/null | tr -d '\r' | awk '/^HKEY/ { ours = tolower($0) ~ /blood/ } !ours' | grep -i vulti
    find "$APPDATA/Microsoft/Windows/Start Menu" "$USERPROFILE/Desktop" -name '*Vulti*' ! -name '*Blood*' | sort; }
ours_off() { if [ "$1" = exe ]; then "$D/uninstall.exe" /S; for _ in $(seq 20); do reg query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\org.vulti.blood' > /dev/null 2>&1 || break; sleep 1; done; else msi /x "$p/release-setup.msi"; fi; }
ours_on() { if [ "$1" = exe ]; then "$p/release-setup.exe" /S; else msi /i "$p/release-setup.msi"; fi; }
runs() { "$1" & local k=$!; sleep 8; kill -0 $k 2>/dev/null; local r=$?; taskkill /F /T /PID "$(cat /proc/$k/winpid 2>/dev/null)" > /dev/null 2>&1; return $r; }
ok "the released installer ends well" msi /i "$old"; ok "the released app is there" test -s "$O/Vulti.exe"
mkdir -p "$L/Vulti/homes/0"; echo "a made-up store" > "$L/Vulti/homes/0/made-up"; reg add 'HKCU\Software\Google\Chrome\NativeMessagingHosts\com.vulti.host' /ve /d made-up /f > /dev/null; theirs > "$t/was"; echo "     $(wc -l < "$t/was") lines say what is the released app's"
for k in exe msi; do
    ok "$k: installs beside it" ours_on $k; ok "$k: is there" test -s "$D/vulti.exe"; theirs > "$t/now"; ok "$k: nothing of the released app's has changed" cmp -s "$t/was" "$t/now"; diff "$t/was" "$t/now" | head -5
    ok "$k: it runs beside the released app's files" runs "$D/vulti.exe"
    ours_off $k; ok "$k: is off again" no test -e "$D/vulti.exe"; theirs > "$t/now"; ok "$k: and the released app is as it was" cmp -s "$t/was" "$t/now"; diff "$t/was" "$t/now" | head -5
done
ours_on exe; echo "| | Released 26.9 | Blood |"; echo "|---|--:|--:|"
echo "| Installer (EXE), bytes | $(stat -c %s "${old%.msi}.exe" 2>/dev/null || echo -) | $(stat -c %s "$p/release-setup.exe") |"; echo "| Installer (MSI), bytes | $(stat -c %s "$old") | $(stat -c %s "$p/release-setup.msi") |"
echo "| Installed, MB | $(du -sb "$O" | awk '{printf "%.1f", $1 / 1048576}') | $(du -sb "$D" | awk '{printf "%.1f", $1 / 1048576}') |"
for i in 1 2 3 4 5; do for w in old new; do if [ $w = old ]; then rm -rf "${L:?}/Vulti"; "$p/begin.exe" 125,90,27 "$(cygpath -w "$O/Vulti.exe")"; else rm -rf "${L:?}/$N"; "$p/begin.exe" own "$(cygpath -w "$D/vulti.exe")"; fi | tr -d '\r' >> "$t/$w"; done; done
python3 - "$(cygpath -m "$t/old")" "$(cygpath -m "$t/new")" <<'P'
import statistics as st, sys
a, b = [[[float(x) for x in l.split()] for l in open(f)] for f in sys.argv[1:]]
for i, what in enumerate(["Until the first screen is there, ms", "Processor time in the first 8 s, ms", "Processor time in 5 s at rest, ms", "Private memory, MB", "Private working set, MB", "Threads woken in 5 s at rest, locked"]):
    f = lambda r: f"{st.median(x[i] for x in r):.0f} ({min(x[i] for x in r):.0f} to {max(x[i] for x in r):.0f})"
    print(f"| {what} | {f(a)} | {f(b)} |")
P
echo "The test build over a folder, whose window can be pictured: ms until a page is seen in it, and when Windows let the window go"
for i in 1 2 3 4 5; do rm -rf "$t/f"; mkdir "$t/f"; "$p/begin.exe" both "$(cygpath -w "$p/vulti.exe")" window "$(cygpath -m "$t/f")" 2>&1 | tr -d '\r' | grep -E "^let go|^ground|^[0-9-]+ |colours$" | paste -sd' '; done
ours_off exe; msi /x "$old"; ok "the released app goes off again" no test -e "$O/Vulti.exe"
reg delete 'HKCU\Software\Google\Chrome\NativeMessagingHosts\com.vulti.host' /f > /dev/null; rm -rf "${L:?}/Vulti" "${L:?}/$N"; powershell -NoProfile -c "Remove-NetFirewallRule -DisplayName vulti-beside-test"; echo "$good went well, $bad did not"; [ $bad = 0 ]
