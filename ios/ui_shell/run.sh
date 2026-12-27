#!/bin/sh
# run.sh DEVICE APP SHOTS [SCRIPT]     in the simulator DEVICE (a name or number of `xcrun simctl list devices`, of your own): installs APP, starts it by SCRIPT
# (drive.m says what is in one), a picture each second into SHOTS, and the app's own log. 40 seconds; TIME=N for others. FRESH=1: the app and its test vault go first. NO_COVER=1: the app switcher's cover is left out, to see that the check of the kept picture can fail.
set -eu
dev=${1:?a simulator} app=${2:?the app} shots=${3:?a folder for pictures} script=${4:-}; id=$(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist")
case "$id" in org.vulti.blood|org.vulti.blood.*) ;; *) echo "run: $id is not the experiment's" >&2; exit 1 ;; esac
mkdir -p "$shots"; shots=$(cd "$shots" && pwd); xcrun simctl bootstatus "$dev" -b >/dev/null
[ -z "${FRESH:-}" ] || xcrun simctl uninstall "$dev" "$id" || true
xcrun simctl install "$dev" "$app"
[ -z "$script" ] || script=$(cat "$script")
# The app's log, where simctl puts a --stderr under /tmp or /private/tmp: inside the simulator's own folder, not the Mac's.
log=$shots/log.txt; case "$shots" in /private/tmp/*|/tmp/*) log="$(xcrun simctl getenv "$dev" HOME)/${shots#/private/}/log.txt" ;; esac
rm -f "$log" "$shots/log.txt"     # a run before in the same folder
env SIMCTL_CHILD_CFLOG_FORCE_STDERR=YES "SIMCTL_CHILD_VB_SCRIPT=$script" ${NO_COVER:+SIMCTL_CHILD_VB_NO_COVER=1} xcrun simctl launch --terminate-running-process --stderr="$shots/log.txt" "$dev" "$id"
snap() { xcrun simctl io "$dev" screenshot ${SCREEN:+--display="$SCREEN"} "$shots/$1.png" >/dev/null 2>&1 || true; }
# A script that says `shot NAME` gets that picture and no other; `out NAME`: another app comes to the front (Settings), a picture of it, what iOS
# kept of ours for the app switcher is copied to SHOTS/NAME-kept, and ours comes back. Without either: a picture each second, as before.
if printf '%s' "$script" | grep -qE '^(shot|out) '; then
    end=$(( $(date +%s) + ${TIME:-40} )); seen=0
    while [ "$(date +%s)" -lt "$end" ]; do
        n=$(grep -cE '^drive: ((shot|out) .*: done|end)$' "$log" 2>/dev/null || true)
        while [ "$seen" -lt "${n:-0}" ]; do
            seen=$((seen + 1)); line=$(grep -E '^drive: ((shot|out) .*: done|end)$' "$log" | sed -n "${seen}p")
            case "$line" in
                "drive: shot "*) name=${line#drive: shot }; snap "${name%: done}" ;;
                "drive: out "*) name=${line#drive: out }; name=${name%: done}
                    xcrun simctl launch "$dev" com.apple.Preferences >/dev/null; sleep 3; snap "$name-other"
                    kept="$(xcrun simctl get_app_container "$dev" "$id" data)/Library/SplashBoard/Snapshots"
                    rm -rf "$shots/$name-kept"; [ ! -d "$kept" ] || cp -R "$kept" "$shots/$name-kept"
                    n=0; for k in "$shots/$name-kept"/*/*.ktx; do [ -f "$k" ] || continue; n=$((n + 1)); sips -s format png "$k" --out "$shots/$name-kept-$n.png" >/dev/null 2>&1 || true; done
                    xcrun simctl launch "$dev" "$id" >/dev/null; sleep 1; snap "$name-back" ;;
                "drive: end") end=0 ;;
            esac
        done
        sleep 0.2
    done
else
    i=0; while [ $i -lt "${TIME:-40}" ]; do i=$((i + 1)); snap "$(printf %03d $i)"; sleep 1; done
fi
[ "$log" = "$shots/log.txt" ] || cp "$log" "$shots/log.txt" 2>/dev/null || echo "run: no log" >&2
grep -E 'drive:|Vulti Blood' "$shots/log.txt" || true
