#!/bin/bash
# An Android emulator on a machine without a screen: Google's own files, each by its SHA-256, no sdkmanager and no account.
#   emulator.sh get FOLDER API ...      the emulator, adb and the image of each API level (34: Android 14, 36: Android 16)
#   emulator.sh boot FOLDER API [PORT]  makes a new device, starts it, waits until it is up and says how long that took. ACCEL=off: without /dev/kvm
#   emulator.sh again FOLDER API [PORT] starts that device once more with all that lies on it
#   emulator.sh stop FOLDER API [PORT]
# An API level with a d behind it (31d, 34d, 36d) is the plain image, without Google's own apps. SCREEN=WIDTHxHEIGHTxDENSITY: another screen than 1080x2400x420.
set -euo pipefail
what=${1:?get, boot, again or stop}; mkdir -p "${2:?the folder}"; d=$(cd "$2" && pwd); shift 2
g=https://dl.google.com/android/repository
one() { # one URL SHA256 INTO
    f=$d/dl/$(basename "$1"); mkdir -p "$d/dl" "$3"; [ -s "$f" ] || curl -fsSL --retry 4 --proto '=https' -o "$f" "$1"
    echo "$2  $f" | sha256sum -c --quiet; unzip -q -o "$f" -d "$3"; [ -n "${KEEP:-}" ] || rm -f "$f"; }
plain() { one "$g/sys-img/android/$2" "$3" "$d/sdk/system-images/android-$1/default"; }
adb=$d/sdk/platform-tools/adb
case $what in
get)
    one $g/emulator-linux_x64-16970787.zip a4405349d8a9c52136ab7861e5331dc40e85574bd91cb8889a298a2ff4c52e26 "$d/sdk"                # 37.3.10
    one $g/platform-tools_r37.0.3-linux.zip 214548146cadb2ca3508143d8a1d4be4c59de5bb837253e3ede89ed74cf450d1 "$d/sdk"
    for api in "$@"; do case $api in
        34) one $g/sys-img/google_apis/x86_64-34_r14.zip 783a40134baf4f3012d4464fbe1571b1612a0dbd2e7a44d14bd8328923443833 "$d/sdk/system-images/android-34/google_apis" ;;
        36) one $g/sys-img/google_apis/x86_64-36_r07.zip b1bb0769d0bed7698e61f203d7dc9bf6e7c37cd01a39d0d8788a11186bc78160 "$d/sdk/system-images/android-36/google_apis" ;;
        31d) plain 31 x86_64-31_r05.zip f77492768c6449a20d101a2fc0f32865a0aca6067dae6de4e94073fbceda9bca ;;
        33d) plain 33 x86_64-33_r02.zip 297a7384ceb7a3d050d78c98c11e166dd3985ccb72bfa6d13b56b71a4aa5bc22 ;;
        34d) plain 34 x86_64-34_r04.zip b57f6386af25b0fe5488e77196b43c03778c6760e6f4311611d090391b9cb2b3 ;;
        35d) plain 35 x86_64-35_r02.zip 6dd7de33e63ef105cf2fabea6badda1dbe7665c96d8908e5f6e1407e63ff4556 ;;
        36d) plain 36 x86_64-36_r02.zip e1b9d9fb665001ef27b16e57d8762a2d54aec6bff617e17506edb8676667b9da ;;
        *) echo "emulator: no image named for $api" >&2; exit 2 ;;
    esac; done ;;
boot|again)
    api=${1:?the API level}; port=${2:-5554}; export ANDROID_SDK_ROOT=$d/sdk ANDROID_HOME=$d/sdk ANDROID_AVD_HOME=$d/avd ANDROID_EMULATOR_HOME=$d/home
    level=${api%d}; tag=google_apis; [ "$level" = "$api" ] || tag=default; IFS=x read -r wide high dense <<< "${SCREEN:-1080x2400x420}"
    if [ $what = boot ]; then
    a=$d/avd/a$api.avd; rm -rf "$d/avd/a$api.avd"; mkdir -p "$a" "$d/home"
    printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-%s\n' "$a" "$level" > "$d/avd/a$api.ini"
    cat > "$a/config.ini" << C
AvdId=a$api
PlayStore.enabled=false
abi.type=x86_64
disk.dataPartition.size=4G
hw.cpu.arch=x86_64
hw.cpu.ncore=${CORES:-4}
hw.gpu.enabled=yes
hw.gpu.mode=swiftshader_indirect
hw.keyboard=yes
hw.lcd.density=$dense
hw.lcd.height=$high
hw.lcd.width=$wide
hw.ramSize=${RAM:-4096}
image.sysdir.1=system-images/android-$level/$tag/x86_64/
tag.id=$tag
target=android-$level
C
    fi
    [ "${ACCEL:-on}" != off ] || export ANDROID_I_WANT_MY_TCG=yes   # the emulator's own word for it: else it refuses
    t0=$(date +%s)
    nohup "$d/sdk/emulator/emulator" -avd "a$api" -port "$port" -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics -gpu swiftshader_indirect -accel "${ACCEL:-on}" \
        > "$d/a$api.log" 2>&1 < /dev/null & pid=$!; echo $pid > "$d/a$api.pid"
    until [ "$("$adb" -s "emulator-$port" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ]; do
        kill -0 $pid 2> /dev/null || { echo "emulator: it stopped"; tail -30 "$d/a$api.log"; exit 1; }
        [ $(($(date +%s) - t0)) -lt "${WAIT:-600}" ] || { echo "emulator: not up after ${WAIT:-600} s"; tail -30 "$d/a$api.log"; exit 1; }
        sleep 2; done
    p() { "$adb" -s "emulator-$port" shell getprop "$1" | tr -d '\r'; }
    echo "up after $(($(date +%s) - t0)) s: Android $(p ro.build.version.release), API $(p ro.build.version.sdk), $(p ro.build.fingerprint)" ;;
stop)
    api=${1:?the API level}; "$adb" -s "emulator-${2:-5554}" emu kill > /dev/null 2>&1 || :
    for _ in $(seq 30); do kill -0 "$(cat "$d/a$api.pid")" 2> /dev/null || exit 0; sleep 1; done; kill "$(cat "$d/a$api.pid")" ;;
*) echo "emulator: what is $what?" >&2; exit 2 ;;
esac
