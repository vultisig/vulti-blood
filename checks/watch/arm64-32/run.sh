#!/bin/sh
# The core's arm64_32 machine code, run over the cases that vulti-ffi answered, with no watch and no Mac: loader.c says how, and what it does not show.
#
#   checks/watch/arm64-32/run.sh <folder for the work> [part ...]        SEED=1 JOBS=4; EDIT and FILE: a broken copy (build.sh --edit)
#
# Needs the compiler of vulti/targets-watch as `blood` with its std store (VB_BLOOD=0.0.27), clang-18, ld64.lld-18 and llvm's tools, aarch64-linux-gnu-gcc,
# qemu-aarch64-static, and the case program (../run.sh).
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); ffi=$root/mac/blood-ffi gen=$root/target/mac-cases/release/vb-mac-cases
mkdir -p "$1"; w=$(cd "$1" && pwd); shift; T=arm64_32-apple-watchos10.4; bad=0
if [ ! -e "$w/host" ]; then
    mkdir -p "$w/sdk" "$w/o"; export BLOOD_WATCHOS_SDK="$w/sdk"
    set -- "$@" --; for x in "$ffi"/for-tests/*/ "$here/trap"; do set -- "$@" --with "$x"; done
    [ -z "${EDIT:-}" ] || set -- "$@" --edit "$EDIT" "$FILE"
    parts=; while [ "$1" != -- ]; do parts="$parts $1"; shift; done; shift
    # The package is put together, and the header made, by a build for this machine; the target's own archive would need Apple's linker.
    "$ffi/build.sh" "$@" -o "$w/b" > "$w/build.log" 2>&1 || { tail -5 "$w/build.log"; exit 1; }
    cp "$here/clock/clock.blood" "$w/b/src/vulti_mac/mac/"; sed -i "s/caps: \[/caps: [.Clock, /" "$w/b/src/vulti_mac/package.blood"; grep -q "\.Clock" "$w/b/src/vulti_mac/package.blood"
    if [ -z "${VB_PACKAGED:-}" ]; then
        (cd "$w/b/src/vulti_mac" && blood build vulti_mac --release --target watchos-arm64_32 --emit staticlib,ir -o "$w/ir") >> "$w/build.log" 2>&1 || { tail -5 "$w/build.log"; exit 1; }
        find "$w/ir" -name '*.ll' | W="$w" xargs -P "${JOBS:-4}" -I{} sh -c 'clang-18 -target arm64_32-apple-watchos10.4 -mcpu=apple-s4 -O2 -w -c "$1" -o "$W/o/$(basename "$1" .ll).o"' _ {}
    else
        # As packages have it, without the crash text. The compiler gives out no IR with that, and only Apple's libtool could put its objects together: so the C compiler
        # that it calls is one that keeps a copy of each object. They are the code that it ships, by its own flags, with clang-18 in the place of Xcode's.
        mkdir -p "$w/cc"; c=$(mktemp -d "${TMPDIR:-/tmp}/w32-cache.XXXXXXXX"); printf '#!/bin/sh\nclang-18 "$@" || exit\nlast=; for a; do [ "$last" != -o ] || { case $a in *.o|*.o.tmp.*) cp "$a" "%s/o/$(basename "$a" | cut -d. -f1).o" ;; esac; }; last=$a; done\n' "$w" > "$w/cc/cc"; chmod +x "$w/cc/cc"
        (cd "$w/b/src/vulti_mac" && BLOOD_CACHE_DIR="$c" BLOOD_CC="$w/cc/cc" BLOOD_RELEASE_CC=clang blood build vulti_mac --release --strip-blame --target watchos-arm64_32 --emit staticlib -o "$w/none.a") > "$w/objects.log" 2>&1 || :
        grep -q "could not start .*libtool" "$w/objects.log" || { tail -5 "$w/objects.log"; exit 1; }; rm -rf "${c:?}"
    fi
    clang-18 -target $T -mcpu=apple-s4 -O2 -ffreestanding -I"$w/b" -c "$here/entry.c" -o "$w/o/entry.o"
    llvm-nm-18 -u "$w"/o/*.o | awk 'NF == 1 && $1 !~ /:$/ { print $1 }' | sort -u > "$w/u"; llvm-nm-18 --defined-only "$w"/o/*.o | awk 'NF == 3 { print $3 }' | sort -u > "$w/d"
    printf -- "--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64_32-watchos ]\ninstall-name: '/usr/lib/libSystem.B.dylib'\nexports:\n  - targets: [ arm64_32-watchos ]\n    symbols: [ %s, dyld_stub_binder ]\n...\n" "$(comm -23 "$w/u" "$w/d" | paste -sd, -)" > "$w/libSystem.tbd"
    ld64.lld-18 -arch arm64_32 -platform_version watchos 10.4 10.4 -dead_strip -u _w32_call -u _w32_clock -u _blood_thread_enter -u _blood_thread_leave -u _blood_last_trap_code "$w"/o/*.o "$w/libSystem.tbd" -o "$w/program"
    { llvm-objdump-18 --macho --bind "$w/program" | awk '$3 ~ /^0x/ { print $3, $NF, $5 }'; llvm-objdump-18 --macho --lazy-bind "$w/program" | awk '$3 ~ /^0x/ { print $3, $NF, 0 }'; } > "$w/binds"
    llvm-nm-18 --defined-only "$w/program" | awk 'NF == 3 { print $1, $3 }' > "$w/names"
    mkdir -p "$w/h"; cp "$w/b/vb_mac.h" "$w/h/"; python3 "$here/host.py" "$w/b/dispatch.h" > "$w/h/dispatch.h"; cp "$ffi/test.c" "$w/h/"
    aarch64-linux-gnu-gcc -O2 -static -no-pie -Wl,-Ttext-segment=0x60000000 -I"$w/h" "$w/h/test.c" "$here/loader.c" -o "$w/host.new" -lm -lpthread
    aarch64-linux-gnu-gcc -O2 -static -no-pie -Wl,-Ttext-segment=0x60000000 -I"$w/h" "$here/trap.c" "$here/loader.c" -o "$w/trap" -lm -lpthread; mv "$w/host.new" "$w/host"
    set -- $parts
fi
echo "$(llvm-otool-18 -hv "$w/program" | tail -1 | awk '{ print $1, $2, $5 }'), $(wc -c < "$w/program") bytes, $(wc -l < "$w/binds") names of Apple's to put in; $(llvm-objdump-18 -d --no-show-raw-insn --mcpu=apple-m1 "$w/program" | awk '{ i = $2 } i ~ /^(aes|pmull)/ { a++ } i ~ /^sha(1|256)/ { s++ } i ~ /^(sdot|udot|eor3|rax1|xar|bcax|sha512)/ { n++ } END { printf "%d AES, %d SHA-1 or SHA-2, %d instructions that a Series 4 has not", a, s, n }')"
W32="$w" qemu-aarch64-static "$w/trap" 2> "$w/trap.told" || { bad=1; tail -3 "$w/trap.told"; }
# The system has no room for the runtime's first mapping, or for its second: MAP_FAILED has to be seen for what it is, and the calls go on.
for k in 1 2; do NO_MAP=$k W32="$w" qemu-aarch64-static "$w/trap" > "$w/nomap.said" 2>&1 && grep -q MAP_FAILED "$w/nomap.said" && echo "mmap $k fails: $(tail -1 "$w/nomap.said")" || { bad=1; echo "mmap $k fails: NOT borne"; tail -2 "$w/nomap.said"; }; done
[ $# -gt 0 ] || set -- slice entries files items folders imports key codes ssh sessions emergency cosign opening pairing slots passkeys quick sharing list hold log reconcile activity pictures
export CPUS="${CPUS:-4}"    # as many processors as the program is told of: more than one starts the worker pool (pictures, 18 minutes)
k=0; for p in "$@"; do k=$((k + 1))
    ("$gen" "${SEED:-1}" 1 "$p" 2> /dev/null | W32="$w" qemu-aarch64-static "$w/host" > "$w/$p.said" 2>&1 || echo FAILED >> "$w/$p.said") &
    [ $((k % ${JOBS:-4})) -ne 0 ] || wait
done; wait
for p in "$@"; do printf '%-12s %s\n' "$p" "$(grep -E ' cases, |^loader|STOP|^no |qemu' "$w/$p.said" | head -1)"; ! grep -q FAILED "$w/$p.said" || bad=1; done
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
