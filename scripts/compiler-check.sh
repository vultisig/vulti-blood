#!/bin/bash
# Is release/pins the one place that names the compiler, and does everything that builds Blood refuse another?      scripts/compiler-check.sh
# 1. Run: each script below is started with a `blood` on the path that is not the pin's: one that calls itself 0.0.22, and one that says the
#    pin's own version and has other bytes (Linux). Each has to stop, and to have asked that program nothing but its version.
# 2. Read: no script names a version of Blood by itself, but those in scripts/compilers-other.txt, each with its reason. A line there that
#    is no longer needed is red too.
# 3. Run, as a Mac (a `uname` that says so): the pin's version and vintage pass with a std store of the pin's std and with none, each in its own words; with a store of
#    another std, or one that cannot be read, they do not.
# Seconds; needs no compiler. Not seen: a script that calls `blood` and says nothing of a version (2 lists what it can tell of them).
set -u; cd "$(dirname "$0")/.."; root=$(pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; bad=0; n=0
v=$(sed -n 's/^BLOOD=//p' release/pins); g=$(sed -n 's/^BLOOD_VINTAGE=//p' release/pins)
stub() { mkdir -p "$t/$1"; printf '#!/bin/sh\necho "$*" >> "%s/asked"\n[ "$*" != --version ] || echo "%s"\n' "$t" "$2" > "$t/$1/blood"; chmod +x "$t/$1/blood"; }
stub old "blood 0.0.22 (#22a8a91f, store vintage #97d9c993)"
kinds=old; [ "$(uname -sm)" != "Linux x86_64" ] || { stub same "blood $v (#00000000, store vintage #$g)"; kinds="old same"; }
must() { # must <script> [arguments]: stops with either, having asked for the version alone
    for k in $kinds; do
        : > "$t/asked"; n=$((n + 1))
        if env -u VB_BLOOD -u VB_GATE HOME="$t" PATH="$t/$k:$PATH" CARGO_NET_OFFLINE=true timeout 60 "$@" > "$t/said" 2>&1; then echo "compiler-check: $* went through with another compiler ($k)"; bad=1
        elif ! grep -q "release/pins" "$t/said"; then echo "compiler-check: $* ($k) stopped for another reason: $(tail -1 "$t/said" | cut -c1-160)"; bad=1
        elif grep -qv '^--version$' "$t/asked"; then echo "compiler-check: $* ($k) used that compiler first: $(grep -v '^--version$' "$t/asked" | head -1)"; bad=1; fi
    done
}
for f in harness-*/build-blood.sh; do must "$f"; done
must scripts/build-blood.sh usage; must scripts/build-desktop.sh linux-x64; must scripts/build-apple.sh; must scripts/check.sh; must scripts/check-others.sh frost
must mac/blood-ffi/build.sh -o "$t/out"
# From a copy, as mac/differential/run.sh starts it.
mkdir "$t/copy"; cp -r mac/blood-ffi "$t/copy/"; must env VB_ROOT="$root" "$t/copy/blood-ffi/build.sh" -o "$t/out"
# A gate takes no trial either.
if VB_BLOOD=0.0.22 HOME="$t" PATH="$t/old:$PATH" scripts/check.sh > "$t/said" 2>&1 || ! grep -q "A gate takes no other" "$t/said"; then echo "compiler-check: scripts/check.sh took VB_BLOOD"; bad=1; fi
# Every harness with a Blood library of its own asks: none is left out above.
for h in harness-*/; do [ ! -f "$h/build-blood.sh" ] || grep -q 'scripts/compiler.sh' "$h/build-blood.sh" || { echo "compiler-check: ${h}build-blood.sh does not ask scripts/compiler.sh"; bad=1; }; done
for f in blood/ui_app/push.sh blood/ui_app/slow.sh; do grep -q '^VB_GATE=1 .*scripts/compiler.sh' "$f" || { echo "compiler-check: $f does not ask scripts/compiler.sh"; bad=1; }; done
# 3. The two stores are a manifest alone, laid out as release/std.py reads it (compiler/drive/std_sysroot/model.blood, K2StdManifest).
mkdir -p "$t/mac" "$t/right" "$t/wrong" "$t/broken"; printf '#!/bin/sh\necho "Darwin arm64"\n' > "$t/mac/uname"; chmod +x "$t/mac/uname"; stub like "blood $v (#00000000, store vintage #$g)"; echo no > "$t/broken/sysroot.k2"
python3 -B - "$t" "$(sed -n 's/^BLOOD_STD_SOURCES=//p' release/pins)" <<'P'
import sys
def leb(n):
    b = bytearray()
    while n > 127: b.append(n & 127 | 128); n >>= 7
    return bytes(b) + bytes([n])
for name, hexa in (("right", sys.argv[2]), ("wrong", "%064x" % (int(sys.argv[2], 16) ^ 1))):
    body = b"\6\0" + b"".join(leb(int(hexa[i:i + 16], 16)) for i in range(0, 64, 16)) + b"\5" + leb(77) + b"\0"
    open(f"{sys.argv[1]}/{name}/sysroot.k2", "wb").write(len(body).to_bytes(8, "little") + body + bytes(32))
P
mac() { # mac <store or ""> <0 or 1> <words that have to be said>
    n=$((n + 1)); rc=0; env -u VB_BLOOD -u VB_GATE BLOOD_STD_STORE="$1" HOME="$t" PATH="$t/mac:$t/like:$PATH" sh scripts/compiler.sh mac > "$t/said" 2>&1 || rc=1
    [ $rc = "$2" ] && grep -q "$3" "$t/said" || { echo "compiler-check: as a Mac with the store '${1##*/}': $rc, $(head -1 "$t/said" | cut -c1-200)"; bad=1; }
}
mac "$t/right" 0 "std of the pin, its bytes not proven"; mac "" 0 "no BLOOD_STD_STORE to look at"; mac "$t/wrong" 1 "is of another std"; mac "$t/broken" 1 "another std (unread"
# 2
git grep -nE 'blood 0\.0\.[0-9]|[Bb]lood 0\.0\.[0-9]+ (is needed|on (the )?(path|PATH))|toolchain: "0\.0\.[0-9]|:-0\.0\.[0-9]+\}|select_pin 0\.0|BLOOD_VERSION' -- '*.sh' '*.py' '*.yml' ':!reports' ':!scripts/compiler*.sh' | cut -d: -f1 | sort -u > "$t/names"
grep -v '^#' scripts/compilers-other.txt | cut -f1 | sort -u > "$t/known"
for f in $(comm -23 "$t/names" "$t/known"); do echo "compiler-check: $f names a version of Blood by itself: ask scripts/compiler.sh, or say why in scripts/compilers-other.txt"; bad=1; done
for f in $(comm -13 "$t/names" "$t/known"); do echo "compiler-check: $f names none any more: take its line out of scripts/compilers-other.txt"; bad=1; done
[ $bad = 0 ] && echo "compiler-check: one compiler, release/pins'; $n runs with another compiler or std went as they should; $(wc -l < "$t/known") scripts name another and say why" || exit 1
