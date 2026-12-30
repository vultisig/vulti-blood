#!/bin/sh
# Assemble a windowless Blood view. No Apple app, account or signing input.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?empty scratch directory}
UI_REV=${UI_REV:-b403ece40dcfcee0b938836bec3e6ff00eafc53d} sh "$here/../view/workspace.sh" "$out"
mkdir "$out/apple"
cp "$here"/*.blood "$out/apple/"
python3 - "$out/workspace.blood" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
if s.count('"layout", "view"') != 1:
    sys.exit("unexpected watch workspace")
p.write_text(s.replace('"layout", "view"', '"layout", "view", "apple"'))
PY
