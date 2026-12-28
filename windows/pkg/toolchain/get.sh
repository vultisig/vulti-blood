#!/bin/bash
# get.sh      fetches and builds in $WIN what the Windows build needs (reports/windows/tools.md: each download by its version and SHA-256). Linux x64; bash, curl,
# unzip, python3, a system clang. About 15 minutes and 3 GB; what is there already stays.
set -eu; here=$(cd "$(dirname "$0")" && pwd); W=${WIN:-/opt/win}; mkdir -p "$W"/{dl,seed,mingw,sdk,fork,crt}; cd "$W"
FORK=ee53718285427d23b6ed0186e4393b4339b2b2a2                       # vultisig/blood, vulti/all-0.0.23: for --emit staticlib
UI=${UI_COMMIT:-8dce7591522532dcca8d48fdf7be5f4c1a06170b}           # vultisig/blood, vulti/ui-windows: the toolkit and its std
SDK=https://api.nuget.org/v3-flatcontainer V=10.0.26100.1742
get() { [ -e "dl/$1" ] || { curl -fsSL --retry 4 -o "dl/$1.part" "$2"; echo "$3  dl/$1.part" | sha256sum -c --quiet; mv "dl/$1.part" "dl/$1"; }; }
get blood.tgz https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-linux-x86_64.tar.gz 22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a
get mingw.tar.xz https://github.com/mstorsjo/llvm-mingw/releases/download/20250709/llvm-mingw-20250709-ucrt-ubuntu-22.04-x86_64.tar.xz 60cafae6474c7411174cff1d4ba21a8e46cadbaeb05a1bace306add301628337
get sdk.zip $SDK/microsoft.windows.sdk.cpp/$V/microsoft.windows.sdk.cpp.$V.nupkg cea18bcdb33096a94e441a8fdf2db138e356b020a1b5f27d6ddfea1bcec48eb2
get sdk-x64.zip $SDK/microsoft.windows.sdk.cpp.x64/$V/microsoft.windows.sdk.cpp.x64.$V.nupkg 5d6f15177ff6a8bf7d8ac67b4cf204376fa0d6a09c103bb9e7d6250c4ec8a4b1
get sdk-arm64.zip $SDK/microsoft.windows.sdk.cpp.arm64/$V/microsoft.windows.sdk.cpp.arm64.$V.nupkg 03e50505ec93d0f7dbcf46bf7c7ae5e47eaf921d015e05c68ad397d36a896343
[ -x seed/blood ] || tar xzf dl/blood.tgz -C seed
[ -x mingw/bin/clang ] || tar xJf dl/mingw.tar.xz -C mingw --strip-components=1
[ -d sdk/c/um/x64 ] || { unzip -q -o dl/sdk.zip 'c/Include/*' -d sdk; unzip -q -o dl/sdk-x64.zip 'c/*' -d sdk; }
[ -d sdk/c/um/arm64 ] || unzip -q -o dl/sdk-arm64.zip 'c/*' -d sdk
tree() { [ -d "$1/.git" ] || { git init -q "$1"; git -C "$1" remote add origin https://github.com/vultisig/blood; }; git -C "$1" cat-file -e "$2" 2>/dev/null || git -C "$1" fetch -q --depth 1 origin "$2"; git -C "$1" checkout -q --detach "$2"; }
tree src-fork $FORK; tree src-ui $UI
WIN=$W "$BASH" "$here/crt.sh"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-4}; unset BLOOD_STD_STORE BLOOD_CC
[ -e std-ui/sysroot.k2 ] || (cd src-ui && BLOOD_CACHE_DIR=$W/cache/stock ../seed/blood build --std-store "$W/std-ui")
[ -x fork/blood ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/seed ../seed/blood build --dev blood.drive.main -o "$W/fork/blood")
[ -e fork/std-store/sysroot.k2 ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/fork ../fork/blood build --std-store "$W/fork/std-store")
