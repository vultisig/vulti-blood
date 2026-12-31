#!/bin/sh
# types.sh FOLDER      the iPhone app's workspace, made anew in FOLDER, and a check of all its types and services, on any system: for a gate that has no Mac.
# It needs what workspace.sh needs, with the compiler of release/pins (compiler.sh; `types.sh --compiler` says which), and no Apple SDK. About four minutes the first time on 4 cores.
# The packages beside the app are named: `check app` alone passes over a function of theirs that nothing calls. It links nothing: both libraries are built by
#   mkdir EMPTY; BLOOD_IOS_SDK=EMPTY BLOOD_IOS_SIMULATOR_SDK=EMPTY blood build app --target ios-sim-arm64 --emit staticlib -o OUT      (and ios-arm64)
set -eu
here=$(cd "$(dirname "$0")" && pwd); . "$here/compiler.sh"; to=${1:?the folder to make}
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
sh "$here/../workspace.sh" "$to" > "$to.log" 2>&1 || { tail -5 "$to.log" >&2; exit 2; }
rm -f "$to.log"; to=$(cd "$to" && pwd); cd "$to"; "$here/../../../blood/ui_app/kept.sh" push-iphone "$to" blood check app shell/ui_shell shell/ui_keys   # a verdict over the same inputs is kept (kept.sh)
# And what a phone gets: the same with its own keys, keychain and app group (enclave.py), which no simulator and no script has. On 31 December the first
# was green and this one was refused.
VB_ENCLAVE=1 VB_OVER_INSTALLED=yes sh "$here/../workspace.sh" "$to.phone" > "$to.log" 2>&1 || { tail -5 "$to.log" >&2; exit 2; }
rm -f "$to.log"; cd "$to.phone"; rc=0; "$here/../../../blood/ui_app/kept.sh" push-iphone-phone "$to.phone" blood check app shell/ui_shell shell/ui_keys || rc=$?
cd "$here"; rm -rf "$to.phone"; exit $rc
