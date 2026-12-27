#!/bin/sh
# changes.sh BQUIC: every line in which blood/net/iroh/quic differs from bquic's own checkout BQUIC (at fe89e484).
set -eu
here=$(cd "$(dirname "$0")/../../.." && pwd)
[ "$(git -C "$1" rev-parse HEAD)" = fe89e48440800beaf375b17074bf560dd1ab2761 ] || { echo "not bquic at fe89e484" >&2; exit 1; }
diff -r -x LICENSE -x THIRD-PARTY-NOTICES.md -x io -x cores "$1/pkg/bquic" "$here/blood/net/iroh/quic" || [ $? = 1 ]
