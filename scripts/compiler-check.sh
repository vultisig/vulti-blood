#!/bin/bash
# Is release/pins the one place that names the compiler, and does everything that builds Blood refuse another?      scripts/compiler-check.sh
# 1. Run: each script below is started with a `blood` on the path that is not the pin's: one that calls itself 0.0.22, and one that says the
#    pin's own version and has other bytes (Linux). Each has to stop, and to have asked that program nothing but its version.
# 2. Read: no script names a version of Blood by itself, but those in scripts/compilers-other.txt, each with its reason. A line there that
#    is no longer needed is red too.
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
# A gate takes no trial either.
if VB_BLOOD=0.0.22 HOME="$t" PATH="$t/old:$PATH" scripts/check.sh > "$t/said" 2>&1 || ! grep -q "A gate takes no other" "$t/said"; then echo "compiler-check: scripts/check.sh took VB_BLOOD"; bad=1; fi
# Every harness with a Blood library of its own asks: none is left out above.
for h in harness-*/; do [ ! -f "$h/build-blood.sh" ] || grep -q 'scripts/compiler.sh' "$h/build-blood.sh" || { echo "compiler-check: ${h}build-blood.sh does not ask scripts/compiler.sh"; bad=1; }; done
for f in blood/ui_app/push.sh blood/ui_app/slow.sh; do grep -q '^VB_GATE=1 .*scripts/compiler.sh' "$f" || { echo "compiler-check: $f does not ask scripts/compiler.sh"; bad=1; }; done
# 2
git grep -nE 'blood 0\.0\.[0-9]|[Bb]lood 0\.0\.[0-9]+ (is needed|on (the )?(path|PATH))|toolchain: "0\.0\.[0-9]|:-0\.0\.[0-9]+\}|select_pin 0\.0|BLOOD_VERSION' -- '*.sh' '*.py' '*.yml' ':!reports' ':!scripts/compiler*.sh' | cut -d: -f1 | sort -u > "$t/names"
grep -v '^#' scripts/compilers-other.txt | cut -f1 | sort -u > "$t/known"
for f in $(comm -23 "$t/names" "$t/known"); do echo "compiler-check: $f names a version of Blood by itself: ask scripts/compiler.sh, or say why in scripts/compilers-other.txt"; bad=1; done
for f in $(comm -13 "$t/names" "$t/known"); do echo "compiler-check: $f names none any more: take its line out of scripts/compilers-other.txt"; bad=1; done
[ $bad = 0 ] && echo "compiler-check: one compiler, release/pins'; $n runs with another were refused; $(wc -l < "$t/known") scripts name another and say why" || exit 1
