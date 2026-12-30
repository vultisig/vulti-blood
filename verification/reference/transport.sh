#!/bin/sh
# A local upstream tree enables an independent reconstruction of the stored digests.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [ -n "${UPSTREAM_TREES:-}" ]; then
    python3 -B "$here/../cic/handshake/origins.py" "$UPSTREAM_TREES"
    : "${BQUIC_SRC:=$UPSTREAM_TREES/bquic}"
else
    echo "Using stored handshake source excerpts. Set UPSTREAM_TREES to audit all five source trees."
fi
set --
if [ -n "${BQUIC_SRC:-}" ]; then set -- --bquic "$BQUIC_SRC"; fi
python3 -B "$here/transport/audit.py" "$@"
