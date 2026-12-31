#!/bin/sh
# note-signs.sh      the tools of a note have signs of their own (note-signs.py).
set -eu
python3 "$(cd "$(dirname "$0")" && pwd)/note-signs.py"
