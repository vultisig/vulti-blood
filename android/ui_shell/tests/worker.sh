#!/bin/sh
# worker.sh [scratch parent outside BLOOD_CACHE_DIR]. Linux check of the Android worker while a synthetic disk call is held.
# Use the real worker loop and Disk adapter. No JNI, devices or vaults.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/worker.XXXXXXXX")
trap 'rm -rf "$ws"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$ws/worker"
project=$ws/worker
cp "$here/worker_tests.blood" "$project/"
python3 - "$here" "$project" <<'PY'
from pathlib import Path
import re
import sys

here, ws = map(Path, sys.argv[1:])
src = here / "../../../blood/ui_app"
entry = (here / "../entry.blood").read_text()

def declaration(source, header):
    match = re.search("^" + re.escape(header) + r".*?^}", source, re.S | re.M)
    if not match:
        raise SystemExit(f"Missing declaration {header}")
    return match.group()

(ws / "package.blood").write_text('Package { name: "app", src: ".", caps: [], test_caps: [.Scheduler] }\n')
(ws / "patient.blood").write_text((src / "core/patient.blood").read_text())
disk = declaration((src / "core/device.blood").read_text(), "pub service Disk")
(ws / "device.blood").write_text("namespace app.device\npub enum Given { Nothing }\n" + disk + "\n")
(ws / "account.blood").write_text("namespace app.accounts\npub enum Ask { Nothing }\npub enum Told { Nothing }\n")
(ws / "phone.blood").write_text("namespace app.phone\npub fn ring() {}\n")

# Only the fixture's run and ring replace app services. Keep the worker body.
worker = declaration((src / "jobs.blood").read_text(), "pub service Worker")
jobs = declaration(entry, "fn phone_jobs")
jobs = re.sub(r"needs .*? \{\n", "needs { app.device.Disk, std.tasks.Tasks } {\n", jobs, count=1)
parts = ["namespace app", worker, declaration(entry, "layer Lanes"), jobs, declaration(entry, "fn let_go")]
(ws / "worker.blood").write_text("\n".join(parts) + """
pub enum Job { Read, End { id: u64 } }
pub enum Answer { Read { yes: bool }, End }
fn run(move job: Job) -> Answer needs { app.device.Disk } {
    match move job { .Read => .Read { yes: app.device.Disk.read("sample").is_some() }, .End { .. } => .End }
}
""")
PY
(cd "$project" && blood test)
