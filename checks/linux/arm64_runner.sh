#!/bin/bash
# arm64_runner.sh tools|build|walk|memory      for .github/workflows/linux-arm64.yml, on a new arm64 machine of Ubuntu 24.04 that is thrown away afterwards.
# tools: the pinned compiler, from upstream's own arm64 release as the seed, by the recipe of checks/ci/tools.sh; the toolkit; the pinned clang. build: the .deb for arm64 of COMMIT by the steps of
# release/linux.sh, and whether it is, byte for byte, the one that was built on x86-64 (DEB, APP). walk: it is installed, makes a vault and is walked in a window drawn by software.
# memory: the core of MEMORY for arm64, which has to be CORE, byte for byte the one made on x86-64; the 15 searches for what it leaves behind (checks/wear/residue.sh), and the copies that leave something.
# WHAT: which of the two ways this push is for.
set -euo pipefail
umask 022   # Blood takes no cache that a group may write to, and that machine's folders are so.
WHAT=memory MEMORY=f0027439d88408dc8e196976835383a5b8393acd CORE=1a8e6715c699e7bb90f776edfd58c5beb67a380df0bb78d9e4b6f59a3c369724
RUST_SUM=480fe52727ce7372f0b2597c24e462bb3f25d1dc534a05c3e003cf7254e69153
COMMIT=53a1837c1e8b8167919ada2e11b4ee2c8824cdb8 DEB=ec827720d6753156f3053005b9eff9ffb330c7e5c54659198228145ffa228050 APP=b9caec3546518754c63de63e7686ec7e1cc1bbedd392f18dfd097248d2c619ed
SEED=https://github.com/anomalyco/blood/releases/download/v0.0.27/blood-0.0.27-linux-arm64.tar.gz SEED_SUM=ad4bcbe4fe12e65ca046b0d20f3ee0da6071c7149c9a466cf1626da9133971a8
LLVM_KEY=6084F3CF814B57C1CF12EFD515CF4D18AF4F7421 PATHOPS_ARM64=b0cf532a970e1401c67716bce978c6061601549e2e8e8a30751692a4f3df93a9 FONTTOOLS_ARM64=15acc09befd16a0fb8a8f62bc147e1a82817542d72184acca9ce6e0aeda9fa6d
here=$(cd "$(dirname "$0")" && pwd) V=/opt/vt-arm64; src=$V/app
[ "$(uname -m)" = aarch64 ] && [ "${GITHUB_ACTIONS:-}" = true ] || { echo "for an arm64 machine of GitHub's alone: it moves the system's gcc" >&2; exit 2; }
pin() { sed -n "s/^$1=//p" "$src/release/pins" | head -1; }
env_() { export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_RELEASE_CC=libllvm BLOOD_SRC=$V/src BLOOD_STD_STORE=$V/std PATH=$V/bin:$PATH; }
[ $WHAT = package ] || COMMIT=$MEMORY
case $WHAT:$1 in package:memory|memory:build|memory:walk) echo "not in this run"; exit 0 ;; esac
case ${1:?tools, build, walk or memory} in
tools)
    sudo mkdir -p $V; sudo chown "$USER" $V; cd $V; mkdir -p seed bin compiler
    git init -q "$src"; git -C "$src" remote add origin https://github.com/vultisig/vulti-blood; git -C "$src" fetch -q --depth 1 origin $COMMIT; git -C "$src" checkout -q --detach $COMMIT
    curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key -o key; gpg --show-keys --with-colons key | grep -q "^fpr:*$LLVM_KEY:"; sudo gpg --dearmor -o /usr/share/keyrings/llvm.gpg key
    echo "deb [signed-by=/usr/share/keyrings/llvm.gpg] https://apt.llvm.org/noble/ llvm-toolchain-noble-23 main" | sudo tee /etc/apt/sources.list.d/llvm23.list > /dev/null
    sudo apt-get update -qq
    sudo apt-get install -y -qq --no-install-recommends clang-18 lld-18 libllvm20 clang-23 lld-23 libgcc-13-dev libc6-dev dpkg-dev rpm fakeroot patchelf desktop-file-utils unzip binutils python3-venv \
        xvfb openbox xdotool xclip wmctrl imagemagick x11-utils at-spi2-core gnome-keyring dbus python3-dbus python3-dbusmock python3-pil python3-gi mesa-vulkan-drivers libvulkan1 xdg-utils polkitd fonts-dejavu-core > /dev/null
    for g in /usr/lib/gcc/aarch64-linux-gnu/1[4-9]; do [ ! -d "$g" ] || { sudo mkdir -p /opt/gcc-aside; sudo mv "$g" /opt/gcc-aside/; }; done
    dpkg-query -W -f '  ${Package} ${Version}\n' clang-18 clang-23 lld-23 libllvm20 libgcc-13-dev
    curl -fsSL --retry 4 -o seed.tgz $SEED; echo "$SEED_SUM  seed.tgz" | sha256sum -c --quiet; tar xzf seed.tgz -C seed; rm seed.tgz; seed=$(find $V/seed -name blood -type f -perm -u+x | head -1); "$seed" --version
    git init -q src; git -C src remote add origin "$(pin BLOOD_REPO)"; C=$(pin BLOOD_COMPILER) U=$(pin BLOOD_UI); for c in "$C" "$U"; do git -C src fetch -q --depth 1 origin "$c"; done
    L=$(ls /usr/lib/aarch64-linux-gnu/libLLVM.so.20.1); export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CC=/usr/bin/clang-18 BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$L
    git -C src worktree add -q --detach $V/fresh "$C"
    (cd fresh; BLOOD_CACHE_DIR=$V/cache-fresh "$seed" build --release blood.drive.main -o $V/compiler/blood > $V/compiler.out 2>&1) || { tail -30 compiler.out; exit 1; }
    (cd fresh; BLOOD_CACHE_DIR=$V/cache-std $V/compiler/blood build --std-store $V/std > $V/std.out 2>&1) || { tail -30 std.out; exit 1; }
    ls std/k2-std; pin BLOOD_STD_KEY; rm -rf seed cache-fresh cache-std; git -C src worktree remove --force $V/fresh; ln -s $V/compiler/blood bin/blood; bin/blood --version; df -h / | tail -1 ;;
build)
    env_; cd "$src"; vb_root=$src; export VB_KIND=release VB_PACKAGED=yes VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=-
    # The font's two parts by their versions of release/pins, this machine's files by the sums above.
    p=$HOME/.cache/vulti-blood-release/python-$(pin FONTTOOLS)-$(pin SKIA_PATHOPS); mkdir -p "$(dirname "$p")"; python3 -m venv "$p"
    printf 'fonttools==%s --hash=sha256:%s\nskia-pathops==%s --hash=sha256:%s\n' "$(pin FONTTOOLS)" $FONTTOOLS_ARM64 "$(pin SKIA_PATHOPS)" $PATHOPS_ARM64 > $V/req
    "$p/bin/pip" install -q --disable-pip-version-check --no-deps --only-binary :all: --require-hashes -r $V/req
    . release/lib.sh; . release/tools.sh; w=$V/out/work; mkdir -p "$w/wgpu" "$w/res/words" "$w/words"; export UI_REV; UI_REV=$(pin BLOOD_UI)
    unzip -q "$(vb_fetch WGPU_ARM64)" 'include/*' lib/libwgpu_native.so -d "$w/wgpu"; sh linux/pkg/arm64.sh $V/a64 "$w/wgpu"
    sed 's/exec \([^ ]*\) /exec \1 -DUI_RELEASE /' $V/a64/cc > "$w/cc"; chmod +x "$w/cc"
    BLOOD_LIBLLVM=$(pin LIBLLVM); BLOOD_LIBLLVM=/usr/lib/aarch64-linux-gnu/$(basename "$BLOOD_LIBLLVM"); export BLOOD_LIBLLVM; BLOOD_CC=$w/cc ARCH=arm64 sh linux/ui_shell/build.sh "$w/app"
    git init -q $V/vulti; git -C $V/vulti remote add origin "$(pin VULTI_REPO)"; git -C $V/vulti fetch -q --depth 1 --filter=blob:none origin "$(pin VULTI_SRC)"; git -C $V/vulti archive "$(pin VULTI_SRC)" i18n/words | tar -xf - -C "$w/words"
    cp "$w/words/i18n/words/en.json" "$w/res/words/"; python3 -B blood/i18n/pack.py "$w/words/i18n/words" "$w/res/words.pack"; "$p/bin/python3" -B linux/ui_shell/symbols.py android/ui_shell/res/drawable "$w/res/symbols.otf"
    printf '%s\n' "$VB_VERSION" > "$w/res/version"; python3 -B mac/ui-shell/extension/own.py make "$w/res/extension"
    PATH=$p/bin:$PATH SYSROOT=$V/a64/sys ARCH=arm64 sh linux/pkg/build.sh "$w/app/vulti-blood" "$w/app/helpers" "$w/res" "$w/wgpu/lib/libwgpu_native.so" $V/out > $V/pkg.log 2>&1 || { tail -30 $V/pkg.log; exit 1; }
    python3 -B release/check.py linux $V/out/*.deb | tail -1; mkdir $V/x; dpkg-deb -x $V/out/*.deb $V/x; (cd $V/x; find . -type f | LC_ALL=C sort | xargs -d '\n' sha256sum); stat -c '%s %n' $V/out/*.deb $V/x/opt/vulti-blood/bin/*
    
    a=$(sha256sum < $V/x/opt/vulti-blood/bin/vulti-blood | cut -c1-64) d=$(sha256sum < $V/out/*.deb | cut -c1-64)
    echo "the program $a: $([ "$a" = $APP ] && echo "THE SAME as" || echo "NOT the same as") the one built on x86-64"; echo "the .deb $d: $([ "$d" = $DEB ] && echo "THE SAME as" || echo "NOT the same as") the one built on x86-64"
    [ "$a$d" = "$APP$DEB" ] || { echo "it is another package: what is walked here says nothing of ours" >&2; exit 1; } ;;
walk)
    sudo apt-get install -y -qq $V/out/*.deb > /dev/null; dpkg-query -W vulti-blood; I=/opt/vulti-blood; uname -m; file $I/bin/vulti-blood | cut -c1-120; grep -m1 . /proc/device-tree/model 2> /dev/null || lscpu | grep -i 'model name\|vendor' || :
    run() { sudo env "PATH=$PATH" VK_ICD_FILENAMES="$(ls /usr/share/vulkan/icd.d/lvp_icd*.json | head -1)" timeout 1200 /usr/bin/python3 -u "$@"; }
    bad=0; run "$here/vault.py" $I $V/vault x11 || bad=1; run "$here/slowly.py" $I $V/vault 3 || bad=1; sudo apt-get purge -y -qq vulti-blood > /dev/null; [ ! -e $I ] || bad=1; echo "walked on $(uname -m): $([ $bad = 0 ] && echo good || echo BAD)"; exit $bad ;;
memory)
    env_; cd "$src"; cp "$here/../wear/residue.sh" checks/wear/residue.sh; export BLOOD_LIBLLVM=/usr/lib/aarch64-linux-gnu/libLLVM.so.20.1 BLOOD_CC=/usr/bin/clang-23 VB_PACKAGED=yes BLOOD_CACHE_DIR=$V/cache-core
    mac/blood-ffi/build.sh --target linux-arm64 -o $V/core > $V/core.log 2>&1 || { tail -20 $V/core.log; exit 1; }; tail -1 $V/core.log
    c=$(sha256sum < $V/core/libvulti_blood.a | cut -c1-64); echo "the core $c: $([ "$c" = $CORE ] && echo "THE SAME as" || echo "NOT the same as") the one made on x86-64"
    curl -fsSL --retry 4 -o rust.tar.xz https://static.rust-lang.org/dist/rust-1.100.1-aarch64-unknown-linux-gnu.tar.xz; echo "$RUST_SUM  rust.tar.xz" | sha256sum -c --quiet; mkdir $V/r; tar xJf rust.tar.xz -C $V/r --strip-components 1; rm rust.tar.xz
    $V/r/install.sh --prefix=$V/rust --components=rustc,cargo,rust-std-aarch64-unknown-linux-gnu --disable-ldconfig > /dev/null; rm -rf $V/r; export PATH=$V/rust/bin:$PATH; rustc --version
    . scripts/reference.sh; (cd mac/differential; export CARGO_TARGET_DIR=$V/cargo; reference_for_cargo > /dev/null 2>&1; cargo build --release --locked 2>&1 | tail -1)
    bad=0; CASES=$V/cargo/release/vb-mac-cases CC=clang-23 JOBS=4 sh checks/wear/residue.sh host $V/core $V/left all || bad=1
    echo "the searches on $(uname -m): $([ $bad = 0 ] && echo "nothing left behind, all 15" || echo BAD)"
    mkdir -p $V/cc; ln -sf /usr/bin/clang-23 $V/cc/cc; export PATH=$V/cc:$PATH; TMPDIR=$V sh mac/blood-ffi/residue_calls_broken.sh $V/broken || bad=1
    [ "$c" = $CORE ] || bad=1; exit $bad ;;
esac
