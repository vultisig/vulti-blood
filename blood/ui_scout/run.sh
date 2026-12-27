#!/bin/sh
# Repeats what reports/phase-5/scout.md says was run. No network.
#   run.sh imports   ported modules used as packages by another program
#   run.sh rust      a Blood program calling the Rust genpass through C
#   run.sh shell     AppKit window over Blood's list_model and genpass
#   run.sh probe     the same, driving itself, seen from another process
#   run.sh ui        tests the `ui` probes with no window, then builds five and
#                    works each from outside for under 30 s (they come to the front;
#                    needs Accessibility and Screen Recording permission)
#                    The sixth, clipboard, is built but never started here.
# Needs target/blood (scripts/build-blood.sh) and target/m-genpass.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=${VB_SCOUT_OUT:-$(mktemp -d)}
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 GIT_ALLOW_PROTOCOL=file GIT_NO_LAZY_FETCH=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's

shell() {
    cd "$here/native_shell"
    swiftc -O -j1 -import-objc-header bridge.h main.swift -L "$root/target/blood" -lvb_list_model -lvb_genpass \
        -Xlinker -rpath -Xlinker "$root/target/blood" -o "$out/native_shell"
}

case "${1:-}" in
imports)
    # The workspace has to sit above every member, and Blood refuses `..`
    # and symbolic links, so this uses copies.
    mkdir -p "$out/ws/ui_scout"
    cp -R "$root/blood/genpass" "$root/blood/list_model" "$out/ws/"
    cp -R "$here/imports" "$out/ws/ui_scout/"
    echo 'Workspace { members: ["genpass", "list_model", "ui_scout/imports"] }' > "$out/ws/workspace.blood"
    cd "$out/ws" && blood check imports && blood run imports.main ;;
rust)
    cd "$here/rust_core"
    mkdir -p native
    cp "$root/target/m-genpass/release/libvb_genpass.dylib" native/librust_genpass.dylib
    install_name_tool -id @rpath/librust_genpass.dylib native/librust_genpass.dylib
    codesign -f -s - native/librust_genpass.dylib
    cp native/librust_genpass.dylib "$out/"
    blood build rust_core.main -o "$out/rust_core" && "$out/rust_core" ;;
shell) shell; "$out/native_shell" ;;
probe)
    shell
    swiftc -O -j1 observe.swift -o "$out/observe"
    "$out/native_shell" --probe & pid=$!
    sleep 4; "$out/observe" $pid
    ps -o pid,rss,time -p $pid; sleep 10; ps -o pid,rss,time -p $pid
    wait $pid ;;
ui)
    cd "$here/ui_probe"
    blood check
    blood test ui_probe
    for p in counter fields rows menus windows clipboard bench; do
        blood build "ui_probe.$p.main" --release -o "$out/$p"
    done
    cd "$here/native_shell"
    swiftc -O -j1 observe.swift -o "$out/observe"
    swiftc -O -j1 drive.swift -o "$out/drive"
    "$out/bench"
    "$out/drive" "$out/counter" press:Press press:Press tree "shot:$out/a" idle
    "$out/drive" "$out/fields" focus:Name type:sam focus:Password type:tiger77 tree "shot:$out/b" idle
    "$out/drive" "$out/rows" focus:Search type:499 tree "shot:$out/c" idle
    "$out/drive" "$out/menus" cmd:45 cmd:45 press:Menu tree "shot:$out/d" "press:New login" tree idle
    "$out/drive" "$out/windows" press:Press press:Press tree "shot:$out/e" idle
    ls -l "$out" ;;
*) sed -n '2,11p' "$0"; exit 2 ;;
esac
