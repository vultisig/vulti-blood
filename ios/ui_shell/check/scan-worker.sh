#!/bin/sh
# Exercise both cancellation orders using a synthetic camera ownership token.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/scan-worker.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/src"
echo 'Workspace { members: ["src"] }' > "$d/workspace.blood"
echo 'Package { name: "ui_shell", caps: [] }' > "$d/src/package.blood"
echo 'namespace ui_shell.jobs
pub enum Answer { No, Failed, Camera { camera: ui_shell.camera.Running } }' > "$d/src/jobs.blood"
sed -n '/^namespace /p; /^struct PendingScan /p; /^fn scan_deliver(/,/^}/p; /^fn scan_pending(/,/^}/p; /^fn scan_ready(/,/^}/p; /^pub fn phone_result(/,/^}/p' "$here/../camera_ios.blood" |
    sed 's/ needs { Av, ui_shell.cf.Sys, ui_shell.wait.Dispatch, objc.BlockRuntime }//; s/ needs { Av, ui_shell.cf.Sys, ui_shell.wait.Dispatch }//; s/ needs { std.Unsafe, std.os.Libc }//' > "$d/src/worker.blood"
# Use a counting capture session and dispatch handles with the real stop path.
sed -n '/^pub fn Scan.stop(/,/^}/p' "$here/../../../blood/ui_shell/camera.blood" |
    sed 's/ needs { Av, ui_shell.cf.Sys, ui_shell.wait.Dispatch }//; s/Av.stop/mock_stop/; s/Av.hear/mock_hear/' >> "$d/src/worker.blood"
cp "$here/scan_worker_tests.blood" "$d/src/"
cd "$d"
blood test ui_shell
blood test ui_shell --release
