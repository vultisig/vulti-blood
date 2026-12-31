#!/bin/sh
# types.sh FOLDER      the iPhone app's workspace, made anew in FOLDER, and a check of all its types and services, on any system: for a gate that has no Mac.
# It needs what workspace.sh needs, with the 0.0.25 compiler of the fork, and no Apple SDK. About four minutes the first time on 4 cores.
# It does not see what is there for Apple's systems alone (`@target`), and links nothing: both libraries are built by
#   mkdir EMPTY; BLOOD_IOS_SDK=EMPTY BLOOD_IOS_SIMULATOR_SDK=EMPTY blood build app --target ios-sim-arm64 --emit staticlib -o OUT      (and ios-arm64)
set -eu
here=$(cd "$(dirname "$0")" && pwd); to=${1:?the folder to make}
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
sh "$here/../workspace.sh" "$to" > "$to.log" 2>&1 || { tail -5 "$to.log" >&2; exit 2; }
rm -f "$to.log"; cd "$to"; "$here/../../../blood/ui_app/kept.sh" push-iphone "$to" blood check app   # a verdict over the same inputs is kept (kept.sh)
