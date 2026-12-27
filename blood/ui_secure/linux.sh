#!/bin/sh
# What of the secure pieces can be shown without a Mac:
#   linux.sh trap    a Blood program that traps, ends or is killed after a copy leaves an empty
#                    clipboard (a file stands for it); without the guard the copy stays
#   linux.sh probe   checks the probe and compiles it for macos-arm64, up to Apple's compiler
#   linux.sh ax      the accessibility bridge with a shown secret, over a stand-in for AppKit (needs GCC's libobjc)
#   linux.sh keys    the Mac shell's event pump with several keys waiting at once, over the same stand-in: a key goes
#                    to the field that has the focus when its turn comes
#   linux.sh words   what the Linux host's text caches keep after `forget_drawn`, with the real HarfBuzz, FreeType and Fontconfig
#                    (their libraries are enough, no headers), without a window or a GPU
#   linux.sh cost    size of a small stripped program and time a key, with a plain field, a secure one and the editor of several lines
#   linux.sh broken  wrong copies of the toolkit, which its tests must notice (some minutes)
# BLOOD_SRC is a clone of vultisig/blood at vulti/ui-secure; the first `blood` in PATH is the fork.
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?a clone of vultisig/blood at vulti/ui-secure}"
BLOOD_SRC=$(cd "$BLOOD_SRC" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
case "${1:-}" in
trap)
    cp -R "$here/trap" "$work/trap"; cp "$BLOOD_SRC/pkg/ui/ui_secret.h" "$work/trap/"
    (cd "$work/trap" && blood build uitrap.main -o "$work/uitrap")
    export UITRAP_CLIP=$work/clip; bad=0
    try() { # name, expected exit code, expected text half a second later
        echo old > "$UITRAP_CLIP"
        if [ "$1" = killed ]; then
            UITRAP_HOW=stay "$work/uitrap" & p=$!; sleep 0.3; grep -q test-value "$UITRAP_CLIP" || { echo "killed: nothing was copied"; bad=1; }
            kill -9 $p; code=0; wait $p 2>/dev/null || code=$?
        else code=0; UITRAP_HOW=$1 "$work/uitrap" 2>/dev/null || code=$?; fi
        sleep 0.5; left=gone; grep -q test-value "$UITRAP_CLIP" && left=there
        if [ "$code" = "$2" ] && [ $left = "$3" ]; then r=PASS; else r=FAIL; bad=1; fi
        echo "$r $1${UITRAP_NO_GUARD:+, no guard}: exit $code, the copy is $left"
    }
    try trap 101 gone; try return 0 gone; try killed 137 gone
    UITRAP_NO_GUARD=1; export UITRAP_NO_GUARD; try trap 101 there
    exit $bad ;;
probe)
    . "$here/workspace.sh"; probe_workspace "$work"
    cd "$work" && blood check uisec && blood build uisec.main --release --target macos-arm64 --emit ir -o "$work/ir"
    mkdir "$work/obj"
    for f in "$work"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$work/obj/$(basename "$f").o"; done
    echo "probe: $(ls "$work/obj" | wc -l) objects for arm64 macOS; Apple's compiler has the Objective-C and the link left" ;;
words)
    src=$BLOOD_SRC/pkg/ui/linux; cd "$here/linux_text"
    for f in words.c "$src/wgpu_linux.c"; do
        clang -std=c2x -O2 -Wall -Wextra -Wshadow -Werror -Iinc -I"$src" -DUI_LINUX_HAS_TEXT=1 -c "$f" -o "$work/$(basename "$f").o"
    done
    clang "$work"/*.o -o "$work/words" -Wl,-z,now -l:libharfbuzz.so.0 -l:libfreetype.so.6 -l:libfontconfig.so.1 -lm -lpthread
    "$work/words" forget; "$work/words" keep ;;
cost)
    . "$here/workspace.sh"; probe_workspace "$work"; cd "$work"
    for p in ${COST_OF:-plain secret editor}; do
        blood build cost.$p.main --release -o "$work/$p" >/dev/null; strip "$work/$p"
        echo "$p: $(wc -c < "$work/$p") bytes stripped"
        for i in 1 2 3; do echo "   $(COST_TIME=1 "$work/$p")"; done
    done ;;
ax)
    fake=$here/../../mac/ui-probes/a11y src=$BLOOD_SRC/pkg/ui/mac gcc=$(dirname "$(gcc -print-file-name=libobjc.so)")
    mkdir "$work/inc"; ln -s "$gcc/include/objc" "$work/inc/objc"
    f="-fobjc-runtime=objfw -fconstant-string-class=NSConstantString -I$fake/fake -I$src -I$work/inc -std=gnu2x -g -w"
    python3 "$fake/mrc.py" "$src/a11y_mac.m" > "$work/a11y.m"
    for m in "$work/a11y.m" "$fake/fake/fake.m" "$here/ax_secret.m"; do clang $f -c "$m" -o "$work/$(basename "$m" .m).o"; done
    clang "$work/fake.o" "$work/a11y.o" "$work/ax_secret.o" -L"$gcc" -lobjc -lm -Wl,--wrap=__objc_exec_class,--wrap=free -o "$work/ax"
    "$work/ax" ;;
keys)
    fake=$here/../../mac/ui-probes/a11y/fake src=$BLOOD_SRC/pkg/ui/mac gcc=$(dirname "$(gcc -print-file-name=libobjc.so)")
    mkdir "$work/inc"; ln -s "$gcc/include/objc" "$work/inc/objc"
    python3 "$here/cut_poll.py" "$src/shell_mac.m" > "$work/cut.inc"
    f="-fobjc-runtime=objfw -fconstant-string-class=NSConstantString -I$fake -I$src -I$work -I$work/inc -std=gnu2x -g -w"
    for m in "$fake/fake.m" "$here/keys.m"; do clang $f -c "$m" -o "$work/$(basename "$m" .m).o"; done
    clang "$work/fake.o" "$work/keys.o" -L"$gcc" -lobjc -lm -lpthread -Wl,--wrap=__objc_exec_class -o "$work/keys"
    "$work/keys" ;;
broken) exec "$here/broken.sh" ;;
*) sed -n '2,12p' "$0"; exit 2 ;;
esac
