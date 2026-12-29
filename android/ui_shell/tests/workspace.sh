#!/bin/sh
# Check the assembled Android workspace on Linux. No SDK, JVM or device is needed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?the folder made by android/ui_shell/workspace.sh}
sh "$here/host-sources.sh" "$ws"
cmp "$here/phone_actions_tests.blood" "$ws/app/tests/phone_actions_tests.blood"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
python3 - "$here/../../../blood/ui_app/tests" "$ws" <<'PY'
import sys
from pathlib import Path

source, ws = map(Path, sys.argv[1:])
if 'name: "apple_glass"' in (ws / "app/package.blood").read_text() or '"apple_glass"' in (ws / "workspace.blood").read_text():
    sys.exit("unexpected Apple window dependency in Android workspace")
tests = sorted(source.rglob("*.blood"))
if not tests:
    sys.exit("no shared tests found")
for test in tests:
    copy = ws / "app/tests" / test.relative_to(source)
    if not copy.is_file() or copy.read_bytes() != test.read_bytes():
        sys.exit(f"missing or changed shared test file: {copy}")
for name in ("cf", "wait"):
    shell = ws / "shell/ui_shell"
    if not (shell / f"{name}_phone.blood").is_file() or (shell / f"{name}_tests.blood").exists():
        sys.exit(f"the phone must have exactly one copy of the {name} handles")
for name in ("real_app", "by_words", "watched"):
    if (ws / f"app/core/{name}.blood").exists():
        sys.exit(f"unexpected desktop entry: {name}")
print(f"{len(tests)} shared test files unchanged; camera handles present once")
PY
cd "$ws"
blood check app
