#!/bin/bash
# tools.sh      for .github/workflows/gate.yml, and for any new Linux x86-64 machine: what the app's gate needs, in $VT (default /opt/vt-gate). What is there stays.
# Everything by release/pins and by nothing else:
#   - THE compiler: built here from github.com/vultisig/blood at BLOOD_COMPILER with upstream's own release as the seed (BLOOD_SEED_URL, by
#     BLOOD_SEED_SHA256), by the recipe of reports/fork/move-0.0.27/compiler.md: a fresh checkout, an empty cache, clang-18 and lld-18 1:18.1.3,
#     libLLVM.so.20.1 of libllvm20 1:20.1.2 (Ubuntu 24.04's own packages). What comes out must be BLOOD_COMPILER_SHA256, or this stops.
#   - the toolkit BLOOD_UI in the same clone (blood/ui_app/workspace.sh takes its packages from there), and the std store of the COMPILER's
#     own tree, BLOOD_COMPILER: the toolkit's branch has an older std (14 files differ), and the gate must test the program with the std
#     the pinned compiler stands on, as the gate's owner's machine and scripts/test-now/tools.sh build it
# Then: . $VT/env.sh
# The first time some ten minutes, 8 GB of memory at the peak and 1 GB kept; nothing is built that is there. No secret is used; all sources are public.
# The compiler of BLOOD_VERSION for the core's tests is another: checks/ci/core-tools.sh.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); V=${VT:-/opt/vt-gate}; mkdir -p "$V"/{dl,seed,compiler}; cd "$V"
# First the artifact of .github/workflows/compiler.yml, where a login to this repository is at hand: the same bytes in seconds. VB_NO_FETCH=1: build.
if [ -z "${VB_NO_FETCH:-}" ]; then rc=0; VT=$V "$here/fetch-compiler.sh" || rc=$?; case $rc in 0) exit 0 ;; 3) echo "tools: building it here" >&2 ;; *) exit $rc ;; esac; fi
pin() { v=$(sed -n "s/^$1=//p" "$root/release/pins" | head -1); [ -n "$v" ] || { echo "tools: release/pins has no $1" >&2; exit 1; }; printf %s "$v"; }
URL=$(pin BLOOD_SEED_URL); SUM=$(pin BLOOD_SEED_SHA256); COMMIT=$(pin BLOOD_COMPILER); BIN=$(pin BLOOD_COMPILER_SHA256); UI=$(pin BLOOD_UI); REPO=$(pin BLOOD_REPO)
GCC13_DEV=13.3.0-6ubuntu2~24.04.2; LLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1; LLVM_SUM=4b93481bd1c9d42c0951275dd275d4a9d30db78c309ae2cc0405669bc6dbbf8a
# What the recipe's build is made with on this machine: said when the bytes are not the pin's.
with() {
    echo "tools: built with:"; dpkg-query -W -f '  ${Package} ${Version}\n' clang-18 lld-18 libllvm20 libllvm18 libc6-dev libgcc-13-dev libgcc-14-dev binutils gcc 2> /dev/null || :
    for f in /usr/bin/clang-18 /usr/bin/ld.lld-18 /usr/lib/gcc/x86_64-linux-gnu/13/crtbegin.o /usr/lib/gcc/x86_64-linux-gnu/13/libgcc.a "$LLVM" /usr/lib/x86_64-linux-gnu/crt1.o /usr/lib/x86_64-linux-gnu/libc_nonshared.a; do [ ! -e "$f" ] || echo "  $(sha256sum < "$f" | cut -c1-16) $f"; done
    echo "  on PATH: $(command -v clang ld.lld lld cc ld 2> /dev/null | tr '\n' ' ')"; ls /usr/bin/ld.lld-* /usr/bin/clang-[0-9]* /usr/lib/x86_64-linux-gnu/libLLVM*.so* /usr/lib/llvm-*/lib/libLLVM*.so* 2> /dev/null | tr '\n' ' '; echo
    [ ! -f compiler/blood.new ] || { echo "  $(./compiler/blood.new --version 2>&1 | head -1)"; readelf -p .comment compiler/blood.new 2> /dev/null | grep -v "^$" | head -8; }
}
is() { [ -f "$1" ] && [ "$(sha256sum < "$1" | cut -c1-64)" = "$2" ]; }
[ -d src/.git ] || { git init -q src; git -C src remote add origin "$REPO"; }
for c in $COMMIT $UI; do git -C src cat-file -e "$c^{commit}" 2> /dev/null || git -C src fetch -q --depth 1 origin "$c"; done
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO BLOOD_JOBS
GCC13=/usr/lib/gcc/x86_64-linux-gnu/13
gcc13() { # libgcc-13-dev at the pin's version, and no newer gcc for clang to take
    [ -e $GCC13/crtbegin.o ] && [ "$(dpkg-query -W -f '${Version}' libgcc-13-dev 2> /dev/null)" = "$GCC13_DEV" ] || { sudo apt-get update -qq && sudo apt-get install -y -qq "libgcc-13-dev=$GCC13_DEV" > /dev/null; }
    for g in /usr/lib/gcc/x86_64-linux-gnu/1[4-9]; do
        [ -d "$g" ] || continue
        # Only on a machine of GitHub's, which is thrown away after the job; anywhere else nothing of the system is moved.
        if [ "${GITHUB_ACTIONS:-}" = true ]; then sudo mkdir -p /opt/gcc-aside && sudo mv "$g" /opt/gcc-aside/; else echo "tools: $g is newer than gcc 13: the std store will not be the pin's bytes" >&2; fi
    done
}
if ! is compiler/blood "$BIN"; then
    # The recipe's three: where one is missing, from Ubuntu's own archive; another libLLVM gives another compiler, which the sum below refuses.
    if [ ! -x /usr/bin/clang-18 ] || [ ! -x /usr/bin/ld.lld-18 ] || [ ! -e $LLVM ]; then sudo apt-get update -qq && sudo apt-get install -y -qq clang-18 lld-18 libllvm20 > /dev/null; fi
    is $LLVM $LLVM_SUM || echo "tools: $LLVM is not the recipe's (libllvm20 1:20.1.2-0ubuntu1~24.04.3): $(dpkg-query -W -f '${Version}' libllvm20 2> /dev/null)" >&2
    [ -e "dl/$SUM.tgz" ] || { curl -fsSL --retry 4 --proto '=https' -o dl/seed.part "$URL"; echo "$SUM  dl/seed.part" | sha256sum -c --quiet; mv dl/seed.part "dl/$SUM.tgz"; }
    rm -rf seed fresh cache-fresh; mkdir seed; tar xzf "dl/$SUM.tgz" -C seed; seedbin=$(find "$V/seed" -name blood -type f -perm -u+x | head -1)
    git -C src worktree prune; git -C src worktree add -q --detach "$V/fresh" "$COMMIT"       # a new checkout, never one that was built in
    # clang links with the start files and libgcc of the NEWEST gcc on the machine. The pin was made where that is gcc 13 (.comment: "GCC: (Ubuntu
    # 13.3.0-6ubuntu2~24.04.2)"); GitHub's image also has gcc 14's, and the same recipe gave other bytes there (67aface4..., 2026-12-31). So
    # clang-18 is told gcc 13's folder, through a program of that name, and libgcc-13-dev is the archive's current one.
    gcc13
    mkdir -p cc; printf '#!/bin/sh\nexec /usr/bin/clang-18 --gcc-install-dir=%s "$@"\n' $GCC13 > cc/clang-18; chmod +x cc/clang-18
    (cd fresh && BLOOD_CACHE_DIR=$V/cache-fresh BLOOD_CC=$V/cc/clang-18 BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$LLVM \
        "$seedbin" build --release blood.drive.main -o "$V/compiler/blood.new" > "$V/compiler.out" 2>&1) || { tail -8 "$V/compiler.out" >&2; exit 1; }
    is compiler/blood.new "$BIN" || { echo "tools: the compiler built here is $(sha256sum < compiler/blood.new | cut -c1-64), release/pins names $BIN" >&2; with >&2; exit 1; }
    mv compiler/blood.new compiler/blood
    git -C src worktree remove --force "$V/fresh"; rm -rf cache-fresh seed cc "dl/$SUM.tgz" std std-of
fi
if [ "$(cat std-of 2> /dev/null)" != "$BIN $COMMIT" ]; then
    git -C src worktree prune; rm -rf ui std; git -C src worktree add -q --detach "$V/ui" "$COMMIT"
    # With the release's three names (release/lib.sh), and clang-18 by its own path: the store's bytes go by them (the C compiler's path too:
    # through the program above it is another store), and so does the digest release/pins may name. Two machines gave one digest this way
    # (9adef10b..., 2026-12-31); the app's debug build comes out the same bytes with a store built with or without them.
    # The store has one linked file, the dev runtime, and it takes the newest gcc's start files as the compiler does: with gcc 14 on the machine
    # it was another file and the store 537eb410... (run 52927008997 lists it). Blood gives the C compiler no variable of ours (tried:
    # CCC_OVERRIDE_OPTIONS does not reach it) and BLOOD_CC's path is an input, so gcc 13 has to BE the newest: see gcc13.
    gcc13
    (cd ui && BLOOD_CACHE_DIR=$V/cache-std BLOOD_CC=/usr/bin/clang-18 BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$LLVM "$V/compiler/blood" build --std-store "$V/std" > "$V/std.out" 2>&1) || { tail -5 "$V/std.out" >&2; exit 1; }
    echo "$BIN $COMMIT" > std-of; git -C src worktree remove --force "$V/ui"; rm -rf cache-std
fi
# The std store by its bytes too, where release/pins has BLOOD_STD_SHA256: the digest of its files' digests, in the order of their names
# (it is the same on every build: two here gave one). Without that line the store stands on the compiler's sum and the toolkit's commit alone.
STD=$(sed -n 's/^BLOOD_STD_SHA256=//p' "$root/release/pins" | head -1)
got=$(cd std && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-64)
if [ -n "$STD" ] && [ "$got" != "$STD" ]; then
    echo "tools: the std store in $V/std is $got, release/pins names $STD. Its files, for a comparison with a store that is the pin's:" >&2
    (cd std && find . -type f | LC_ALL=C sort | while IFS= read -r f; do echo "  $(sha256sum < "$f" | cut -c1-16) $(wc -c < "$f") $(echo "$f" | awk -F/ '{ print (NF > 2 ? substr($(NF - 1), 1, 10) "/" : "") substr($NF, 1, 40) }')"; done) >&2
    for f in $(find std -name '*.so'); do echo "  $f:"; readelf -p .comment "$f" | grep -E '\[' || :; done >&2
    with >&2; exit 1
fi
# Which std the store is of, by the one folder under k2-std: BLOOD_STD_KEY of release/pins is the pinned compiler's own std (the toolkit
# branch's older std gives another name), on any host; refused on another.
KEY=$(sed -n 's/^BLOOD_STD_KEY=//p' "$root/release/pins" | head -1); key=$(ls std/k2-std 2> /dev/null | tr '\n' ' ' | sed 's/ $//')
[ -z "$KEY" ] || [ "$key" = "$KEY" ] || { echo "tools: the std store in $V/std is of the std '$key', release/pins names $KEY (BLOOD_STD_KEY)" >&2; exit 1; }
mkdir -p bin; ln -sfn "$V/compiler/blood" bin/blood
echo "export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_SRC=$V/src BLOOD_STD_STORE=$V/std BLOOD_CACHE_DIR=\${BLOOD_CACHE_DIR:-$V/cache} PATH=$V/bin:\$PATH" > env.sh
echo "tools: $(bin/blood --version), SHA-256 $BIN, toolkit $UI, std store $got${STD:+ (as pinned)}, in $V"
