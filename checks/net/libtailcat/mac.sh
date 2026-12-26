#!/bin/sh
# On a Mac: builds the library for arm64, compares it with Go's call by call, and has each talk to each through one PUBLIC relay
# (100 kB on each port, test keys made for the run): run it once or twice, not in a loop.
#   mac.sh FOLDER_OF_TAILCAT_H libtailcat.dylib_OF_GO SCRATCH
# The Go library: scripts/build-tailcat.sh host, in vultisig/vulti. Never run where it was written.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
h=$(cd "$1" && pwd); go=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); mkdir -p "$3"; out=$(cd "$3" && pwd)
"$here/build.sh" "$h" "$out"
cc -dynamiclib -o "$out/libtailcat.dylib" -Wl,-force_load,"$out/libtailcat.a" ${LDLIBS:-}
echo "== the same calls to both, on this machine alone"
python3 "$here/same.py" "$go" "$out/libtailcat.dylib" || echo "(differences above)"
echo "== through a public relay"
curl -fsS https://tailcat.dev/derpmap.json | python3 -c '
import json, sys
r = json.load(sys.stdin)["Regions"]; k = sorted(r)[0]
json.dump(r[k], open(sys.argv[1], "w")); print("region", k)' "$out/region.json"
python3 "$here/live.py" "$go" "$out/libtailcat.dylib" "$out/region.json"
