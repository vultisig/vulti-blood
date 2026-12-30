#!/bin/sh
# idle-net.sh ASSEMBLED     how often the network's threads wake while nothing goes over them: road and libtailcat, as the app has them, in a static library
# that a C program calls, on Linux, ten seconds each: at rest; automatic sync on (host and guest); a code on the screen.
# MOST=5: fails if a thread wakes more often than that a second; without it, it only counts.
# Nothing outside is reached: the relay is a port of this computer where nobody listens, the local kind is the tests'. So it does not say what a relay
# that answers costs, and Bonjour here is Blood's own, with a thread that a phone does not have. ASSEMBLED: an iOS workspace (workspace.sh).
set -eu
from=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-idle-net.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir -p "$d/app" "$d/blood" "$d/pkg"; cp -R "$from/blood/." "$d/blood/"; cp -R "$from/pkg/." "$d/pkg/"
sed 's/"apple_glass", //; s/"shell\/ui_shell", "shell\/ui_keys", //; s/"blood\/pkg_zxing", //' "$from/workspace.blood" > "$d/workspace.blood"
cat > "$d/app/package.blood" <<'P'
Package {
    name: "app"
    caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler]
    deps: [
        Dep { name: "libtailcat", caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler], allow_ffi: true }
        Dep { name: "nearby", caps: [.Net] }
        Dep { name: "here", caps: [.Net, .Clock, .Random, .Stdio, .Env], allow_ffi: true }
        Dep { name: "road", caps: [.Net, .Fs, .Clock, .Random, .Env, .Stdio, .Scheduler], allow_ffi: true }
    ]
    ffi: Ffi { symbols: ["idle_*"] }
}
P
cat > "$d/app/main.blood" <<'B'
namespace app
const AREA: str = "{\"RegionID\":900,\"RegionCode\":\"test\",\"Nodes\":[{\"Name\":\"900a\",\"RegionID\":900,\"HostName\":\"127.0.0.1\",\"IPv4\":\"127.0.0.1\",\"IPv6\":\"none\",\"STUNPort\":-1,\"DERPPort\":9}]}"
@export("idle_open") pub fn idle_open() -> u64 {
    provide { std.Unsafe, std.sys.Host, std.os.Libc, std.sys.Threads.Live } { provide { libtailcat.Trust.System, here.Here, road.Bell.Pipe, road.second.None } {
        let o = road.Options { name: "idle", kind: "_vbuitest._tcp", port: 0, area: AREA, relay_only: false }
        match move (try road.Road.open_ringing(move o)) { .Ok(r) => match std.hot.try_box_new_shared<road.Road>(move r) { .Ok(at) => at, .Err(back) => { back.close(); 0 } }, .Err(_) => 0 }
    } }
}
@export("idle_do") pub fn idle_do(h: u64, what: u32) {
    provide { std.sys.Host } { std.hot.with_box_mut<road.Road, ()>(h, |mut r: road.Road| {
        r.auto(what == 1, what == 1, 1, false, [])
        if what == 2 { r.keep([("00ff", true)]) } else { r.keep([]) }
    }) }
}
@export("idle_close") pub fn idle_close(h: u64) {
    provide { std.sys.Host } { if move std.hot.try_box_lease<road.Road>(h, std.hot.box_key<road.Road>()) is .Claimed { value } { let (lease, r) = move value; r.close(); std.hot.box_retire_wipe(move lease) } }
}
B
cat > "$d/main.c" <<'C'
#include <dirent.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
uint64_t idle_open(void); void idle_do(uint64_t, uint32_t); void idle_close(uint64_t);
struct one { int id; char name[32]; long n; };
static int look(struct one *o) {
    DIR *t = opendir("/proc/self/task"); struct dirent *e; int k = 0;
    while ((e = readdir(t)) && k < 64) { int id = atoi(e->d_name); if (!id || id == getpid()) continue; char p[64], l[128]; snprintf(p, sizeof p, "/proc/self/task/%d/status", id); FILE *f = fopen(p, "r"); if (!f) continue;
        o[k].id = id; while (fgets(l, sizeof l, f)) { if (!strncmp(l, "Name:", 5)) sscanf(l + 5, "%31s", o[k].name); if (!strncmp(l, "voluntary", 9)) o[k].n = atol(l + 24); } fclose(f); k++; }
    closedir(t); return k;
}
int main(void) {
    double most = getenv("MOST") ? atof(getenv("MOST")) : 1e9; int bad = 0;
    const char *say[] = { "at rest", "automatic sync on", "a code on the screen" }; uint64_t h = idle_open(); if (!h) { puts("idle-net: not opened"); return 2; }
    for (int w = 0; w < 3; w++) { struct one a[64], b[64]; idle_do(h, (uint32_t)w); sleep(8); int n = look(a); sleep(10); int m = look(b); printf("%s\n", say[w]);
        for (int j = 0; j < m; j++) for (int i = 0; i < n; i++) if (a[i].id == b[j].id) { double k = (b[j].n - a[i].n) / 10.0; bad += k > most; printf("  %-16s %6.1f a second%s\n", b[j].name, k, k > most ? "  TOO OFTEN" : ""); } fflush(stdout); }
    idle_close(h); printf("closed; too often: %d\n", bad); return bad != 0;
}
C
(cd "$d" && blood build app --emit staticlib -o "$d/libidle.a" >"$d/log" 2>&1) || { grep -v "^ *|" "$d/log" | head -${N:-30}; exit 2; }
cc -O1 -o "$d/idle" "$d/main.c" "$d/libidle.a" -lm -lpthread -ldl 2> "$d/cc" || { head -20 "$d/cc"; exit 2; }
timeout 120 "$d/idle"
