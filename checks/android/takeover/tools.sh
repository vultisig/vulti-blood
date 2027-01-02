#!/bin/bash
# tools.sh FOLDER     Google's SDK platform, build tools and NDK as release/pins names them, and adb: FOLDER/sdk. Then: . FOLDER/env.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); mkdir -p "$1"; d=$(cd "$1" && pwd)
pin() { sed -n "s/^$1=//p" "$root/release/pins" | head -1; }
one() { # one NAME WHERE: the archive's own top folder becomes sdk/WHERE
    [ ! -e "$d/sdk/$2" ] || return 0; u=$(pin "$1_URL"); f=$d/$(basename "$u"); curl -fsSL --retry 4 --proto '=https' -o "$f" "$u"
    echo "$(pin "$1_SHA256")  $f" | sha256sum -c --quiet; rm -rf "$d/un"; mkdir -p "$d/un" "$(dirname "$d/sdk/$2")"; unzip -q "$f" -d "$d/un"; mv "$d"/un/* "$d/sdk/$2"; rm -rf "$f" "$d/un"; }
one ANDROID_PLATFORM "platforms/$(pin ANDROID_PLATFORM)"; one ANDROID_BUILD_TOOLS "build-tools/$(pin ANDROID_BUILD_TOOLS)"; one ANDROID_NDK "ndk/$(pin ANDROID_NDK_VERSION)"
mkdir -p "$d/sdk/licenses"; printf '\n24333f8a63b6825ea9c5514f83c2829b004d1fee' > "$d/sdk/licenses/android-sdk-license"   # Gradle asks for it; nothing else is fetched into this folder
echo "export ANDROID_HOME=$d/sdk ANDROID_SDK_ROOT=$d/sdk ANDROID_NDK_ROOT=$d/sdk/ndk/$(pin ANDROID_NDK_VERSION) ANDROID_NDK_HOME=$d/sdk/ndk/$(pin ANDROID_NDK_VERSION)" > "$d/env.sh"; echo "tools: $(ls "$d/sdk")" | tr '\n' ' '; echo
