#!/bin/sh
# idle.sh [entry.blood]     do the app's job threads sleep while there is nothing to do? The entry's own `hand` and what it starts, as a static library that a
# C program calls, on Linux: one job is answered, then for ten seconds nothing is asked, and each thread's wakings are counted. More than 20 a thread
# fails (a wait that looks for a cancel has 500). Jobs, disk and keys are stand-ins; the threads, channels and waits are the app's. Then the end: all
# threads leave. It says nothing of iOS's own waits, of the picture queue, or of the network's threads: a phone does (reports/ios/idle.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); entry=${1:-$here/../entry.blood}; root=$here/../../..
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-idle.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/app"
python3 - "$entry" "$root/blood/ui_app" "$d/app" <<'P'
import re, sys
from pathlib import Path
entry, app, to = Path(sys.argv[1]).read_text(), Path(sys.argv[2]), Path(sys.argv[3])
def one(s, head, must=True):
    m = re.search("^" + re.escape(head) + r"(?:[^\n]*\}\n|.*?^\}\n)", s, re.S | re.M)
    if not m and must: sys.exit(f"idle: no {head}")
    return m[0] if m else ""
jobs = (app / "jobs.blood").read_text(); device = (app / "core/device.blood").read_text()
NEEDS = "needs { std.sys.Threads, std.tasks.Tasks }"
def bare(s, needs=NEEDS):   # the app's services stand aside
    s = re.sub(r"needs \{[^}]*\}", needs, s, count=1)
    s = re.sub(r"provide \{ key_shares\.System,[^\n]*\} \{\n", "provide { Stand } {\n", s)
    return re.sub(r"provide \{ ui_shell\.times[^{}]*\} \{", "provide { Stand } {", s).replace("ui_shell.bell.ring(bell)", "")
new = "fn phone_jobs(" in entry
parts = ["namespace app\n", one(entry, "struct Hand {"), one(entry, "fn let_go(")]
parts += [bare(one(entry, "fn hand("))]
if new: parts += [one(entry, "struct Drive {"), bare(one(entry, "fn drive(")), one(entry, "fn driven("), one(entry, "fn drop_desk("), bare(one(entry, "fn phone_jobs("), "needs { app.device.Disk }")]
else: parts += [bare(one(jobs, "pub fn serve_with("), "needs { app.device.Disk, std.tasks.Tasks }")]
s = "\n".join(parts).replace("ui_shell.bell.Bell", "u64").replace("app.places.Mount", "u64").replace("app.device.Soft", "u64")
print("idle: the disk has", "a thread" if new else "a task in a scope")
(to / "worker.blood").write_text(s + """
pub enum Job { Read, End { id: u64 } }
pub enum Answer { Read { yes: bool }, End }
fn run(move job: Job) -> Answer needs { app.device.Disk } { match move job { .Read => .Read { yes: app.device.Disk.read("sample").is_some() }, .End { .. } => .End } }
layer Stand: app.device.Disk {
    fn read(_name: str) -> Option<Vec<u8>> { .Some([1]) }
    fn checked_read(_name: str) -> Option<Option<Vec<u8>>> { .None }
    fn checked_remove(_name: str) -> Option<bool> { .None }
    fn write(_name: str, _bytes: [u8]) -> bool { false }
    fn remove(_name: str) {}
    fn names(_folder: str) -> Vec<str> { [] }
    fn checked_names(_folder: str) -> Option<Vec<str>> { .Some([]) }
    fn changed(_name: str) -> u64 { 0 }
}
struct All { jobs: std.sync.Shared<std.sync.Channel<(u64, Job)>>, answers: std.sync.Shared<std.sync.Channel<(u64, Answer)>>, threads: Vec<std.sys.Thread<()>> }
fn ended(move a: All) { let All { jobs, answers, threads } = move a; Vec.drain_with(move threads) { move t => std.sys.Thread.join(move t) }; let_go(move jobs, move answers) }
@export("idle_start") pub fn idle_start() -> u64 {
    provide { std.sys.Threads.Live, std.tasks.PoolTasks } {
        let jobs = std.sync.Shared.new<std.sync.Channel<(u64, Job)>>(std.sync.Channel.new<(u64, Job)>(0))
        let answers = std.sync.Shared.new<std.sync.Channel<(u64, Answer)>>(std.sync.Channel.new<(u64, Answer)>(0))
        let threads = Vec.new_linear<std.sys.Thread<()>>()
        for _ in 0..THREADS {
            match move std.sys.Thread.spawn(Hand { routes: std.sync.Shared.new_mutex<u64>(0), late: app.patient.late(), keys: std.sync.Shared.new_mutex<u64>(0), jobs: jobs.share(), answers: answers.share(), bell: .None }, std.sys.Thread.Options {}, { move a => hand(move a) }) {
                .Ok(t) => threads.push_linear(move t)
                .Err(bad) => { let std.sys.Thread.SpawnError { arg, .. } = move bad; let Hand { routes, keys, late, jobs, answers, .. } = move arg; std.sync.Shared.release_mutex<u64>(move routes); std.sync.Shared.release_mutex<app.patient.Late>(move late); std.sync.Shared.release_mutex<u64>(move keys); let_go(move jobs, move answers) }
            }
        }
        match std.hot.try_box_new_shared<All>(All { jobs: move jobs, answers: move answers, threads: move threads }) { .Ok(at) => at, .Err(back) => { ended(move back); 0 } }
    }
}
/// A job for each thread, and their answers. False: not all came.
@export("idle_ask") pub fn idle_ask(h: u64) -> bool {
    std.hot.with_box_mut<All, bool>(h, |mut a: All| -> bool {
        a.jobs.with({ c => for i in 0..THREADS { let _ = c.try_send((i + 1, .Read)) } })
        a.answers.with({ c =>
            let n: u64 = 0
            for _ in 0..THREADS { if move c.recv_timeout(5000000000) is .Ok((_, .Read { yes })) { if yes { n += 1 } } }
            n == THREADS
        })
    })
}
@export("idle_stop") pub fn idle_stop(h: u64) {
    std.hot.with_box_mut<All, ()>(h, |mut a: All| { a.jobs.with({ c => std.sync.Channel.close(c) }) })
    if move std.hot.try_box_lease<All>(h, std.hot.box_key<All>()) is .Claimed { value } { let (lease, a) = move value; ended(move a); std.hot.box_retire_wipe(move lease) }
}
const THREADS: u64 = 2
""")
(to / "patient.blood").write_text((app / "core/patient.blood").read_text())
(to / "device.blood").write_text("namespace app.device\npub enum Given { Nothing }\npub enum VaultAction { Nothing }\npub struct VaultInfo {}\npub struct Kept {}\n" + one(device, "pub service Disk"))
(to / "accounts.blood").write_text("namespace app.accounts\npub enum Ask { Nothing }\npub enum Told { Nothing }\n")
(to / "package.blood").write_text('Package { name: "app", caps: [.Scheduler], ffi: Ffi { symbols: ["idle_*"] } }\n')
P
cat > "$d/main.c" <<'C'
#include <dirent.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
uint64_t idle_start(void); bool idle_ask(uint64_t); void idle_stop(uint64_t);
static struct { int id; long n; } was[64]; static int had;
static long wakings(int id) { char p[64], l[128]; long n = -1; snprintf(p, sizeof p, "/proc/self/task/%d/status", id); FILE *f = fopen(p, "r"); while (f && fgets(l, sizeof l, f)) if (!strncmp(l, "voluntary", 9)) n = atol(l + 24); if (f) fclose(f); return n; }
static int each(int say) {
    DIR *t = opendir("/proc/self/task"); struct dirent *e; int n = 0, bad = 0;
    while ((e = readdir(t))) { int id = atoi(e->d_name); if (!id || id == getpid()) continue; n++;
        if (!say) { was[had].id = id; was[had++].n = wakings(id); }
        else for (int i = 0; i < had; i++) if (was[i].id == id) { long k = wakings(id) - was[i].n; printf("idle: thread %d woke %ld times\n", i + 1, k); if (k > 20) bad = 1; } }
    closedir(t); return say ? bad : n;
}
int main(void) {
    uint64_t h = idle_start(); if (!idle_ask(h)) { puts("idle: no answer"); return 2; }
    sleep(1); int n = each(0); sleep(10); int bad = each(1);
    if (!idle_ask(h)) { puts("idle: no answer after the rest"); return 2; }
    idle_stop(h); printf("idle: %d threads, %s\n", n, bad ? "NOT asleep" : "asleep"); return bad;
}
C
echo 'Workspace { members: ["app"] }' > "$d/workspace.blood"
(cd "$d" && blood build app --emit staticlib -o "$d/libidle.a" >"$d/log" 2>&1) || { tail -30 "$d/log"; exit 2; }
cc -O1 -o "$d/idle" "$d/main.c" "$d/libidle.a" -lm -lpthread -ldl && timeout 60 "$d/idle"
