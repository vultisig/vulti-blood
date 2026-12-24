#!/bin/sh
# Repeats what reports/phase-5/scout.md says was run. No network.
#   run.sh imports   ported modules used as packages by another program
#   run.sh rust      a Blood program calling the Rust genpass through C
#   run.sh shell     AppKit window over Blood's list_model and genpass
#   run.sh probe     the same, driving itself, seen from another process
#   run.sh ui        how far the six `ui` probes get (they need a download)
# Needs target/blood (scripts/build-blood.sh) and target/m-genpass.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=${VB_SCOUT_OUT:-$(mktemp -d)}
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 GIT_ALLOW_PROTOCOL=file GIT_NO_LAZY_FETCH=1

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
ui) cd "$here/ui_probe" && blood check ;;
*) sed -n '2,8p' "$0"; exit 2 ;;
esac
