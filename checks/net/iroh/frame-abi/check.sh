#!/bin/bash
# Run after build.sh. Native C is the test caller only.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "${1:?provide the build output directory}"
flags=()
if [ "${2:-}" = --consumer ]; then
    flags=(-DCHECK_CONSUMER)
elif [ -n "${2:-}" ]; then
    exit 2
fi
cc "${flags[@]}" -std=c11 -Wall -Wextra -Werror -I. "$here/native.c" -L. -lframe_probe -Wl,-rpath,'$ORIGIN' -o native
stat -c '%n %s bytes' libframe_probe.so frame_probe.wasm
readelf -d libframe_probe.so | grep NEEDED
nm -D --undefined-only libframe_probe.so
timeout 90s node "$here/check.mjs" "${2:-}" "${3:-}"
