#!/bin/sh
# worker.sh [scratch parent outside BLOOD_CACHE_DIR]. Linux check of the phone worker while a synthetic disk call is held.
# Use the real worker loop and Disk adapter. No JNI, devices or vaults.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/worker.XXXXXXXX")
trap 'rm -rf "$ws"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$ws/worker"
project=$ws/worker
cp "$here/worker_tests.blood" "$project/"
python3 - "$here" "$project" "${2:-android}" <<'PY'
from pathlib import Path
import re
import sys

here, ws = map(Path, sys.argv[1:3])
platform = sys.argv[3]
if platform not in ("android", "ios"):
    raise SystemExit("expected android or ios")
src = here / "../../../blood/ui_app"
entry = (here / "../../.." / platform / "ui_shell/entry.blood").read_text()

def declaration(source, header):
    match = re.search("^" + re.escape(header) + r".*?^}", source, re.S | re.M)
    if not match:
        raise SystemExit(f"Missing declaration {header}")
    return match.group()

(ws / "package.blood").write_text('Package { name: "app", src: ".", caps: [], test_caps: [.Scheduler] }\n')
(ws / "patient.blood").write_text((src / "core/patient.blood").read_text())
disk = declaration((src / "core/device.blood").read_text(), "pub service Disk")
(ws / "device.blood").write_text("namespace app.device\npub enum Given { Nothing }\npub enum VaultAction { Nothing }\npub struct VaultInfo {}\n" + disk + "\n")
(ws / "account.blood").write_text("namespace app.accounts\npub enum Ask { Nothing }\npub enum Told { Nothing }\n")
(ws / "phone.blood").write_text("namespace app.phone\npub fn ring() {}\n")

# Only the fixture's run and ring replace app services. Keep the worker body.
worker = declaration((src / "jobs.blood").read_text(), "pub service Worker")
if platform == "ios":
    if "serve_with(j, a, bell, late)" not in entry:
        raise SystemExit("iOS needs the shared cancellable worker")
    jobs = declaration((src / "jobs.blood").read_text(), "pub fn serve_with")
    jobs = jobs.replace("pub fn serve_with", "fn phone_jobs").replace("bell: Option<ui_shell.bell.Bell>, ", "")
    jobs = jobs.replace("ui_shell.bell.ring(bell)", "app.phone.ring()")
else:
    jobs = declaration(entry, "fn phone_jobs")
    # A wait inside a scope wakes fifty times a second in a library: the app's own threads have none.
    for header in ("fn hand", "fn drive", "fn phone_jobs"):
        if re.search(r"\b(scope|fork)\b", declaration(entry, header)): raise SystemExit(f"{header} waits in a scope")
jobs = re.sub(r"needs .*? \{\n", "needs { app.device.Disk, std.tasks.Tasks } {\n", jobs, count=1)
beside = """fn beside(jobs: std.sync.Channel<(u64, Job)>, answers: std.sync.Channel<(u64, Answer)>, late: std.sync.Shared<std.sync.Mutex<app.patient.Late>>) needs { app.device.Disk, std.tasks.Tasks } {
""" + ("    phone_jobs(jobs, answers, late)\n}" if platform == "ios" else """    let d = app.patient.Desk.new()
    scope {
        let disk = fork { app.patient.serve(d, late) }
        phone_jobs(d, jobs, answers, late)
        d.close()
        std.tasks.Task.join_ok(move disk)
    }
    d.release()
}""")
parts = ["namespace app", beside, worker, declaration(entry, "layer Lanes"), jobs, declaration(entry, "fn let_go")]
(ws / "worker.blood").write_text("\n".join(parts) + """
pub enum Job { Read, End { id: u64 } }
pub enum Answer { Read { yes: bool }, End }
fn run(move job: Job) -> Answer needs { app.device.Disk } {
    match move job { .Read => .Read { yes: app.device.Disk.read("sample").is_some() }, .End { .. } => .End }
}
""")
PY
(cd "$project" && blood test)
