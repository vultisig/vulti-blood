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
# The names of the 0.0.27 toolkit (names-27.sed), where it is that one.
new = b"fn dispatch_enqueue<" in (ws / "pkg/ui/step.blood").read_bytes()
names = [tuple(x.replace("\\.", ".").encode() for x in line.split("/")[1:3]) for line in (source.parent / "names-27.sed").read_text().splitlines() if line.startswith("s/")]
def named(b):
    for a, c in names if new else []: b = b.replace(a, c)
    return b
if 'name: "apple_glass"' in (ws / "app/package.blood").read_text() or '"apple_glass"' in (ws / "workspace.blood").read_text():
    sys.exit("unexpected Apple window dependency in Android workspace")
tests = sorted(source.rglob("*.blood"))
crawl = source / "crawl_tests.blood"
if crawl not in tests:
    sys.exit("missing shared crawl test")
for test in tests:
    copy = ws / "app/tests" / test.relative_to(source)
    expected = named(test.read_bytes())
    if test == crawl:
        marker = b'            // Linux and Windows only. desktop_tests reaches it outside the Mac crawl.\n'
        arm = b'            .FilePreview => "sheet file preview"\n'
        if expected.count(marker) != 1 or arm in expected:
            sys.exit("unexpected shared crawl sheet match")
        expected = expected.replace(marker, arm + marker)
    if not copy.is_file() or copy.read_bytes() != expected:
        sys.exit(f"missing or changed shared test file: {copy}")
for name in ("cf", "wait"):
    shell = ws / "shell/ui_shell"
    if not (shell / f"{name}_phone.blood").is_file() or (shell / f"{name}_tests.blood").exists():
        sys.exit(f"the phone must have exactly one copy of the {name} handles")
for name in ("real_app", "by_words", "watched"):
    if (ws / f"app/core/{name}.blood").exists():
        sys.exit(f"unexpected desktop entry: {name}")
print(f"{len(tests) - 1} shared test files unchanged, exact Android preview arm in crawl, camera handles present once")
PY
cd "$ws"
blood check app
