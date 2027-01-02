#!/bin/bash
# runner.sh PROGRAMS STEP      on a real Windows, in Git Bash: one of the checks of reports/windows/needs-windows.md. PROGRAMS: runner-build.sh's folder.
#   keys | port | times | door | accounts | pictures | web | walk | installer | msi | hand | browsers | fill | anew | never | killed | quit | looks | tests | fuzz | toolkit | fault | window     what each says is in its lines
#   rust                       builds the released app's crates here (mac/differential), for the two below
#   cases                      the core's cases, 24 groups, two seeds, answered by the Rust of this machine. They are piped, never written to a file.
#   speed                      the app's calls, Blood beside the Rust
# Test vaults and made-up keys alone. RUST: the folder of cargo's output.
set -uo pipefail; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd); p=$(cd "$1" && pwd) step=$2 t=$(mktemp -d); R=${RUST:-$root/target/win}; say() { echo "$@"; [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "$@" >> "$GITHUB_STEP_SUMMARY"; }
rust() { python3 "$here/cases_win.py" "$root" "$R/src" && (cd "$R/src/mac/differential" && CARGO_TARGET_DIR=$(cygpath -m "$R") CARGO_NET_GIT_FETCH_WITH_CLI=true cargo "$@"); }
# ONLY: a run by hand may name the steps it is for.
[ -z "${ONLY:-}" ] || [[ " $ONLY " == *" $step "* ]] || { echo "not in this run"; exit 0; }
case $step in
across) bash "$root/checks/picture-across/win.sh" "$p" "$p/across" | tee "$t/said"; r=${PIPESTATUS[0]}; grep "give the key" "$t/said" | while read -r l; do say "pictures across: $l"; done; exit $r ;;
keys) bad=0; for w in make again off; do echo "== $w"; "$p/cng.exe" $w | tr -d '\r' | tee "$t/$w" || bad=1; say "keys, $w: $(tail -1 "$t/$w")"; done; exit $bad ;;
port) bad=0; mkdir "$t/k"; for w in make again off; do echo "== $w"; "$p/keys-port.exe" $w "$(cygpath -m "$t/k")" | tr -d '\r' | tee "$t/$w" || bad=1; say "the port of the keys, $w: $(tail -1 "$t/$w")"; done
    "$p/keys-port.exe" bell | tr -d '\r' | tee "$t/bell" || bad=1; say "the bell that wakes the window: $(tail -1 "$t/bell")"
    powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$here/ends.ps1")" "$(cygpath -w "$p/keys-port.exe")" | tr -d '\r' | tee "$t/ends" || bad=1; say "this PC's addresses for the other device: $(tail -1 "$t/ends")"; exit $bad ;;
times) bash "$here/times.sh" "$p" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "the times of the app's files: $(tail -1 "$t/said")"; exit $r ;;
door) bash "$here/door.sh" "$p" | tee "$t/said"; r=$?; say "the helpers' door: $(tail -1 "$t/said")"; exit $r ;;
accounts) bash "$here/accounts.sh" "$p" | tee "$t/said"; r=$?; say "the accounts of one PC: $(tail -1 "$t/said")"; exit $r ;;
pictures) bash "$here/pictures.sh" "$p/keys-port.exe" 2>&1 | tee "$t/said"; r=$?; say "pictures, codes in photos, PDF: $(tail -1 "$t/said")"
    # The control wipes nothing: it has to leave some of the page. 3: no language pack here reads.
    c=$("$p/read-control.exe" | tr -d '\r'; exit "${PIPESTATUS[0]}"); k=$?; a=$("$p/read.exe" | tr -d '\r'; exit "${PIPESTATUS[0]}"); q=$?; say "the reader of cards, wiping nothing: $c"; say "the reader of cards: $a"; case $q$k in 01) ;; 00) say "  the control left nothing either: here this proves nothing"; [ "${RUNNER_ARCH:-}" = ARM64 ] || r=1;; 33) ;; *) r=1;; esac; exit $r ;;
web) bash "$here/web.sh" "$p" 2>&1 | tee "$t/said"; r=$?; say "a page of the web: $(tail -1 "$t/said")"; exit $r ;;
walk) bash "$root/blood/ui_app/walk.sh" "$p/vulti.exe" "$t/walk" > "$t/said" 2>&1; r=$?; cat "$t/said"; say "walk: $(head -1 "$t/said")"
    [ $r = 0 ] && grep -q ', 0 did not' "$t/said" || { grep -L '^ok ' "$t"/walk/log/*.txt | head -3 | xargs -r head -20; exit 1; } ;;
installer) NATIVE=1 SIGNS="$p/signs.exe" bash "$here/installer.sh" "$p/setup.exe" "$p/setup-next.exe" | tee "$t/said"; r=$?; say "installer: $(tail -1 "$t/said")"; exit $r ;;
msi) NATIVE=1 bash "$here/msi.sh" "$p/setup.msi" "$p/setup-next.msi" "$p/setup-next.exe" | tee "$t/said"; r=$?; say "the MSI: $(tail -1 "$t/said")"; exit $r ;;
hand) export MSYS2_ARG_CONV_EXCL='*'; export BROWSER; BROWSER=$(reg query 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe' /ve > /dev/null 2>&1 && echo Edge); bad=0; L=$(cygpath -u "${LOCALAPPDATA:?}")
    for n in "Vulti Blood" "Vulti Blood Screens"; do [ ! -e "$L/Programs/$n/vulti.exe" ] && [ ! -e "$L/$n" ] || { echo "$n or a vault of it is here already: this check would take it off"; exit 2; }
        # The app that a person starts looks for its other devices: from here it reaches nothing but this machine. No rule of the firewall's, no start.
        powershell -NoProfile -c "New-NetFirewallRule -DisplayName vulti-hand-test -Direction Outbound -Action Block -Program '$(cygpath -w "$L/Programs/$n/vulti.exe")' | Out-Null" || { echo "no rule of the firewall's: the app is not started"; exit 2; }; done
    # A release build makes no vault without Windows Hello, which these machines have not: the whole way is the test build's, with its stand-in keys.
    hand() { local n=$1 f=$2 as=$3 d r; d=$L/Programs/$n; echo "== $n, by $(basename "$f")"; case $f in *.exe) timeout 200 "$f" /S;; *) timeout 200 msiexec /i "$(cygpath -w "$f")" /qn /norestart;; esac || { say "$(basename "$f") does not install"; return 1; }
        export CAPTURE; CAPTURE=$(VB_KIND=${as:-test} PYTHONUTF8=1 "$(command -v python || command -v python3)" "$(cygpath -m "$root/release/names.py")" --say CAPTURE | tr -d '\r')
        timeout 900 powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$(cygpath -w "$here/by_hand.ps1")" "$(cygpath -w "$d/vulti.exe")" "$(cygpath -w "$t/$(basename "$f").d")" $as | tr -d '\r' | tee "$t/said"; r=$?; say "$(basename "$f") ($(sha256sum "$f" | cut -c1-64)), as a person: $(tail -1 "$t/said")"
        if [ -n "${4:-}" ]; then "$4"; fi
        case $f in *.exe) "$d/uninstall.exe" /S; for _ in $(seq 20); do [ -e "$d/uninstall.exe" ] || break; sleep 1; done;; *) msiexec /x "$(cygpath -w "$f")" /qn /norestart;; esac; rm -rf "${L:?}/$n"; return $r; }
    # A release build takes no switch of the runtime's or the toolkit's (blood/ui_app/in_release/no_switches.c); the test build beside it shows that they would be heard.
    switches() { local q; BLOOD_UI_FRAMES=$(cygpath -m "$t/$1.frames") BLOOD_RT_GUARD=1 "${@:2}" > /dev/null 2>&1 & sleep 12; q=$(cat /proc/$!/winpid); powershell -NoProfile -c "[int]((Get-Process -Id $q).VirtualMemorySize64 / 1GB)" | tr -d '\r'; taskkill /PID "$q" > /dev/null; for _ in $(seq 15); do kill -0 $! 2> /dev/null || break; sleep 1; done; taskkill /F /T /PID "$q" > /dev/null 2>&1; }
    heard() { "$p/begin.exe" own "$(cygpath -w "$L/Programs/Vulti Blood/vulti.exe")"; rm -rf "${L:?}/Vulti Blood"
        "$p/rings.exe" "$(cygpath -w "$L/Programs/Vulti Blood/vulti.exe")" | tr -d '\r' | tee "$t/rings" || bad=1; say "the rings of the first page: $(tail -1 "$t/rings")"; "$p/front.exe" | tr -d '\r' | tee "$t/front" || bad=1; say "the window comes to the front: $(tail -1 "$t/front")"; rm -rf "${L:?}/Vulti Blood"; mkdir -p "$t/sw"; local a b; a=$(switches test "$p/vulti.exe" window "$(cygpath -m "$t/sw")"); b=$(switches release "$L/Programs/Vulti Blood/vulti.exe"); n() { [ -e "$t/$1.frames" ] && wc -c < "$t/$1.frames" || echo none; }
        say "switches: the test build reserves $a GB and writes $(n test) bytes of frames, the release build $b GB and $(n release)"; [ "$(n release)" = none ] && [ "$(n test)" != none ] && [ "$b" -lt "$a" ] || { say "FAIL the release build hears a switch, or the test build does not"; bad=1; }; }
    # What the app tells a person to give an agent, done, from the installed copy.
    agent() { node "$(cygpath -w "$here/agent.mjs")" "$(cygpath -w "$p/keys-port.exe")" "$(cygpath -w "$L/Programs/Vulti Blood Screens")" | tee "$t/agent" || bad=1; say "the text for an agent, followed: $(tail -1 "$t/agent")"; }
    hand "Vulti Blood" "$p/release-setup.exe" release heard || bad=1; hand "Vulti Blood" "$p/release-setup.msi" release || bad=1
    export VULTI_TEST_KEYS=1; hand "Vulti Blood Screens" "$p/setup.exe" "" agent || bad=1; hand "Vulti Blood Screens" "$p/setup.msi" "" || bad=1
    powershell -NoProfile -c "Remove-NetFirewallRule -DisplayName vulti-hand-test"; exit $bad ;;
real) # OLD: the programs of an older build, built again from its own commit, with that build's by_hand.ps1. It goes on, makes a vault and a login in its window; this build goes over it and opens them.
    export MSYS2_ARG_CONV_EXCL='*' VULTI_TEST_KEYS=1 BROWSER CAPTURE; BROWSER=$(reg query 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe' /ve > /dev/null 2>&1 && echo Edge); bad=0 L=$(cygpath -u "${LOCALAPPDATA:?}") n="Vulti Blood Screens"; d=$L/Programs/$n
    [ ! -e "$d/vulti.exe" ] && [ ! -e "$L/$n" ] || { echo "$n or a vault of it is here already"; exit 2; }; o=$(cd "${OLD:?}" && pwd); CAPTURE=$(cat "$o/CAPTURE"); (cd "$o" && sha256sum -c sums) || { echo "FAIL the older build is not the one that people have"; exit 1; }
    powershell -NoProfile -c "New-NetFirewallRule -DisplayName vulti-hand-test -Direction Outbound -Action Block -Program '$(cygpath -w "$d/vulti.exe")' | Out-Null" || { echo "no rule of the firewall's: the app is not started"; exit 2; }
    put() { case $1 in *.exe) timeout 200 "$1" /S ;; *) timeout 200 msiexec /i "$(cygpath -w "$1")" /qn /norestart ;; esac; }
    hand() { timeout 900 powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$(cygpath -w "$1")" "$(cygpath -w "$d/vulti.exe")" "$(cygpath -w "$t/$x.d")" $2 | tr -d '\r' | tee "$t/said"; }
    for x in exe msi; do echo "== the older build's $x"; was=; put "$o/setup-0.0.1.$x" && hand "$o/by_hand.ps1" "" && was=$(sha256sum < "$d/vulti.exe") || bad=1; say "the older build by its $x: $(tail -1 "$t/said")"; taskkill /F /IM vulti.exe > /dev/null 2>&1; sleep 2
        echo "== this build's $x over it"; if [ -n "$was" ] && put "$p/setup.$x" && [ "$was" != "$(sha256sum < "$d/vulti.exe")" ]; then CAPTURE=$(VB_KIND=test PYTHONUTF8=1 "$(command -v python || command -v python3)" "$(cygpath -m "$root/release/names.py")" --say CAPTURE | tr -d '\r'); hand "$here/by_hand.ps1" again || bad=1; else echo "FAIL this build's $x does not go over it"; bad=1; fi; say "this build's $x over it: $(tail -1 "$t/said")"
        taskkill /F /IM vulti.exe > /dev/null 2>&1; sleep 2; case $x in exe) "$d/uninstall.exe" /S; for _ in $(seq 20); do [ -e "$d/uninstall.exe" ] || break; sleep 1; done ;; *) msiexec /x "$(cygpath -w "$p/setup.msi")" /qn /norestart ;; esac; rm -rf "${L:?}/$n"; CAPTURE=$(cat "$o/CAPTURE"); done
    powershell -NoProfile -c "Remove-NetFirewallRule -DisplayName vulti-hand-test"; exit $bad ;;
browsers) bash "$here/browsers.sh" "$p" | tee "$t/said"; r=$?; say "the browsers: $(tail -1 "$t/said")"; exit $r ;;
fill) bash "$here/fill.sh" "$p" | tee "$t/said"; r=$?; say "a login filled by the app itself: $(tail -1 "$t/said")"; exit $r ;;
anew) bash "$here/anew.sh" "$p" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "Start anew while another program holds a file: $(tail -1 "$t/said")"; exit $r ;;
never) bash "$here/never.sh" "$p" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "a disk that never answers: $(tail -1 "$t/said")"; exit $r ;;
toolkit) (cd "$t" && timeout 300 "$p/smoke.exe") > "$t/said" 2>&1; r=$?; cut -c1-700 "$t/said"; say "toolkit: exit $r; $(grep -cE -- '-> ok' "$t/said") ok, $(grep -E -- '-> FAILED' "$t/said" | sed 's/:.*//' | paste -sd' ')"; exit $r ;;
killed) export PYTHONUTF8=1; python "$here/killed.py" "$p" 2>&1 | tr -d '\r' | tee "$t/said"; r=${PIPESTATUS[0]}; say "killed in the middle of a save: $(grep '^ok   a save here' "$t/said" | cut -c6-); $(grep '^ok   both sides' "$t/said" | cut -c6-); $(tail -1 "$t/said")"
    python "$here/killed.py" "$p" --torn --parts=1 > "$t/torn" 2>&1; c=$?; say "killed, and the slots cut short after it: $(grep -c '^FAIL ended at' "$t/torn") seen"; grep -q '^FAIL ended at' "$t/torn" && [ $c != 0 ] || { tail -20 "$t/torn"; r=1; }; exit $r ;;
tests) export PYTHONUTF8=1; python "$here/cases_run.py" "$p" 2>&1 | tr -d '\r' | tee "$t/said"; r=${PIPESTATUS[0]}; say "the app's own tests: $(tail -1 "$t/said")"; exit $r ;;
looks) bash "$here/looks.sh" "$p" "$p/pictures" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "pictures of four pages: $(tail -1 "$t/said")"; exit $r ;;
quit) bash "$here/quit.sh" "$p" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "the session ends after Save: $(grep -E "^(ok|FAIL)" "$t/said" | cut -c6- | paste -sd";"); $(tail -1 "$t/said")"; exit $r ;;
fuzz) [ "${RUNNER_ARCH:-X64}" = X64 ] || { echo "libFuzzer is not there for Windows on ARM"; exit 0; }; bash "$here/fuzz.sh" 2>&1 | tee "$t/said"; r=${PIPESTATUS[0]}; say "fuzzed: $(grep -E '^(ok|FAIL)' "$t/said" | cut -c6- | paste -sd';'); $(tail -1 "$t/said")"; exit $r ;;
fault) bad=0; D=$(cygpath -u "$LOCALAPPDATA")/CrashDumps Q=$(cygpath -u "$ALLUSERSPROFILE")/Microsoft/Windows/WER U=$(cygpath -u "$LOCALAPPDATA")/Microsoft/Windows/WER; [ -d "$Q" ] || { echo "no folder of error reports at $Q"; exit 1; }; k='HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps'
    # This machine is told to keep a dump of every program that fails; the control shows that it does.
    MSYS2_ARG_CONV_EXCL='*' reg add "$k" /v DumpType /t REG_DWORD /d 2 /f > /dev/null; there() { find "$D" "$Q" "$U" -iname "*$1.exe*" 2>/dev/null | wc -l; }
    for x in n u a; do for e in fault-control fault; do b=$(there $e); r=$("$p/$e.exe" "!$x" 2>&1 | tr -d "\r"); for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do [ "$(there $e)" = "$b" ] || break; sleep 1; done; n=$(($(there $e) - b)); say "fault $x, $e: exit $r, $n new files of Windows' error reporting"
        if [ $e = fault ]; then [ $n = 0 ] || bad=1; elif [ $n = 0 ]; then say "  the control left nothing: this fault proves nothing"; [ $x = a ] || bad=1; fi; done; done
    # What a trap says does not reach whoever keeps standard error.
    "$p/fault-control.exe" q 2> "$t/loud" > /dev/null; "$p/fault.exe" q 2> "$t/still" > /dev/null; say "last words: the control's $(wc -c < "$t/loud") bytes, ours $(wc -c < "$t/still")"; [ -s "$t/loud" ] && [ ! -s "$t/still" ] || bad=1
    # The programs that ship, struck from outside while they run.
    mkdir "$t/w"; printf 'hold\t60\nend\n' > "$t/w/s.txt"
    for e in fault-control vulti-mcp vulti-native-host vulti; do
        case $e in fault-control) set -- "$p/$e.exe" w;; vulti) set -- "$p/$e.exe" walk "$(cygpath -m "$t/w")" "$(cygpath -m "$t/w/s.txt")";; *) set -- "$p/helpers/$e.exe";; esac
        b=$(there $e); r=$("$p/strike.exe" "$@" 2>&1 | tr -d '\r'); for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do [ "$(there $e)" = "$b" ] || break; sleep 1; done; n=$(($(there $e) - b)); say "struck, $e: exit $r, $n new files of Windows' error reporting"
        [ "$r" = c0000005 ] || bad=1; if [ $e = fault-control ]; then [ $n != 0 ] || bad=1; else [ $n = 0 ] || bad=1; fi; done; MSYS2_ARG_CONV_EXCL='*' reg delete "$k" /f > /dev/null; exit $bad ;;
window) (cd "$t" && "$p/vulti.exe" plain x.png; "$p/vulti.exe" window w > w.txt 2>&1 & echo $! > pid; sleep 15; powershell -NoProfile -File "$(cygpath -w "$here/picture.ps1")" "$(cygpath -w "$t/window.png")" | tr -d '\r' | tee colours; kill "$(cat pid)"; head -20 w.txt); mkdir -p "$p/pictures"; cp "$t/window.png" "$p/pictures/"; say "window: $(cat "$t/colours")"; [ "$(cut -d' ' -f1 "$t/colours")" -gt 200 ] ;;
rust) rust build --release --locked ;;
cases) gen=$R/release/vb-mac-cases.exe; export gen p
    one() { r=$("$gen" $2 1 $1 | "$p/test.exe" 2>&1 | tr -d '\r'); echo "$1 seed $2: $(grep -E 'wrong$|FAILED|trap' <<< "$r" | tail -1); $(grep '^deepest' <<< "$r")"; }; export -f one
    (cd "$root/mac/blood-ffi/broken" && ls ./*.txt) | sed 's#^\./##; s/\.txt$//' | grep -v '^threads$' | while read -r g; do echo "$g 1"; echo "$g 2"; done | xargs -P 4 -L 1 bash -c 'one $0 $1' | sort | tee "$t/said"
    python3 "$here/count.py" "$t/said" > "$t/sum"; r=$?; say "$(cat "$t/sum")"; exit $r ;;
speed) say "on $(powershell -NoProfile -c '(Get-CimInstance Win32_Processor | Select-Object -First 1).Name' | tr -d '\r')"; l=$(cygpath -m "$p"); all=0; for lib in vulti_blood vulti_blood_v3; do [ -e "$p/$lib.lib" ] || continue; rust rustc --release --locked --example speed -- --cfg speed --cfg 'lib="win"' -L "$l" -l static=speed_shim -l static=$lib -l bcrypt -l synchronization -l legacy_stdio_definitions || exit 1
    "$R/release/examples/speed.exe" | tr -d '\r' | tee "$t/said"; r=$?; [ $r = 0 ] || all=$r; say "$lib"; say '```'; say "$(cat "$t/said")"; say '```'; done; exit $all ;;
esac
