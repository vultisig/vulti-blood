#!/bin/sh
# Repeats what reports/phase-5/native-in-blood.md says was run. No network.
#   run.sh build            builds the program and the two watchers
#   run.sh drive NAME       starts it, works it, and stops it; NAME is one of
#                           field tab click menus right scroll popup clip wipe
#   run.sh time             start time, memory and size, against ui_probe
#   run.sh look             opens it for a person, for ten minutes at most
# The windows come to the front for some seconds. `drive` needs Accessibility
# (and Screen Recording for the pictures); it never asks for either.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
out=${NIB_OUT:-/private/tmp/native_in_blood}
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 GIT_ALLOW_PROTOCOL=file GIT_NO_LAZY_FETCH=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
mkdir -p "$out"

build() {
    cd "$here"
    # The same locked packages as ui_probe, copied: nothing is fetched.
    [ -d .blood/pkgs ] || { mkdir -p .blood; cp -R ../ui_probe/.blood/pkgs .blood/pkgs; }
    cmp ../ui_probe/package.lock package.lock
    blood check
    blood build nib.main --release -o "$out/nib"
    swiftc -O -j1 ax.swift -o "$out/ax"
    swiftc -O -j1 ../native_shell/drive.swift -o "$out/drive"
    swiftc -O -j1 ../native_shell/observe.swift -o "$out/observe"
}

pid=
stop() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null || true
    pid=
    rm -f "$out/in"
}
trap stop EXIT
trap 'exit 1' INT TERM HUP PIPE

start() {
    rm -f "$out/in"; mkfifo "$out/in"
    NIB_HOOKS=1 NIB_LIMIT=28 "$out/nib" < "$out/in" > "$out/log" 2>&1 &
    pid=$!
    echo "$pid" > "$out/pid"
    exec 3> "$out/in"
    sleep 1.5
}
do_() { echo "$*" >&3; sleep 0.4; }
scan() { # one at a time: each stops the program while it looks
    n=$(grep -c '^scan' "$out/log" || true); do_ scan
    for i in 1 2 3 4 5 6 7 8 9 10; do [ "$(grep -c '^scan' "$out/log" || true)" -gt "$n" ] && break; sleep 0.5; done
}
ax() { "$out/ax" "$pid" "$@"; }
finish() { sleep 0.5; echo "--- the program said:"; cat "$out/log"; kill -0 "$pid" 2>/dev/null && echo "--- still running, stopping $pid" || echo "--- IT HAD ENDED"; }

case "${1:-}" in
build) build ;;
drive)
    start
    case "$2" in
    field)
        do_ state; ax focus:AXSecureTextField; do_ state
        ax set:AXSecureTextField=correct-horse-9 tree "shot:$out/field.png"
        do_ return; do_ state ;;
    tab)
        ax focus:AXTextField; do_ type sam; do_ state
        do_ tab; do_ state; do_ type hidden; do_ return
        do_ tab; do_ state; do_ type web
        do_ backtab; do_ state; do_ backtab; do_ type my; do_ state
        ax tree ;;
    menus)
        do_ menubar; ax extras
        do_ cmd l; do_ cmd n
        ax focus:AXSecureTextField; sleep 0.3; do_ cmd l; do_ cmd n
        ax "press:Sync now" "press:Lock from the tray" tree ;;
    right)
        do_ pick 0; do_ right 100 315; sleep 1; do_ pick 1; do_ control 100 375; sleep 1; do_ right 100 260; sleep 1
        ax tree ;;
    scroll)
        do_ lag; ax "shot:$out/scroll0.png"
        do_ wheel 100 350 30; ax "shot:$out/scroll1.png"; do_ state
        do_ lag
        for i in 1 2 3 4 5 6; do echo "wheel 100 350 12" >&3; sleep 0.05; done; sleep 0.4
        do_ lag; do_ state; ax "shot:$out/scroll2.png"
        do_ wheel 100 350 -300; do_ size 700 640; do_ state; do_ lag; ax "shot:$out/size.png" ;;
    popup)
        ax focus:AXSecureTextField; do_ state
        ax "press:Drawn menu"; do_ state; ax "shot:$out/popup.png"
        do_ type abc; do_ escape; do_ state; ax tree
        ax "press:Drawn menu"; do_ click 100 100; do_ state; ax tree "shot:$out/closed.png" ;;
    click)
        do_ click 100 96; do_ state; do_ type abc   # the native field
        do_ click 100 136; do_ state; do_ type web  # the drawn field under it
        do_ click 100 346; do_ state                # the native field in the list
        do_ wheel 100 300 200; do_ state; do_ type lost  # scrolled out of view
        do_ wheel 100 300 -200; do_ state; ax tree ;;
    clip)
        ax press:Copy; do_ board; sleep 3.2; do_ board ;;
    wipe)
        # 24 random letters: the program is told them masked, types them itself,
        # and looks for them in its own memory.
        mask=$(perl -e 'open R,"/dev/urandom"; read R,$b,24; printf "%02x", (97+ord($_)%26)^0x55 for split //,$b')
        ax focus:AXSecureTextField; do_ mask "$mask"; scan
        do_ secret; scan; do_ return; scan; sleep 1; scan ;;
    esac
    finish ;;
time)
    # ui_probe's counter is built in a copy, so as to leave that folder alone.
    [ -x "$out/counter" ] || {
        mkdir -p "$out/probe"; cp "$here"/../ui_probe/*.blood "$here/../ui_probe/package.lock" "$out/probe/"
        mkdir -p "$out/probe/.blood"; [ -d "$out/probe/.blood/pkgs" ] || cp -R "$here/../ui_probe/.blood/pkgs" "$out/probe/.blood/pkgs"
        (cd "$out/probe" && blood build ui_probe.counter.main --release -o "$out/counter")
    }
    [ -x "$out/native_shell" ] || (cd "$here/../native_shell" && swiftc -O -j1 -import-objc-header bridge.h main.swift \
        -L "$root/target/blood" -lvb_list_model -lvb_genpass -Xlinker -rpath -Xlinker "$root/target/blood" -o "$out/native_shell")
    ls -l "$out/nib" "$out/counter" "$out/native_shell"
    for i in 1 2 3 4 5; do for p in counter nib native_shell; do
        echo "$p: $(NIB_LIMIT=28 "$out/drive" "$out/$p" | grep 'on screen')"
    done; done
    for p in counter nib native_shell; do echo "$p"; NIB_LIMIT=28 "$out/drive" "$out/$p" idle | grep idle; done ;;
look) NIB_LIMIT=600 "$out/nib" ;;
*) sed -n '2,9p' "$0"; exit 2 ;;
esac
