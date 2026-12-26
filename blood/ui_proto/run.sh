#!/bin/sh
# Builds, drives and shows the prototype of reports/phase-5/prototype.md.
# No network, no files of Vulti's, and a pasteboard of its own.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> run.sh build
#                         takes the modules from git HEAD, checks, tests, builds
#   run.sh drive SCREEN   starts it, works it, and stops it, in under 30 s:
#                         unlock list keys entry kinds copy menus more look time memory idle
#   run.sh look           opens it for a person, for ten minutes at most
#                         (UP_GENERAL=1 run.sh look: copies to the real clipboard)
# `drive` shows its window and gives the front back at once. It works the program
# from inside it (mac/hooks.m): nothing is sent to the screen or to another program.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${UP_OUT:-/private/tmp/vulti_proto}
PATH="$PATH:$HOME/.blood/bin"   # whoever has 0.0.23 first in PATH gets it
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 GIT_ALLOW_PROTOCOL=file GIT_NO_LAZY_FETCH=1
mkdir -p "$out"

build() {
    : "${BLOOD_SRC:?a clone of github.com/anomalyco/blood at v0.0.23}"
    case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
    "$here/modules.sh" "$out/ws"
    cd "$out/ws"
    blood check proto
    blood test proto
    blood build proto.main --release -o "$out/proto"
    swiftc -O -j1 "$here/../ui_scout/native_in_blood/ax.swift" -o "$out/ax"
}

pid=
stop() {
    exec 3>&- || true
    [ -z "$pid" ] || kill "$pid" 2>/dev/null || true
    [ -z "$pid" ] || wait "$pid" 2>/dev/null || true
    pid=
    rm -f "$out/in"
}
trap stop EXIT
trap 'exit 1' INT TERM HUP PIPE

start() {
    rm -f "$out/in"; mkfifo "$out/in"
    env -u UP_GENERAL UP_HOOKS=1 UP_LIMIT=28 "$out/proto" < "$out/in" > "$out/log" 2>&1 &
    pid=$!
    echo "$pid" > "$out/pid"
    exec 3> "$out/in"
    sleep 1.2
}
do_() { echo "$*" >&3; sleep "${nap:-0.3}"; }
open_() { do_ unlock made-up; sleep 0.6; }
ax() { "$out/ax" "$pid" "$@" || true; }
finish() {
    sleep 0.3
    if kill -0 "$pid" 2>/dev/null; then echo "--- still running, stopping $pid"; else echo "--- IT HAD ENDED"; fi
    echo "--- the program said:"; cat "$out/log"
}

case "${1:-}" in
build) build ;;
drive)
    start
    case "${2:-}" in
    unlock)
        do_ see; ax tree; do_ tree; do_ shot "$out/unlock.png"
        do_ return; do_ shot "$out/unlock-empty.png"; do_ look dark; do_ shot "$out/unlock-dark.png"; do_ look light; do_ shot "$out/unlock-light.png"
        open_; do_ shot "$out/list.png" ;;
    list)
        open_; do_ see; do_ tree; do_ cmd f; do_ type bank; do_ shot "$out/search.png"
        do_ type zz; do_ shot "$out/none.png"; do_ escape
        do_ wheel 500 400 900; do_ wheel 500 400 900; do_ shot "$out/scrolled.png"
        do_ press Logins; do_ wheel 500 400 30000; do_ shot "$out/logins.png"
        do_ press Home/Repairs; do_ shot "$out/folder.png"; do_ press Money; do_ shot "$out/label.png"; do_ press Recent; do_ shot "$out/recent.png" ;;
    keys)
        open_; do_ down; do_ down; do_ down; do_ shot "$out/keys.png"; do_ tree; do_ return; do_ shot "$out/keys-open.png"
        do_ escape; do_ cmd f; do_ type mail; do_ shot "$out/keys-find.png"; do_ escape; do_ up; do_ shot "$out/keys-up.png"
        do_ tab; do_ tab; do_ shot "$out/keys-tab.png"; do_ see ;;
    entry)
        open_; do_ press 2FA; do_ down; do_ return; do_ shot "$out/entry.png"; do_ press Reveal; do_ shot "$out/entry-shown.png"
        do_ press "Open site"; do_ press "Open in a window"; sleep 1; do_ tree; do_ shot "$out/entry-site.png" ;;
    kinds)
        open_
        for k in Cards IDs Wi-Fi Notes; do do_ press "$k"; do_ shot "$out/list-$k.png"; do_ down; do_ return; do_ shot "$out/entry-$k.png"; done ;;
    copy)
        open_; do_ press Logins; do_ down; do_ return; do_ press "Copy password"; do_ board; do_ shot "$out/copied.png"; sleep 5.2; do_ board; do_ shot "$out/copied-over.png" ;;
    menus)
        do_ menubar; ax extras; open_; do_ press Logins
        do_ pick 1; do_ right 500 200; sleep 0.8; do_ board
        do_ pick 3; do_ right 500 200; sleep 0.8
        do_ press Sort; do_ shot "$out/sorts.png"; do_ tree; do_ press Username; do_ shot "$out/by-username.png"
        do_ menu "Sort by Newest"; do_ shot "$out/newest.png"
        do_ cmd l; sleep 0.5; do_ shot "$out/locked.png"; echo "=== after Cmd+L" >> "$out/log"; do_ tree ;;
    more)
        open_; do_ press Generator; do_ shot "$out/generator.png"; do_ tree; do_ press "More words"; do_ press Numbers; do_ shot "$out/generator-2.png"
        do_ escape; do_ press "Password health"; sleep 2; do_ shot "$out/health.png"; do_ tree ;;
    look)
        open_; do_ look dark; do_ shot "$out/list-dark.png"; do_ look light; do_ shot "$out/list-light.png"
        do_ size 620 480; do_ shot "$out/small.png"; do_ press "Hide sidebar"; do_ shot "$out/no-sidebar.png"; do_ size 1300 900; do_ shot "$out/large.png" ;;
    time)
        open_; do_ see; do_ cmd f; do_ type b; do_ shot "$out/time.png"; do_ key-back; do_ search-time; sleep 10.5; do_ escape; do_ scroll-time; sleep 4; do_ see; do_ mem ;;
    memory)
        do_ mem; sleep 4; do_ mem; open_; do_ mem; sleep 4; do_ mem; do_ press 2FA; do_ down; do_ return; do_ mem; sleep 5; do_ mem; do_ size 560 420; sleep 2; do_ mem ;;
    idle)
        do_ see; do_ idle 3; sleep 3; open_; do_ idle 4; sleep 4
        do_ press 2FA; do_ down; do_ return; do_ see; do_ idle 8; sleep 8; do_ see; do_ mem ;;
    *) sed -n '2,11p' "$0"; exit 2 ;;
    esac
    finish ;;
look) UP_LIMIT=${UP_LIMIT:-600} "$out/proto" ;;
*) sed -n '2,11p' "$0"; exit 2 ;;
esac
