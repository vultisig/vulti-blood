#!/bin/sh
# long.sh OURS OTHER [changes, 10]: many changes in a row between two linked devices of one vault, ours and a released one (long.py says what).
# OURS: the app built with got.patch. OTHER: v26.6 to v26.9. Of the machine: W, the work folder of setup.sh; NEW, a folder that is not there yet; T, the
# libraries of checks/net/tailcat-peer (libtailcat.so, tailcat-peer). About 2.5 minutes for 10, 6 for 30. Its last line says how many were good and wrong.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ours=$(realpath "$1"); T=${T:-/opt/net/tailcat/bin}; mkdir "$NEW"; NEW=$(cd "$NEW" && pwd); W=$(cd "$W" && pwd)
exec env GO_LIB="$T" "$here/../net/libtailcat/live.sh" "$T/libtailcat.so" "$T/libtailcat.so" "$T/tailcat-peer" "$NEW" with python3 "$here/long.py" "$ours" "$W" "$2" "$NEW/run" "${3:-10}"
