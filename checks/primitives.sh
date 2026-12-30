#!/bin/sh
# Each primitive's harness against the Rust, at its full counts, and std.crypto by itself; what ran is kept.
#   checks/primitives.sh <folder for the results> [name ...]      VB_BLOOD=<version> for a compiler that is not the pinned one
# One file for each: the compiler and its commit, the commit of the sources, the Rust crates' versions, the counts, the verdict.
# A quiet machine: about 20 minutes on 4 cores. The vectors are fetched first (pinned, by SHA-256).
set -eu
root=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1"; to=$(cd "$1" && pwd); shift
[ $# -gt 0 ] || set -- std-crypto xchacha mlkem mldsa p256 p384 frost keys pqid passkey
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
cd "$root"
[ -z "$(git status --porcelain -- blood checks harness* vectors)" ] || { echo "commit first: a result names the commit it is of" >&2; exit 1; }
sum() { { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1"; } | cut -c1-64; }
compiler=$(python3 -c 'import os, shutil; print(os.path.realpath(shutil.which("blood")))')
vectors/acvp/fetch.sh > /dev/null; vectors/wycheproof/fetch.sh > /dev/null
bad=0
for x in "$@"; do
    f=$to/$x.txt log=$root/target/primitives/$x.log; mkdir -p "$root/target/primitives"
    { echo "$x"; echo "compiler  $(blood --version), sha256 $(sum "$compiler")${VB_COMMIT:+, commit $VB_COMMIT}"
      echo "sources   $(git rev-parse HEAD)"; echo "machine   $(uname -sm)"; } > "$f"
    if [ "$x" = std-crypto ]; then
        if python3 checks/std-crypto/run.py > "$log" 2>&1; then v=pass; else v=FAIL; bad=1; fi
        sed 1d "$log" >> "$f"
    else
        h=$root/harness-$x; [ -d "$h" ] || h=$root/harness/$x
        if [ "$x" = keys ] && [ "$(uname -s)" = Linux ]; then
            # Its search of the memory is the Mac's; the patch for Linux waits for the owner and goes on a copy.
            t=$root/target/primitives/keys-tree; rm -rf "$t"; mkdir -p "$t"; git archive HEAD | tar x -C "$t"
            h=$t${h#"$root"}; patch -s -p2 -d "$h" < reports/crypto/linux-keys-harness.patch
            echo "note      with reports/crypto/linux-keys-harness.patch, on a copy" >> "$f"
        fi
        grep -A1 -E '^name = "(libcrux-ml-dsa|libcrux-ml-kem|p256|p384|ecdsa|frost-ed25519|curve25519-dalek|ed25519-dalek|chacha20poly1305|hkdf|sha2|passkey.*)"' "$h/Cargo.lock" \
            | awk -F'"' '/^name/ { n = $2 } /^version/ { printf "rust      %s %s\n", n, $2 }' >> "$f"
        if "$h/build-blood.sh" > "$log" 2>&1 && (cd "$h" && CARGO_TARGET_DIR="${h%/harness*}/target/m-$x" cargo test --release --locked --no-fail-fast -- --include-ignored --nocapture) >> "$log" 2>&1
        then v=pass; else v=FAIL; bad=1; fi
        # The tests and what they say of their counts; no warnings, no builds.
        grep -E '^test |cases|iterations=|comparisons|residues|answers|mismatches|refused=' "$log" | grep -vE '^test result: ok. 0 passed|has been running' >> "$f" || true
    fi
    echo "$v" >> "$f"; echo "$x: $v"
done
exit $bad
