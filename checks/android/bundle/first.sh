#!/bin/bash
# first.sh UNIVERSAL.apk SEEN     the release package on an emulator that is up: the network cut before it is installed and looked at again before each start; a PIN for the phone;
# the app installed as from the store's bundle; first.py. At the end what Android runs it as, and whether anything of it crashed.
set -uo pipefail; apk=$(realpath "$1"); mkdir -p "$2"; seen=$(realpath "$2"); mine=$(cd "$(dirname "$0")" && pwd); mkdir -p "$seen/none"
. "$mine/../takeover/lib.sh" "$seen/none"; P=org.vulti.blood
cut_() { [ "$(sh_ settings get global airplane_mode_on)" = 1 ] && ! sh_ 'ip route get 1.1.1.1 2> /dev/null' | grep -q ' dev ' || { say "the network is not cut"; exit 1; }; say "the network is cut"; }
a root > /dev/null; sleep 3; a wait-for-device; [ "$(sh_ id -u)" = 0 ] || { echo "no root shell"; exit 1; }
sh_ 'cmd connectivity airplane-mode enable; svc wifi disable; svc data disable; settings put system screen_off_timeout 2147483000; settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0; locksettings set-pin 1234' > /dev/null
sleep 3; cut_; open_; T=600 a install "$apk" | tail -1 | grep -q Success || { a install "$apk"; echo "it does not install"; exit 1; }
say "Android $(sh_ getprop ro.build.version.release), $(sh_ getprop ro.product.cpu.abilist); the app: $(sh_ "dumpsys package $P" | grep -oE 'primaryCpuAbi=[^ ]+|versionName=[^ ]+|versionCode=[0-9]+' | sort -u | tr '\n' ' ')"
cut_; owner_comes; python3 "$mine/first.py" $P; rc=$?; owner_goes; say "the PIN was asked $(wc -l < "$S/pins") times"
pid=$(sh_ pidof $P); say "it runs as: $(sh_ "readlink /proc/$pid/exe; grep -oE '/[^ ]*(libapp|base|split)[^ ]*' /proc/$pid/maps | sort -u" | tr '\n' ' ')"
crash=$(a logcat -d -b crash | grep -c "$P"); say "lines of a crash of it: $crash"; [ "$crash" = 0 ] || a logcat -d -b crash | grep -A12 "$P" | head -40
[ $rc = 0 ] || { why; exit 1; }; [ "$crash" = 0 ] || exit 1
grep -q 'primaryCpuAbi=x86_64' <<< "$(sh_ "dumpsys package $P")" || { say "its ABI is not x86_64"; exit 1; }; say "the x86-64 half: as expected"
