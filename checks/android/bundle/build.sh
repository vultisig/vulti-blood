#!/bin/bash
# build.sh COMMIT OUT AAB-SHA256 LIB-SHA256     release's bundle of COMMIT with its x86-64 half, held to the two sums, and the APK that bundletool cuts from it for every
# device (--mode=universal), signed with a key made here. The bundle's own sum goes by the JDK too: another one is said and no fault; another library is one.
set -euo pipefail; c=$1 out=$(realpath -m "$2") aab=$3 lib=$4; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); cd "$root"; mkdir -p "$out"
checks/ci/tools.sh; . "$VT/env.sh"
sudo apt-get update -qq; sudo apt-get install -y -qq clang-18 lld-18 libllvm20 openjdk-17-jdk-headless > /dev/null
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64; export PATH=$JAVA_HOME/bin:$PATH; unset BLOOD_CC VB_KIND; w=$(mktemp -d)
git fetch -q --depth 1 origin "$c"; git worktree add -q --detach "$w/tree" "$c"; cmp release/pins "$w/tree/release/pins" || echo "the pins of $c are others than this branch's"
(cd "$w/tree" && VB_ANDROID_X64=yes VULTI_ANDROID_ID=org.vulti.blood VULTI_APP_NAME="Vulti Blood" VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh android "$w/out") || { tail -20 "$w"/out/work/*.log; exit 1; }
b=$(ls "$w"/out/*.aab); unzip -q -o "$b" 'base/lib/x86_64/libapp.so' -d "$w/in"; l=$(sha256sum < "$w/in/base/lib/x86_64/libapp.so" | cut -c1-64) a=$(sha256sum < "$b" | cut -c1-64)
{ echo "commit $c, $(javac -version 2>&1 | tail -1)"; [ "$a" = "$aab" ] && echo "the bundle is the one named: $a" || echo "the bundle has ANOTHER SUM: $a, named $aab"
  [ "$l" = "$lib" ] && echo "its lib/x86_64/libapp.so is the one named: $l" || echo "its x86-64 library is ANOTHER: $l, named $lib"; } | tee "$out/said"; [ "$l" = "$lib" ] || exit 1
t=${VB_TOOLS:-$HOME/.cache/vulti-blood-release}; bt=$(ls -d "$t"/android-sdk-*/build-tools/* | head -1); tool=$(ls "$t"/dl/*bundletool*.jar | head -1)
keytool -genkeypair -keystore "$w/test.jks" -storepass test-only -keypass test-only -alias test -keyalg RSA -keysize 2048 -validity 3650 -dname CN=test 2> /dev/null
java -jar "$tool" build-apks --bundle="$b" --output="$w/u.apks" --mode=universal --aapt2="$bt/aapt2" --ks="$w/test.jks" --ks-pass=pass:test-only --ks-key-alias=test > /dev/null
unzip -q -o "$w/u.apks" universal.apk -d "$out"; "$bt/apksigner" verify --print-certs "$out/universal.apk" | grep -m1 SHA-256; unzip -l "$out/universal.apk" | grep libapp; sha256sum "$out/universal.apk"
git worktree remove --force "$w/tree"
