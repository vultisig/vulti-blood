"""The running Linux app killed (SIGKILL) in the middle of a save, by a library that ends it at a chosen step: before a rename, a sync or a delete, or in the middle of a write: after each the vault opens, every login that was there is there, and the one that
was being saved is whole, as it was or as it was to be.
  /usr/bin/python3.12 killed.py INSTALLED VAULT [x11|wayland] [rounds]     VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network. [rounds]: how many of the steps
  --torn: cuts a file of the vault short after each kill, to show that this check can fail  --part=0/3: each third of the steps, for three at once"""
import os, sys
FLAGS = [a for a in sys.argv if a.startswith("--")]; sys.argv = [a for a in sys.argv if a not in FLAGS]; PART, PARTS = next((tuple(map(int, f[7:].split("/"))) for f in FLAGS if f.startswith("--part=")), (0, 1)); ROUNDS = int(sys.argv.pop(4)) if len(sys.argv) > 4 else 24
from daily import *
import daily, random
random.seed(4)
KILLS = r"""#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/uio.h>
#include <unistd.h>
/* Once KILL_ON is there, each call that changes a file under KILL_IN is counted into KILL_LOG, and the process dies at the one whose number KILL_ON has in it:
   before the call, or for a write after half of its bytes. */
static atomic_int count;
static int step(const char *what, const char *path) {
    const char *in = getenv("KILL_IN"), *on = getenv("KILL_ON"), *log = getenv("KILL_LOG"); if (!in || !on || !path || strncmp(path, in, strlen(in))) return 0;
    int f = open(on, O_RDONLY | O_CLOEXEC); if (f < 0) return 0;
    static _Atomic ino_t last; struct stat s; if (!fstat(f, &s) && atomic_exchange(&last, s.st_ino) != s.st_ino) count = 0;   /* another save */
    char b[16] = {0}; (void)!read(f, b, 15); close(f); int at = atoi(b), n = atomic_fetch_add(&count, 1) + 1;
    int l = open(log, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0600); dprintf(l, "%d %s %s\n", n, what, path + strlen(in)); close(l); return n == at;
}
static int fd(const char *what, int f) { char l[40], p[4096]; snprintf(l, 40, "/proc/self/fd/%d", f); ssize_t n = readlink(l, p, 4095); if (n < 0) return 0; p[n] = 0; return step(what, p); }
static void dies(void) { kill(getpid(), SIGKILL); for (;;) pause(); }
static int at(const char *what, int d, const char *path) { char l[40], p[8192]; if (!path) return 0; if (path[0] == '/' || d == AT_FDCWD) return step(what, path); snprintf(l, 40, "/proc/self/fd/%d", d); ssize_t n = readlink(l, p, 4095); if (n < 0) return 0; snprintf(p + n, 4096, "/%s", path); return step(what, p); }
#define REAL(r, name, ...) static r (*real)(__VA_ARGS__); if (!real) real = dlsym(RTLD_NEXT, name)
int rename(const char *a, const char *b) { REAL(int, "rename", const char *, const char *); if (at("rename", AT_FDCWD, b)) dies(); return real(a, b); }
int renameat(int x, const char *a, int y, const char *b) { REAL(int, "renameat", int, const char *, int, const char *); if (at("rename", y, b)) dies(); return real(x, a, y, b); }
int renameat2(int x, const char *a, int y, const char *b, unsigned f) { REAL(int, "renameat2", int, const char *, int, const char *, unsigned); if (at("rename", y, b)) dies(); return real(x, a, y, b, f); }
int unlink(const char *a) { REAL(int, "unlink", const char *); if (at("unlink", AT_FDCWD, a)) dies(); return real(a); }
int unlinkat(int d, const char *a, int f) { REAL(int, "unlinkat", int, const char *, int); if (at("unlink", d, a)) dies(); return real(d, a, f); }
int fsync(int f) { REAL(int, "fsync", int); if (fd("fsync", f)) dies(); return real(f); }
int fdatasync(int f) { REAL(int, "fdatasync", int); if (fd("fsync", f)) dies(); return real(f); }
int ftruncate(int f, off_t n) { REAL(int, "ftruncate", int, off_t); if (fd("truncate", f)) dies(); return real(f, n); }
int ftruncate64(int f, off64_t n) { REAL(int, "ftruncate64", int, off64_t); if (fd("truncate", f)) dies(); return real(f, n); }
ssize_t write(int f, const void *b, size_t n) { REAL(ssize_t, "write", int, const void *, size_t); if (fd("write", f)) { real(f, b, n / 2); dies(); } return real(f, b, n); }
ssize_t pwrite(int f, const void *b, size_t n, off_t o) { REAL(ssize_t, "pwrite", int, const void *, size_t, off_t); if (fd("write", f)) { real(f, b, n / 2, o); dies(); } return real(f, b, n, o); }
ssize_t pwrite64(int f, const void *b, size_t n, off64_t o) { REAL(ssize_t, "pwrite64", int, const void *, size_t, off64_t); if (fd("write", f)) { real(f, b, n / 2, o); dies(); } return real(f, b, n, o); }
ssize_t writev(int f, const struct iovec *v, int n) { REAL(ssize_t, "writev", int, const struct iovec *, int); if (fd("write", f)) { real(f, v, n / 2); dies(); } return real(f, v, n); }
"""
import subprocess
open(W + "/k.c", "w").write(KILLS); subprocess.run(["cc", "-shared", "-fPIC", "-O1", "-o", W + "/k.so", W + "/k.c", "-ldl"], check=True); ON, LOG = W + "/kill-on", W + "/kill-log"
d.env.update(KILL_IN=W + "/made/data/", KILL_ON=ON, KILL_LOG=LOG)
def start():
    global a; a = d.start("unshare", "--net", desk_python, "-Ic", LO_UP, "env", "LD_PRELOAD=" + W + "/k.so", APP); told = False; d.wait(lambda: d.there("Unlock", None, 0) or d.there("OK", None, 0), "the window", 25)
    end = time.time() + 2.5   # The notice may come a moment after the home.
    while time.time() < end:
        if d.there("OK", None, .1): told = "Your last change may not be saved. Check it." in names(); d.tap("OK"); time.sleep(.5); break
    d.there("Unlock", None, 25); time.sleep(.3); return told
from desk import LO_UP, PYTHON as desk_python
def steps(): return [l.split(" ", 2) for l in open(LOG).read().splitlines()] if os.path.exists(LOG) else []
def files(): return [os.path.join(p, f) for p, _, fs in os.walk(W + "/made/data") for f in fs]
def password(site): d.tap(row(site)); d.tap("Copy password"); time.sleep(.35); return d.pasted()
SITES = ("www.birch.example", "www.cedar.example"); KEEP = {"amber.example": "Test-1!amber lamp", "birch.example": "Birch pass 5!"}
start(); unlock(); login(SITES[0], "bob", KEEP["birch.example"]); home(); login(SITES[1], "cy", "cedar 0"); home(); lock(); unlock()
def edit(to, n):
    """Saves another password of cedar's; the program dies at the save's step `n`, 0: at none. The steps that it came to."""
    d.tap(row("cedar.example")); d.tap("Edit"); fill("Password", to); d.there("Save"); time.sleep(.3)
    if os.path.exists(LOG): os.remove(LOG)
    keep = open(ON + ("a" if os.path.exists(ON + "b") else "b"), "w"); keep.write(str(n)); keep.close(); [os.remove(p) for p in (ON + "a", ON + "b") if p != keep.name and os.path.exists(p)]; os.link(keep.name, ON); d.tap("Save"); end = time.time() + 12
    if n:
        while a.poll() is None and time.time() < end: time.sleep(.02)
    else: time.sleep(4)
    os.remove(ON); return steps()
all_ = edit("cedar 0b", 0); print(f"      a save here is {len(all_)} steps:", ", ".join(f"{k} {sum(x[1] == k for x in all_)}" for k in ("write", "fsync", "rename", "truncate", "unlink"))); home(); was = "cedar 0b"; old = new = tells = 0
# Each rename and what stands right after it, and the rest spread over what is left of the rounds.
first = [int(x[0]) for x in all_ if x[1] in ("rename", "unlink", "truncate")]; more = [i for i in range(1, len(all_) + 1) if i not in first]; random.shuffle(more); at_ = sorted((first + more)[:ROUNDS])[PART::PARTS]
for i, n in enumerate(at_):
    to = f"cedar {i + 1} {'x' * (i % 5)}"; got_to = edit(to, n)
    if a.poll() is None: print(f"      step {n}: this save had only {len(got_to)}"); home(); was = to; continue
    if "--torn" in FLAGS:
        for p in files():
            if "/slots/" in p: os.truncate(p, os.path.getsize(p) // 2)
    fault = None; told = False
    try:
        told = start(); tells += told; unlock(); said = [x for x in names() if "could not" in x or "ended" in x or "not saved" in x.lower() or "damaged" in x or "save" in x.lower()]
        for b in ("OK", "Done"):
            if said and d.there(b, None, .5): d.tap(b)
        got = password("cedar.example"); home(); rest = {s: password(s) for s in KEEP if not home()}; home()
    except Exception as e: fault = repr(e)[:200]; got, rest, said = None, {}, names()
    good = got in (was, to) and rest == KEEP; ok("M", f"killed at step {n}, {' '.join(got_to[-1][1:])}: {'the new one' if got == to else 'the old one'}{', and it says so' if told else ''}", good, (fault, got in (was, to), {k: v == KEEP.get(k) for k, v in rest.items()}, said))
    if said: print("      it said:", said)
    if not good: break
    new += got == to; old += got == was; was = got
left = [os.path.relpath(p, W) for p in files() if ".tmp" in p or p.endswith((".new", ".part"))]; ok("M", "no half of a save lies about after it", not left, left)
print(f"      {old} times the old password, {new} times the new one; {tells} times it said that a save was not finished"); ok("M", "both sides of a save were met", old and new, (old, new))
a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(daily.bad > 0)
