#!/bin/sh
set -eu
cd "$(dirname "$0")"
checker=${LEAN:-"$HOME/.elan/toolchains/leanprover--lean4---v4.21.0/bin/lean"}
if [ ! -x "$checker" ]; then checker=lean; fi
"$checker" --version
"$checker" Alignment.lean
