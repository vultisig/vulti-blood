#!/bin/sh
# Only the Linux web experiment uses the fork's HTTP package. Reuse the app's existing TLS package unchanged.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
to=${1:?workspace}
rev=${2:?toolkit revision}
case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
    'blood 0.0.25 '*) ;;
    *) echo "Linux web checks need Blood 0.0.25" >&2; exit 1 ;;
esac
set -- pkg/html pkg/schedule pkg/http pkg/tls/io
if [ -n "${UI_TREE:-}" ]; then
    for p do mkdir -p "$to/$(dirname "$p")"; cp -R "$BLOOD_SRC/$p" "$to/$(dirname "$p")"; done
else
    git -C "$BLOOD_SRC" archive "$rev" "$@" > "$to/first-party-http.tar"
    tar -xf "$to/first-party-http.tar" -C "$to"
    rm "$to/first-party-http.tar"
fi
cp "$here"/web_linux*.blood "$to/app/core/"
python3 - "$to" <<'PY'
import sys
from pathlib import Path
root = Path(sys.argv[1])
def replace(path, before, after):
    file = root/path
    data = file.read_text()
    assert data.count(before) == 1, path
    file.write_text(data.replace(before, after))
replace('workspace.blood', '"app"] }', '"pkg/html", "pkg/schedule", "pkg/http", "pkg/tls/io", "app"] }')
replace('app/package.blood', '        Dep { name: "image" }', '''        Dep { name: "image" }
        Dep { name: "http", caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }''')
PY
