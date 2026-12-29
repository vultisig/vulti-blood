#!/bin/sh
# Probe regular-file limits, callback cancellation and content types without UIKit.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-$PWD}/ios-files.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/src"
echo 'Workspace { members: ["src"] }' >"$d/workspace.blood"
echo 'Package { name: "ui_shell", caps: [.Fs], ffi: Ffi { symbols: ["vulti_ios_*"] } }' >"$d/src/package.blood"
echo 'namespace ui_shell.jobs
pub enum Answer { Failed, File { path: str, bytes: Vec<u8> }, TooLarge { path: str } }' >"$d/src/jobs.blood"
sed '/^pub struct Ask {/,$d' "$here/../../../blood/ui_shell/panel.blood" >"$d/src/panel.blood"
sed -n '/^namespace /p; /^struct DocumentResult /p; /^fn document_types(/,/^}/p; /^fn document_bytes(/,/^}/p; /^fn discard_document(/,/^}/p; /^fn document_deliver(/,/^}/p; /^fn document_take(/,/^}/p' "$here/../documents_ios.blood" >"$d/src/documents.blood"
cp "$here/document_tests.blood" "$d/src/"
cd "$d"
blood test ui_shell
blood test ui_shell --release
