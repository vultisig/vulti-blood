#!/bin/bash
# NEVER TO BE MERGED. Times on a real arm64 machine for two branches: told-place (hiding a key in a picture), each commit against its
# parent, and hex-in-words (reading a log) against its base and the Rust. Made-up keys and logs only.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); how=${1:?make or run}; mkdir -p "${2:?the folder}"; d=$(cd "$2" && pwd)
case $how in
make)
    cd "$root"; mkdir -p "$d/src"
    full() { case $1 in t0) echo af5fe7b9730e0518d1fea25efd6bf62951cb1b89;; t1) echo 0a1b45417e509e960305911cba16a7a91c5c2a4a;; t2) echo 80f2aa5488dbc8676ddd204f71b88a729cdf60a8;; t3) echo 1aca2a78a046dd5b866f45598d881147abdb7a57;; t4) echo a54756ef3cee7f57cf3cc03f81b97b63167ffbe5;; r) echo e09443dfde83393295ce06aa8f3ee3148db6f738;; t6) echo 2570d3a6cd7b737d8787295b37c073881f1e648f;; t5) echo cee3c1fd285e8d875703aaf9c3280976c6d559e7;; h0) echo 839277563bc84f2fb7f699c438473ff0b58136a3;; h1) echo 47411ff260643140a832c17fe1d49fa3a0cd31a4;; esac; }
    for n in t0 t1 t2 t3 t4 t5 t6 h0 h1 r; do git fetch -q --depth 1 origin "$(full $n)"; git worktree add -q --detach "$d/src/$n" FETCH_HEAD; done
    lib() { x=; n=$1; w=; [ $1 != r ] || for f in "$d"/src/r/mac/blood-ffi/for-tests/*/; do w="$w --with $f"; done; [ "$2" = own ] || { x=--clang; n=$1-clang; }
        # shellcheck disable=SC2086
        env -u BLOOD_CC -u BLOOD_RELEASE_CC -u BLOOD_LIBLLVM -u BLOOD_DB VB_BLOOD=0.0.27 BLOOD_JOBS=2 BLOOD_CACHE_DIR="$d/cache-$n" "$d/src/$1/mac/blood-ffi/build.sh" \
            --target aarch64-unknown-linux-gnu $x $w -o "$d/build-$n" > "$d/$n.log" 2>&1 || { tail -20 "$d/$n.log" >&2; return 1; }
        mkdir -p "$d/$n"; cp "$d/build-$n"/{libvulti_blood.a,vb_mac.h,dispatch.h,vulti_blood_raw.h} "$d/$n/"; rm -rf "$d/build-$n" "$d/cache-$n"; echo "$n $(tail -1 "$d/$n.log")"; }
    export -f lib; export d
    printf '%s\n' "t0 own" "t1 own" "t2 own" "t3 own" "t4 own" "t5 own" "t6 own" "h0 own" "h1 own" "t0 clang" "t5 clang" "h0 clang" "h1 clang" "r own" "r clang" | xargs -P2 -L1 bash -c 'set -euo pipefail; lib "$@"' _
    # The port picture_key alone, as it is and with one fault that given_back.rs has to catch.
    key() { for v in own clang; do x=; [ $v = own ] || x="BLOOD_RELEASE_CC=clang"
        (cd "$2" && env -u BLOOD_CC -u BLOOD_LIBLLVM -u BLOOD_DB $x BLOOD_CACHE_DIR="$d/cache-key" blood build picture_key --release --target aarch64-unknown-linux-gnu --emit staticlib -o "$d/r/$1-$v.a"); done; }
    mkdir -p "$d/r"; key good "$d/src/r/blood/picture_key"; cp -r "$d/src/r/blood/picture_key" "$d/src/bad"; mv "$d/src/bad" "$d/src/picture_key"
    python3 -I - "$d/src/r/harness-picture_key/broken.txt" "$d/src/picture_key" << 'P'
import sys
b = {x.split("\n")[0]: x.split("\n") for x in open(sys.argv[1]).read().strip().split("\n\n")}["room-given-back-full"]
old, new = [s.replace("\\n", "\n").replace("\\u0020", " ") for s in b[2:4]]
f = sys.argv[2] + "/" + b[1]; t = open(f).read(); assert t.count(old) == 1; open(f, "w").write(t.replace(old, new))
P
    key bad "$d/src/picture_key"; rm -rf "$d/cache-key"
    (cd "$d/src/r/mac/differential" && . "$root/scripts/reference.sh" && reference_for_cargo && CARGO_TARGET_DIR="$d/cargo" cargo build --release --locked)
    for p in key ssh pairing emergency cosign; do "$d/cargo/release/vb-mac-cases" 1 1 $p > "$d/r/$p.cases"; done; rm -rf "$d/cargo"
    for n in t0 t1 t2 t3 t4 t5 t6 h0 h1 r; do git worktree remove --force "$d/src/$n"; done; rm -rf "$d/src" "$d"/*.log; ls "$d" "$d/r" ;;
run)
    lscpu | grep -E 'Model name|Vendor|^CPU\(s\)|Stepping' || :; L="t0 t1 t2 t3 t4 t5 t6 t0-clang t5-clang"
    for n in $L; do cc -O2 -I"$d/$n" "$root/mac/differential/picture-time/time.c" "$d/$n/libvulti_blood.a" -o "$d/$n/ptime" -lm -lpthread -ldl; done
    t() { "$d/$1/ptime" 1 "$2" | grep -E 'hide|NO KEY' | sed "s/^/$1 picture $2: /"; }
    for _ in 1 2 3; do for p in 1 2 5; do for n in $L; do t $n $p; done; done; done
    for p in 0 1 2 3 4 5 6 7 8 9 10 11; do t t0 $p; t t5 $p; done
    R=rust-1.100.1-aarch64-unknown-linux-gnu.tar.xz; cd "$d"; curl -fsSL --retry 4 --proto '=https' -o $R https://static.rust-lang.org/dist/$R
    echo "480fe52727ce7372f0b2597c24e462bb3f25d1dc534a05c3e003cf7254e69153  $R" | sha256sum -c --quiet; mkdir rust-un; tar xJf $R -C rust-un --strip-components 1
    rust-un/install.sh --prefix="$d/rust" --components=rustc,cargo,rust-std-aarch64-unknown-linux-gnu --disable-ldconfig > rust.out 2>&1; export PATH="$d/rust/bin:$PATH"
    . "$root/scripts/reference.sh"; cd "$root/mac/differential"; reference_for_cargo; cd "$d"
    for n in h0 h1 h0-clang h1-clang; do CARGO_TARGET_DIR="$d/cargo" sh "$root/mac/differential/speed.sh" "$d/$n" zzznomatch > "$n.b" 2>&1 || { tail -20 "$n.b"; exit 1; }; cp "$d/cargo/release/examples/speed" "$d/$n/speed"; done
    for i in 1 2 3 4 5; do for n in h0 h1 h0-clang h1-clang; do "$d/$n/speed" VaultLog.fromBytes 2>&1 | grep fromBytes | sed "s/^/$n $i /"; done; done
    echo "arm64 times: done"
    bad=0; git -C "$root" fetch -q --depth 1 origin e09443dfde83393295ce06aa8f3ee3148db6f738; git -C "$root" worktree add -q --detach "$d/tree" FETCH_HEAD; cd "$d/tree"
    for v in own clang; do for k in good bad; do
        cc -shared -Wl,-Bsymbolic -Wl,--whole-archive "$d/r/$k-$v.a" -Wl,--no-whole-archive -lm -lpthread -ldl -o "$d/r/$k-$v.so"
        rc=0; VB_BLOOD_LIB_PICTURE_KEY="$d/r/$k-$v.so" CARGO_TARGET_DIR="$d/hk" cargo test --release --locked -p vb-picture_key --test given_back -- --nocapture > "$d/gb" 2>&1 || rc=$?
        echo "given_back, $v, $k: exit $rc"; grep -E 'given back|test result|panicked|sees nothing|not loaded' "$d/gb" || tail -20 "$d/gb"
        [ $k = good ] && { [ $rc = 0 ] || bad=1; } || { [ $rc != 0 ] || { echo "THE FAULT IS NOT CAUGHT"; bad=1; }; }
    done; done
    printf '#!/bin/sh\ncat "%s/r/$3.cases"\n' "$d" > "$d/gen"; chmod +x "$d/gen"; mkdir -p "$d/libs"; mv "$d/r-clang" "$d/libs/clang"; mkdir "$d/libs/own"; cp "$d"/r/*.h "$d/r/libvulti_blood.a" "$d/libs/own/"
    # The libraries were made in this very run, and there is no compiler here to ask: the one line that asks is left out.
    sed -i '/--is-fresh/d' mac/blood-ffi/residue.sh
    VB_CASES="$d/gen" sh mac/blood-ffi/residue.sh "$d/libs" > "$d/residue.log" 2>&1 || bad=1
    grep -E '^the reader|FAILED|LEFT BEHIND|NO SUCH|arguments of|all ended|^==' "$d/residue.log"; tail -1 "$d/residue.log"
    [ $bad = 0 ] && echo "arm64: all done, as expected" || { echo "arm64: NOT as expected"; exit 1; } ;;
esac
