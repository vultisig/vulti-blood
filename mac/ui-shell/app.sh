#!/bin/sh
# The app's program for bundle.sh --exe, as small as its link can make it: blood/ui_app/workspace.sh, then a release build.
#   BLOOD_SRC=<the toolkit> BLOOD_STD_STORE=<its std store> mac/ui-shell/app.sh <new folder> [flag of `blood build` ...]
# makes <folder>/ws and <folder>/vulti-ui. VB_MAP=<file> writes the linker's map there too. The compiler's own back end stays the usual one.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
to=${1:?a folder}; shift
mkdir -p "$to"; to=$(cd "$to" && pwd)
"$here/../../blood/ui_app/workspace.sh" "$to/ws"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_RELEASE_CC=libllvm BLOOD_CC="$here/link/clang" BLOOD_DIRECT_LD=0
cd "$to/ws" && blood check app && blood build app.main --release "$@" -o "$to/vulti-ui"
echo "$to/vulti-ui: $(wc -c < "$to/vulti-ui") bytes"
