#!/bin/sh
# Linux x86-64, LLD 19. Same BLOOD_SRC, UI_REV and BLOOD_STD_STORE as linux/ui_shell.
# Build an unsigned test pair in a new folder. Never start the desktop entry.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../..
LLD=${LLD:-$(command -v ld.lld-19 || command -v ld.lld)}
export LLD
mkdir "${1:?a new output directory}"
PAIR=$(cd "$1" && pwd)
export PAIR BLOOD_CC=$here/clang BLOOD_DIRECT_LD=0 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
sh "$root/linux/ui_shell/workspace.sh" "$PAIR/ws"
for v in driver no_driver; do
    clang -c -O2 -ffunction-sections "$root/mac/ui-shell/keys/$v.c" -o "$PAIR/$v.o"
done
# Exercise the Mac driver's C boundary over the Linux desktop services.
# Only this temporary workspace takes the Mac version of by_words.
sed '/^@target(os: "macos")/d' "$root/blood/ui_app/on_mac/by_words.blood" > "$PAIR/ws/app/core/by_words.blood"
cd "$PAIR/ws"
blood build app.main --symbols --release -o "$PAIR/main"
python3 "$here/same.py" "$PAIR/no_driver" "$PAIR/driver"
# Never launch either entry with zero arguments. The smaller one must refuse
# a walk before touching its folder. Run the scripted fixtures on the other.
unset VULTI_NET VULTI_LINK
export HOME=$PAIR/home XDG_DATA_HOME=$PAIR/home/data XDG_RUNTIME_DIR=$PAIR/home/run
mkdir -p "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
status=0
"$PAIR/no_driver" walk "$PAIR/unused" || status=$?
if [ "$status" != 2 ] || [ -e "$PAIR/unused" ]; then
    echo "the program without the driver did not refuse a walk cleanly" >&2
    exit 1
fi
"$root/blood/ui_app/devices.sh" "$PAIR/driver" "$PAIR/devices"
