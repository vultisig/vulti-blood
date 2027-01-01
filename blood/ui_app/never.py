#!/usr/bin/env python3
"""A disk that never comes back, under the real program: what the locked app still has of its vault in memory, and what the next start says. Linux.

  never.py <vulti-ui> <folder walk.sh made>

A login's user name is changed and saved, and the system's rename of one of the save's files does not return (a library in the program, made here). Lock is
pressed over it. The vault must be gone some ten seconds later, with the rename still out, and the program must end when it is told to. Then a new start says
once that the last change may not be saved, and the half-made file is gone. Prints counts, never what lies in memory. Ends with 1 if any of it is not so.
Made after the Mac's report of 2026-12-28 (system-mac-12.md): there the vault stayed open for as long as the program ran."""
import os, shutil, signal, subprocess, sys, time
from pathlib import Path
here = Path(__file__).resolve().parent
argv, sys.argv = sys.argv, ["leftovers.py", sys.argv[1], sys.argv[2]]
g = {"__file__": str(here / "leftovers.py")}; src = (here / "leftovers.py").read_text(); exec(src[:src.index("VERBOSE =")], g); sys.argv = argv
app, OPEN = g["app"], g["OPEN"]; room = Path(g["room"].name)
(room / "hang.c").write_text("""#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static void hangs(const char *to) { const char *w = getenv("HANG_AT"), *f = getenv("HANG_WHILE"); int n = 0;
    while (to && w && f && strstr(to, w) && !access(f, F_OK)) { if (!n++) { char p[4096]; strcpy(p, f); strcat(p, ".reached"); close(open(p, O_CREAT | O_WRONLY, 0600)); } usleep(20000); } }
int rename(const char *a, const char *b) { static int (*real)(const char *, const char *); if (!real) real = dlsym(RTLD_NEXT, "rename"); hangs(b); return real(a, b); }
int renameat(int x, const char *a, int y, const char *b) { static int (*real)(int, const char *, int, const char *); if (!real) real = dlsym(RTLD_NEXT, "renameat"); hangs(b); return real(x, a, y, b); }
int renameat2(int x, const char *a, int y, const char *b, unsigned f) { static int (*real)(int, const char *, int, const char *, unsigned); if (!real) real = dlsym(RTLD_NEXT, "renameat2"); hangs(b); return real(x, a, y, b, f); }
""")
subprocess.run(["clang", "-shared", "-fPIC", "-O1", room / "hang.c", "-o", room / "hang.so", "-ldl"], check=True)
bad = 0
def wrong(why):
    global bad; bad = 1; print("  WRONG: " + why)
for n, where in enumerate(("roster.json", "main.log", "/slots/")):
    at = room / f"v{n}"; shutil.copytree(g["made"], at); flag = room / f"away{n}"; reached = Path(str(flag) + ".reached")
    (at / "s.txt").write_text(OPEN + "openentry\tamber.example\npress\tEdit\ntype\t#1\tbob\nhold\t3\nlockover\tSave\nstate\nhold\t8\nend\n")
    p = subprocess.Popen([app, "walk", at, at / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=dict(os.environ, VULTI_THREADS="1", LD_PRELOAD=str(room / "hang.so"), HANG_AT=where, HANG_WHILE=str(flag)))
    def held():
        end = time.time() + 90
        while not (at / "held").exists():
            if p.poll() is not None or time.time() > end: p.kill(); sys.exit(f"{where}: it did not get there\n" + p.stdout.read().decode(errors="replace")[-1500:])
            time.sleep(0.05)
        time.sleep(0.3); p.send_signal(signal.SIGSTOP); f = g["places"](p.pid); p.send_signal(signal.SIGCONT); (at / "held").unlink(); return f
    opened = held(); flag.touch(); began = time.time(); locked = held(); took = time.time() - began
    try: out = p.communicate(timeout=60)[0].decode(errors="replace"); ended = p.returncode
    except subprocess.TimeoutExpired: p.kill(); out = p.communicate()[0].decode(errors="replace"); ended = "never"
    half = [str(f.relative_to(at)) for f in at.rglob("*.blood-tmp-*")]
    k = "password"
    print(f"{where}: password {len(opened[k])} times while open, {len(locked[k])} locked, after {took:.0f} s; ended {ended}; half made: {len(half)}")
    if not reached.exists(): wrong("the save did not come as far as this file")
    if not opened[k]: wrong("the search does not find what is there")
    left = [x for x in locked if locked[x] and x not in ("username", "file name")]
    if left: wrong("still there: " + ", ".join(left))
    if ended not in (0, 6): wrong("the program does not end")
    if "Could not save the vault" not in out: wrong("the locked home does not say it"); print(out[-600:])
    # The save's own, and the empty one that the program leaves as it ends (`leave_trace`, jobs.blood), which says it also where a save had written nothing yet.
    full = [f for f in half if (at / f).stat().st_size]; empty = [f for f in half if f not in full]
    if len(full) != 1 or len(empty) != 1 or not empty[0].startswith("main/"): wrong(f"half made: {len(full)} with something in it and {len(empty)} empty, for one of each")
    flag.unlink(); time.sleep(6)
    for start in (1, 2):
        (at / "n.txt").write_text("sleep\t1\nstate\nend\n")
        said = subprocess.run([app, "walk", at, at / "n.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout.decode(errors="replace")
        if ("Your last change may not be saved" in said) != (start == 1): wrong(f"start {start}: " + ("nothing is said" if start == 1 else "it is said again")); print(said[-600:])
        if list(at.rglob("*.blood-tmp-*")): wrong(f"start {start}: the half-made file is still there")
    (at / "o.txt").write_text(OPEN + "end\n")
    g["well"](where + ", opened again", subprocess.run([app, "walk", at, at / "o.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout)
print("never: " + ("something is not as it should be" if bad else "nothing of the vault is left, it is told, and the vault opens again")); sys.exit(bad)
