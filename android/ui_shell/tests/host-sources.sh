#!/bin/sh
# Check source selection without linking a device library or creating an APK.
set -eu
python3 - "${1:?assembled Android workspace}" "${EMULATOR:-0}" <<'PY'
from pathlib import Path
import re, sys

app = Path(sys.argv[1]) / 'app'
emulator = sys.argv[2] == '1'
manifest = (app / 'package.blood').read_text()
sources = re.findall(r'"(android/[^"]+\.(?:c|S))"', manifest)
if sources.count('android/phone.c') != 1 or len(sources) != len(set(sources)):
    raise SystemExit('missing phone bridge or duplicated host source')
for source in sources:
    if not (app / source).is_file():
        raise SystemExit(f'missing Android host source {source}')
for name in ('android/uname.c', 'android/f16.c', 'android/f16.S'):
    if (name in sources) != emulator or (app / name).exists() != emulator:
        raise SystemExit(f'wrong target for emulator source {name}')
for path in ('main.blood', 'sheet_host.blood', 'core/phone.blood'):
    source = (app / path).read_text()
    if 'app.host.Desk(' in source or 'app.host.Table' in source:
        raise SystemExit(f'fixture host in Android device path {path}')
print(f'Android host sources verified, emulator={emulator}, files={len(sources)}')
PY
