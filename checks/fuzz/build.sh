#!/bin/sh
# Builds the fuzzer of the whole core: vulti-ffi (Rust) and the Mac app's library (Blood) in one program.
#
#   checks/fuzz/build.sh [--asan]      -> target/fuzz/core or target/fuzz/core-asan
#
# Wants clang 18 with its runtimes (Ubuntu: clang-18, libclang-rt-18-dev), Rust, Python 3 and Blood. The ports are taken
# from the last commit (mac/blood-ffi/build.sh). FZ_EDIT='sed script' FZ_FILE=genpass/genpass.blood: a broken copy.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}
name=core san=
[ "${1:-}" != --asan ] || { name=core-asan; san=address,; export FZ_FLAGS="-mllvm -asan-globals=0"; }   # its table of globals does not outlive the library's renaming
mkdir -p "$out"; lib=$out/$name-lib
# With --asan Blood wants the flag itself; mac/blood-ffi/build.sh has none, so a `blood` before it in the path adds it.
bin=$out/bin; mkdir -p "$bin"; real=$(PATH="$PATH:$HOME/.blood/bin" command -v blood)
if [ -n "$san" ]; then
    printf '#!/bin/sh\ncase $1 in build) shift; exec "%s" build "$@" --asan ;; esac\nexec "%s" "$@"\n' "$real" "$real" > "$bin/blood"; chmod +x "$bin/blood"; PATH=$bin:$PATH
fi
[ -z "${FZ_EDIT:-}" ] || set -- --edit "$FZ_EDIT" "$FZ_FILE"
[ "${1:-}" = --edit ] || set --
BLOOD_CC=$here/fzclang BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/blood-cache${san:+-asan}} "$root/mac/blood-ffi/build.sh" "$@" --with "$root/mac/blood-ffi/for-tests/shared_state" -o "$lib" > "$lib.log" 2>&1 || { tail -5 "$lib.log"; exit 1; }
tail -1 "$lib.log"
CARGO_TARGET_DIR=$root/target/fuzz-core RUSTC_WRAPPER=$here/rustc-cov cargo build --release --locked --manifest-path "$here/core/Cargo.toml" > "$out/rust.log" 2>&1 || { grep -A6 '^error' "$out/rust.log"; exit 1; }
clang -O2 -g -fsanitize=${san}fuzzer -I"$lib" "$here/core/driver.c" "$root/target/fuzz-core/release/libvb_fuzz_core.a" "$lib/libvulti_blood.a" -o "$out/$name" -lm -lpthread -ldl
echo "built $out/$name"
