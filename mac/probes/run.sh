#!/bin/sh
# Rechecks what reports/mac/interface-design.md says of Blood 0.0.22.
#   mac/probes/run.sh [work folder]
# refused/: each file must be refused, with the words on its first line.
# runs/:    must build, and its host must pass. targets: what each says here.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=${1:-$(mktemp -d)}; mkdir -p "$work"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
blood --version
one() {
    f=$1 n=$(basename "$1" .blood); d=$work/refused/$n; mkdir -p "$d"
    cp "$f" "$d/probe.blood"
    printf 'Package {\n    name: "probe"\n    version: "0.1.0"\n    ffi: Ffi { symbols: ["rf_*"] }\n}\n' > "$d/package.blood"
    want=$(sed -n '1s/^\/\/ refused: //p' "$f")
    if (cd "$d" && blood check) > "$d/log" 2>&1; then echo "FAIL  $n: accepted"
    elif grep -qF -- "$want" "$d/log"; then echo "ok    refused, $n: $want"
    else echo "FAIL  $n: other words: $(grep -m1 rejected "$d/log")"; fi > "$d/said"
}
for f in "$here"/refused/*.blood; do one "$f" & done
target() {
    d=$work/target/$1-$2; mkdir -p "$d"; cp "$here"/runs/*.blood "$d/"
    if (cd "$d" && blood build runs --release --emit "$2" --target "$1" -o "$d/lib") > "$d/log" 2>&1
    then s=built; else s="not built: $(grep -vE '^ *$|^error: native link failed' "$d/log" | head -1 | sed "s#$work[^ ]*#...#g" | cut -c1-170)"; fi
    echo "info  $1 $2: $s" > "$d/said"
}
for t in macos-arm64 macos-x64; do target $t staticlib & done; target macos-x64 cdylib &
r=$work/runs; mkdir -p "$r"; cp "$here"/runs/*.blood "$r/"
(cd "$r" && blood check && blood build runs --release --emit staticlib --emit-header "$r/runs.h" -o "$r/libruns.a") > "$r/log" 2>&1 || { cat "$r/log"; exit 1; }
wait
cat "$work"/refused/*/said "$work"/target/*/said
cc -O2 -I"$r" "$here/runs/host.c" "$r/libruns.a" -o "$r/host" -lm -lpthread -ldl
"$r/host"
# handles/: std.hot from C, on both back ends.
handles() {
    d=$work/handles/$1; mkdir -p "$d"; cp "$here"/handles/* "$d/"
    [ "$1" = own ] || export BLOOD_RELEASE_CC=clang
    { (cd "$d" && blood check && blood build handles --release --emit staticlib --emit-header handles.h -o libh.a) > "$d/log" 2>&1 \
        && cc -O2 -I"$d" "$d/host.c" "$d/libh.a" -o "$d/host" -lm -lpthread -ldl && "$d/host" \
        && cc -O2 -I"$d" "$d/wipe.c" "$d/libh.a" -o "$d/wipe" -lm -lpthread -ldl && "$d/wipe"; } > "$d/said" 2>&1 || echo "FAIL  handles, $1" >> "$d/said"
}
handles own & handles clang & wait
for b in own clang; do echo "handles, $b:"; cat "$work/handles/$b/said"; done
! grep -q FAIL "$work"/handles/*/said
! grep -q FAIL "$work"/refused/*/said
