#!/bin/sh
# Exercise the camera frame path alone, without opening a device or starting the desktop.
# BLOOD_SRC points to the local toolkit checkout matching the active compiler.
set -eu
: "${BLOOD_SRC:?a local Blood toolkit checkout}"
root=$(cd "$(dirname "$0")/../.." && pwd)
base=${TMPDIR:-$root/target}
mkdir -p "$base"
scratch=$(mktemp -d "$base/camera.XXXXXX")
to=$scratch/ws
trap 'rm -rf "$scratch"' EXIT
"${CC:-cc}" -std=c17 -Wall -Wextra -Wshadow -Werror -I"$root/linux/ui_shell" "$root/checks/linux/camera_boundary.c" -o "$scratch/boundary"
"$scratch/boundary"
mkdir -p "$to/app" "$to/pkg"
cp "$root"/linux/ui_shell/on_linux/camera_linux*.blood "$to/app/"
cp "$root/checks/linux/camera_driver_tests.blood" "$to/app/"
cat "$root/checks/linux/camera_fake.h" "$root/linux/ui_shell/camera_linux.c" > "$to/app/camera_linux.c"
cp -R "$root/blood/pkg_zxing" "$to/pkg/zxing"
cp -R "$BLOOD_SRC/pkg/image" "$BLOOD_SRC/pkg/verify" "$to/pkg/"
echo 'Workspace { members: ["pkg/verify", "pkg/image", "pkg/zxing", "app"] }' > "$to/workspace.blood"
echo 'Package { name: "app", ffi: Ffi { symbols: ["vulti_camera_*"], linux: Link { c_sources: ["camera_linux.c"] } }, deps: [Dep { name: "image" }, Dep { name: "zxing", allow_ffi: true }] }' > "$to/app/package.blood"
cd "$to" && export BLOOD_JOBS=1
case ${1:-} in
    '') blood test app ;;
    --broken)
        # A duplicate luma sample for the second pixel must break the black/white pair.
        sed -i 's/data\[i + step\]/data[i]/' app/camera_linux.blood
        if blood test app -k 'YUYV respects' > "$scratch/log" 2>&1; then
            echo 'The broken frame reader passed' >&2
            exit 1
        fi
        grep -q 'YUYV respects' "$scratch/log"
        grep 'executed=1 passed=0 failed=1 .*refused=0' "$scratch/log"
        ;;
    --broken-stop)
        # The test must catch a missed STREAMOFF even if every later release succeeds.
        sed -i 's/if s.streaming \&\& !Video.stop()/if false \&\& !Video.stop()/' app/camera_linux_session.blood
        if blood test app -k 'camera session attempts all releases' > "$scratch/log" 2>&1; then
            echo 'The broken camera teardown passed' >&2
            exit 1
        fi
        grep -q 'camera session attempts all releases' "$scratch/log"
        grep 'executed=1 passed=0 failed=1 .*refused=0' "$scratch/log"
        ;;
    --broken-handoff)
        # A cancellation arriving between decode and teardown must suppress the result.
        sed -i 's/if !stopped \&\& reason == .Stopped/if reason == .Stopped/' app/camera_linux_capture.blood
        if blood test app -k 'Linux scan hands off' > "$scratch/log" 2>&1; then
            echo 'The broken camera handoff passed' >&2
            exit 1
        fi
        grep -q 'Linux scan hands off' "$scratch/log"
        grep 'executed=1 passed=0 failed=1 .*refused=0' "$scratch/log"
        ;;
    --broken-route)
        # Treating a Scan as a photo request must fail on the very first blank frame.
        sed -i 's/FirstFrame(want, zxing.Reader.new(), request)/FirstFrame(.Photo, zxing.Reader.new(), request)/' app/camera_linux_capture.blood
        if blood test app -k 'Linux capture routes identical' > "$scratch/log" 2>&1; then
            echo 'The broken camera routing passed' >&2
            exit 1
        fi
        grep -q 'Linux capture routes identical' "$scratch/log"
        grep 'executed=1 passed=0 failed=1 .*refused=0' "$scratch/log"
        ;;
    *) echo "usage: $0 [--broken|--broken-stop|--broken-handoff|--broken-route]" >&2; exit 2 ;;
esac
