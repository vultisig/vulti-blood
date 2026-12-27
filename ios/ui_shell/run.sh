#!/bin/sh
# run.sh DEVICE APP SHOTS [SCRIPT]     in the simulator DEVICE (a name or number of `xcrun simctl list devices`, of your own): installs APP, starts it by SCRIPT
# (drive.m says what is in one), a picture each second into SHOTS, and the app's own log. 40 seconds; TIME=N for others. FRESH=1: the app and its test vault go first.
set -eu
dev=${1:?a simulator} app=${2:?the app} shots=${3:?a folder for pictures} script=${4:-}; id=$(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist")
case "$id" in org.vulti.blood.*) ;; *) echo "run: $id is not the experiment's" >&2; exit 1 ;; esac
mkdir -p "$shots"; shots=$(cd "$shots" && pwd); xcrun simctl bootstatus "$dev" -b >/dev/null
[ -z "${FRESH:-}" ] || xcrun simctl uninstall "$dev" "$id" || true
xcrun simctl install "$dev" "$app"
[ -z "$script" ] || script=$(cat "$script")
SIMCTL_CHILD_CFLOG_FORCE_STDERR=YES SIMCTL_CHILD_VB_SCRIPT=$script xcrun simctl launch --terminate-running-process --stderr="$shots/log.txt" "$dev" "$id"
i=0; while [ $i -lt "${TIME:-40}" ]; do i=$((i + 1)); xcrun simctl io "$dev" screenshot ${SCREEN:+--display="$SCREEN"} "$shots/$(printf %03d $i).png" >/dev/null 2>&1 || true; sleep 1; done
# simctl opens a --stderr under /tmp or /private/tmp inside the simulator's own folder, not the Mac's.
[ -f "$shots/log.txt" ] || cp "$(xcrun simctl getenv "$dev" HOME)/${shots#/private/}/log.txt" "$shots/log.txt" 2>/dev/null || echo "run: no log" >&2
grep -E 'drive:|Vulti Blood' "$shots/log.txt" || true
