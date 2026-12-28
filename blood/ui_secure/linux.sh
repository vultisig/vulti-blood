#!/bin/sh
# What of the secure pieces can be shown without a Mac:
#   linux.sh trap    a Blood program that traps, ends or is killed after a copy leaves an empty
#                    clipboard (a file stands for it); without the guard the copy stays
#   linux.sh probe   checks the probe and compiles it for macos-arm64, up to Apple's compiler
#   linux.sh ax      the accessibility bridge with a shown secret, over a stand-in for AppKit (needs GCC's libobjc)
#   linux.sh keys    the Mac shell's event pump with several keys waiting at once, over the same stand-in: a key goes
#                    to the field that has the focus when its turn comes
#   linux.sh loop    the app's loop with many keys waiting at once: each lands where the keys before it put the focus; says how
#                    many frames it waited for (LOOP_PACED=1 turns the pacing on, as on a Mac; LOOP_FAST=1 wants few)
#   linux.sh words   what the Linux host's text caches keep after `forget_drawn`, with the real HarfBuzz, FreeType and Fontconfig
#                    (their libraries are enough, no headers), without a window or a GPU
#   linux.sh cost    size of a small stripped program and time a key, with a plain field, a secure one and the editor of several lines
#   linux.sh freed   looks into every block of the toolkit's tests at the moment it is freed, for a piece of their word (freed.c)
#   linux.sh forms   proves which ways of wiping reach the secret and which a silent copy (forms_tests.blood); copywipes.py finds the latter in sources
#   linux.sh notes   time a key in a note: today's `v.editor`, the app's `note_text`, and a stand-in for the planned notes editor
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
loop)
    . "$here/workspace.sh"; probe_workspace "$work"
    cp -R "$here/loop" "$work/keyloop"
    sed -i 's/"uisec", "cost"/"pkg\/ui\/app", "keyloop"/' "$work/workspace.blood"
    grep -vE 'test_deps:|name: "tests"' "$BLOOD_SRC/pkg/ui/app/package.blood" > "$work/pkg/ui/app/package.blood"
    # The host made up here takes the place of these functions of the build without a display.
    sh=$work/pkg/ui/linux/shell_linux.c; cp "$here/loop/key_host.h" "$work/pkg/ui/linux/"
    { for f in capabilities now_ns open poll poll_live present_frame set_ime_cursor ime_commit system_get; do echo "#define blood_ui_$f left_out_$f"; done; cat "$sh"
      for f in capabilities now_ns open poll poll_live present_frame set_ime_cursor ime_commit system_get; do echo "#undef blood_ui_$f"; done; echo '#include "key_host.h"'; } > "$sh.new"
    mv "$sh.new" "$sh"
    # On a Mac it is on by itself.
    [ -z "${LOOP_PACED:-}" ] || sed -i 's|// PACED|r.set_paced(true)|' "$work/keyloop/main.blood"
    (cd "$work" && blood build keyloop.main --release -o "$work/loop" >/dev/null)
    bad=0; tab=$(printf '\t'); nl='
'
    lands() { # name, Tabs before, keys, what the app must hold at the end
        got=$(KEYS_TABS=$2 KEYS=$3 "$work/loop" 2>&1) || true
        if echo "$got" | grep -q ' 0 to the wrong kind' && [ "$(echo "$got" | tail -1)" = "app: $4" ]; then echo "PASS $1:$(echo "$got" | sed -n 's/^host: [0-9]* keys, 0 to the wrong kind of field,//p')"
        else echo "FAIL $1"; echo "$got"; bad=1; fi
    }
    letters=$(printf '%0300d' 0 | tr 0 x)
    lands "Tab" 2 "ab$tab*correct horse" "name , code ab, password correct horse"
    lands "a full field" 2 "1234*hunter2" "name , code 1234, password hunter2"
    lands "Tab there and Tab back" 2 "ab$tab*hun*$tab" "name , code ab, password hun"
    KEYS_LATE=1; export KEYS_LATE; lands "a field not there yet" 1 "me$nl*hunter2" "name me, code , password hunter2"; unset KEYS_LATE
    KEYS_TWO=1; export KEYS_TWO; lands "two windows" 2 "ab$tab*hunter2" "name , code ab, password hunter2"; unset KEYS_TWO
    lands "300 letters and a Tab" 1 "$letters${tab}pw" "name $letters, code pw, password "
    if [ -n "${LOOP_FAST:-}" ]; then
        # The screen still moves while they come in, and they do not wait for it one by one.
        n=$(echo "$got" | sed -n 's/.*field, \([0-9]*\) frames.*/\1/p')
        if [ "$n" -ge 2 ] && [ "$n" -le 60 ]; then echo "PASS few frames: $n"; else echo "FAIL few frames: $n"; bad=1; fi
    fi
    exit $bad ;;
words)
    src=$BLOOD_SRC/pkg/ui/linux; cd "$here/linux_text"
    for f in words.c "$src/wgpu_linux.c"; do
        clang -std=c2x -O2 -Wall -Wextra -Wshadow -Werror -Iinc -I"$src" -DUI_LINUX_HAS_TEXT=1 -c "$f" -o "$work/$(basename "$f").o"
    done
    clang "$work"/*.o -o "$work/words" -Wl,-z,now -l:libharfbuzz.so.0 -l:libfreetype.so.6 -l:libfontconfig.so.1 -lm -lpthread
    "$work/words" forget; "$work/words" keep; "$work/words" faces ;;
cost)
    . "$here/workspace.sh"; probe_workspace "$work"; cd "$work"
    for p in ${COST_OF:-plain secret editor}; do
        blood build cost.$p.main --release -o "$work/$p" >/dev/null; strip "$work/$p"
        echo "$p: $(wc -c < "$work/$p") bytes stripped"
        for i in 1 2 3; do echo "   $(COST_TIME=1 "$work/$p")"; done
    done ;;
freed)
    # No block may go back to the allocator with a piece of the tests' word in it. What such a test frees itself is found too.
    command -v clang-23 >/dev/null || cc23=clang
    ${cc23:-clang-23} -std=c2x -O2 -Wall -Wextra -Werror -fno-omit-frame-pointer -shared -fPIC "$here/freed.c" -o "$work/freed.so" -ldl
    word=$(python3 -c 'import re,sys; print("".join("%02x" % int(x) for x in re.findall(r"(\d+)u8", re.search(r"const HIDDEN.*?= \[(.*?)\]", open(sys.argv[1]).read(), re.S)[1])))' "$BLOOD_SRC/pkg/ui/secret_residue_tests.blood")
    cd "$BLOOD_SRC"; bad=0
    for t in ${FREED_OF:-freed_tests}; do
        FREED_ONLY=.blood-tmp- FREED_TO="$work/$t" FREED_WORD=$word LD_PRELOAD="$work/freed.so" BLOOD_NO_VERDICT_CACHE=1 blood test "pkg/ui/$t.blood" > "$work/log" 2>&1 || { tail -5 "$work/log"; bad=1; }
        [ -s "$work/$t.watched" ] || { echo "$t: nobody looked"; bad=1; }
        found=$(python3 "$here/freed.py" "$work/$t")
        [ "$found" = "0 places" ] || bad=1
        echo "$t: $found"
    done
    [ $bad = 0 ] && echo "PASS freed" || { echo "FAIL freed"; exit 1; } ;;
forms)
    # The six ways that make a silent copy leave the word, and nothing else does. Then the search of the sources given.
    t=$BLOOD_SRC/pkg/ui/zz_forms_tests.blood; trap 'rm -rf "$work" "$t"' EXIT; cp "$here/forms_tests.blood" "$t"
    FREED_OF=zz_forms_tests "$here/linux.sh" freed > "$work/log" 2>&1 || :
    grep -q 'nobody looked' "$work/log" && { cat "$work/log"; exit 1; }
    got=$(grep -oE 'ui\.(copy|itself)_[a-z]+' "$work/log" | sort -u | tr '\n' ' ')
    [ "$got" = "ui.copy_empty ui.copy_for ui.copy_is ui.copy_list ui.copy_match ui.copy_trim " ] || { cat "$work/log"; echo "FAIL forms: $got"; exit 1; }
    echo "PASS forms: $got" ;;
notes)
    . "$here/workspace.sh"; notes_workspace "$work"; cd "$work"
    for p in ${NOTES_OF:-bench proto real caret}; do blood build notes.$p.main --release -o "$work/n" >/dev/null; "$work/n"; [ $p = caret ] || "$work/n"; done ;;
ax)
    fake=$here/../../mac/ui-probes/a11y src=$BLOOD_SRC/pkg/ui/mac gcc=$(dirname "$(gcc -print-file-name=libobjc.so)")
    mkdir "$work/inc"; ln -s "$gcc/include/objc" "$work/inc/objc"
    f="-fobjc-runtime=objfw -fconstant-string-class=NSConstantString -I$fake/fake -I$src -I$work/inc -std=gnu2x -g -w"
    # Selectors with arguments need the same change as those without.
    python3 "$fake/mrc.py" "$src/a11y_mac.m" | sed 's/selector == \(@selector([A-Za-z:]*)\)/sel_isEqual(selector, \1)/g' > "$work/a11y.m"
    for m in "$work/a11y.m" "$fake/fake/fake.m" "$here/ax_secret.m" "$here/ax_area.m"; do clang $f -include "$here/ax_area_fake.h" -c "$m" -o "$work/$(basename "$m" .m).o"; done
    clang $f -DAX_AREA_BODIES -c -x objective-c "$here/ax_area_fake.h" -o "$work/classes.o"
    clang "$work/fake.o" "$work/a11y.o" "$work/ax_secret.o" "$work/classes.o" -L"$gcc" -lobjc -lm -Wl,--wrap=__objc_exec_class,--wrap=free -o "$work/ax"
    clang "$work/fake.o" "$work/a11y.o" "$work/ax_area.o" "$work/classes.o" -L"$gcc" -lobjc -lm -Wl,--wrap=__objc_exec_class,--wrap=free -o "$work/area"
    "$work/ax"; "$work/area" ;;
keys)
    fake=$here/../../mac/ui-probes/a11y/fake src=$BLOOD_SRC/pkg/ui/mac gcc=$(dirname "$(gcc -print-file-name=libobjc.so)")
    mkdir "$work/inc"; ln -s "$gcc/include/objc" "$work/inc/objc"
    python3 "$here/cut_poll.py" "$src/shell_mac.m" > "$work/cut.inc"
    f="-fobjc-runtime=objfw -fconstant-string-class=NSConstantString -I$fake -I$src -I$work -I$work/inc -std=gnu2x -g -w"
    for m in "$fake/fake.m" "$here/keys.m"; do clang $f -c "$m" -o "$work/$(basename "$m" .m).o"; done
    clang "$work/fake.o" "$work/keys.o" -L"$gcc" -lobjc -lm -lpthread -Wl,--wrap=__objc_exec_class -o "$work/keys"
    "$work/keys" ;;
broken) exec "$here/broken.sh" ;;
*) sed -n "2,17p" "$0"; exit 2 ;;
esac
