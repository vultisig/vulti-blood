#!/usr/bin/env python3
"""The driver and the reading of the constant-time look (plugin.c).

  ct.py driver mac/blood-ffi/test.c OUT.c      test.c with the marks round its first call of each case, and none of its others: it still holds
                                               every answer against the Rust's, so what was looked at was right too. CT_OP: one function alone.
  ct.py read PROGRAM REPORT NM [ACCEPTED]      the report by function of the core. ACCEPTED: lines "function  why", or "function@N  why" for no more than N instructions of it; a function that differs and
                                               is not there ends this with 1."""
import bisect, collections, os, re, subprocess, sys
HELPERS = r"__aeabi_(?:u?ldivmod|u?idivmod|u?idiv|mem(?:cpy|clr|set|move)[48]?)|__u?divmoddi4"     # judged by who calls them, on 32 bits (calls.c)
if sys.argv[1] == "sites":                                                                             # ct.py sites OBJDUMP PROGRAM: where they are called from
    for l in subprocess.run([sys.argv[2], "-d", "--no-show-raw-insn", sys.argv[3]], capture_output=True, text=True).stdout.splitlines():
        m = re.match(rf"\s*([0-9a-f]+):\s+bl?x?\w*\s.*<(?:{HELPERS})>", l)
        if m: print(m[1])
    sys.exit()
if sys.argv[1] == "driver":
    s = open(sys.argv[2]).read()
    def put(was, now, times=1):
        global s
        if s.count(was) != times: sys.exit(f"ct: test.c has changed: {was!r} {s.count(was)} times")
        s = s.replace(was, now)
    put("static int run(void) {", """#include <sys/syscall.h>
#include <unistd.h>
extern char __executable_start[], _end[];
static uint64_t mixed(uint64_t h, uint64_t v) { h ^= v + 0x9e3779b97f4a7c15ull + (h << 6) + (h >> 2); return h; }
/* A JSON text's shape: all but the values of its digits, decimal and hex, which are where a share's numbers are. Also of a list of texts. */
static uint64_t shape(const uint8_t *p, size_t n) {
    uint64_t h = 0; int json = 0; for (size_t i = 0; i < n && i < 12; i++) json |= p[i] == '{';
    for (size_t i = 0; json && i < n; i++) h = mixed(h, (p[i] >= '0' && p[i] <= '9') || (p[i] >= 'a' && p[i] <= 'f') ? 'x' : p[i]);
    return h;
}
static const char *only; static int said[OPS], calls_[OPS]; static uint64_t born[256];      /* of what lengths the call was that made an object: how many phones a session allows */
static int run(void) {
    int here_; only = getenv("CT_OP");
    syscall(SYS_getpriority, 4300, __executable_start, _end, &here_);""")
    # The kind: the function, the length of everything in and out, whether the Rust refused it, and the lengths' first bytes' tag of the answer.
    put("int32_t got = FN[op].call(a, n, x, out, ROOM);", """int look = want > 0 && (!only || !strcmp(only, FN[op].name)) && ++calls_[op] > 6;    /* the first of a function find the allocator cold */
        uint64_t kind_ = mixed(mixed(op, want), want > 0 ? r.p[0] : 0);
        for (int i = 0; i < k; i++) kind_ = mixed(mixed(kind_, n[i]), shape(a[i], n[i]));
        kind_ = mixed(kind_, rl);
        { const uint8_t *q = r.p - 4 - rl - 4 - 8 * xs; for (int i = 0; i < xs; i++) { uint64_t v; memcpy(&v, q + 8 * i, 8); if (PLACE(v)) kind_ = mixed(kind_, born[v & 255]); } }
        { int32_t f_; int m_ = lists(op, r.p, want) ? 0 : made(r.p, want, &f_); if (f_ < 0) f_ += want; for (int i = 0; i < m_; i++) born[r.p[f_ + 8 * i]] = kind_; }
        memset(copy, 0, 1 << 16);
        if (look) { if (!said[op]++) fprintf(stderr, "op %d %s\\n", op, FN[op].name); syscall(SYS_getpriority, 4301, (long)((kind_ & 0xffffff) << 9 | (uint64_t)op)); }
        int32_t got = FN[op].call(a, n, x, out, ROOM);
        if (look) syscall(SYS_getpriority, 4302);
        /* cosign_unlock again, with the first case's challenge and list for every share: all that is public but the share's own is the same. The Rust
         * says nothing of this answer; it must be one, not a refusal. Its kind has the function's number 511. */
        if (!strcmp(FN[op].name, "cosign_unlock") && want > 0) {
            static const uint8_t *a0[SLICES]; static size_t n0[SLICES]; static int cross;
            if (!cross) for (int i = 0; i < k; i++) { uint8_t *c = malloc(n[i]); memcpy(c, a[i], n[i]); a0[i] = c; n0[i] = n[i]; }
            static uint8_t *other; if (!other) other = malloc(ROOM);
            given = random; given_len = rl;
            if (cross++ > 6) syscall(SYS_getpriority, 4301, 511L);
            int32_t g = FN[op].call(a0, n0, x, other, ROOM);
            if (cross > 7) syscall(SYS_getpriority, 4302);
            if (g < 2 || other[0]) { puts("cosign_unlock across shares: refused"); return 3; }
            given = random + rl; given_len = 0;
        }""")
    # The other calls of a case tell nothing new, and take the time of the first.
    put("if (want > 0 && turn >> 16 & 1 && strcmp", "if (0 && strcmp")
    put("for (size_t e = 0; want > 0 && e <", "for (size_t e = 0; 0 && e <")
    put("if (k && !once && n[w] > 0", "if (0 && k && !once && n[w] > 0")
    open(sys.argv[3], "w").write(s); sys.exit()
program, report, nm = sys.argv[2:5]
only = os.environ.get("CT_KIND"); base = None; syms = []
for l in subprocess.run([nm, "-n", program], capture_output=True, text=True).stdout.splitlines():
    f = l.split(maxsplit=2)
    if len(f) == 3:
        if f[2] == "__executable_start": base = int(f[0], 16)
        if f[1] in "tT" and not f[2].startswith("$"): syms.append((int(f[0], 16), f[2]))
if base is None: sys.exit("ct: no __executable_start")
# The linker's jumps to the C library have no name of their own: they would pass for whatever function stands last before them.
objdump = nm.replace("llvm-nm", "llvm-objdump"); readelf = nm.replace("llvm-nm", "llvm-readelf")
plt = next(((int(f[3], 16), int(f[5], 16)) for f in (re.sub(r"\[ *", "[", l).split() for l in subprocess.run([readelf, "-SW", program], capture_output=True, text=True).stdout.splitlines()) if len(f) > 5 and f[1] == ".plt"), (0, 0))
jumps = [re.sub(r"(@\S*)?( \+ \w+)?$", "", l.rstrip()).split()[-1] for l in subprocess.run([readelf, "-rW", program], capture_output=True, text=True).stdout.splitlines() if "JUMP_SLOT" in l]
head = 32      # both processors' first entry, which binds the others
at = [a for a, _ in syms]
def name(off):
    if plt[0] <= base + off < plt[0] + plt[1]: i = (base + off - plt[0] - head) // 16; return "jump to " + jumps[i] if 0 <= i < len(jumps) else "jump"
    i = bisect.bisect_right(at, base + off) - 1; s = syms[i][1] if i >= 0 else "?"
    s = re.sub(r"\$[0-9a-f]{16,}.*$", "", s); return s.removeprefix("blood$")
kinds, runs, other, third, found, late = 0, 0, 0, 0, collections.defaultdict(lambda: [set(), set(), set()]), ""
skip = False
for l in open(report):
    f = l.split()
    if f[0] == "kind" and only: skip = int(f[1], 16) & 511 != int(only)         # one function's kinds alone, by its number
    if skip: continue
    if f[0] == "kind" and int(f[1], 16) >> 62: third += int(f[5]); skip = True; continue
    if f[0] == "kind": k = f[1]; kinds += 1; runs += int(f[3]); other += int(f[5]); alone = int(f[3]) == 1
    elif f[0] == "not": late = l.strip()
    else: found[name(int(f[1], 16))][f[0] == "place"].add(int(f[1], 16)); found[name(int(f[1], 16))][2].add(k)
print(f"{runs} calls of {kinds} kinds, {other} of them not as the first of their kind, {third} as neither of its first two{'; ' + late if late else ''}")
# A helper's callers in the place of the helper: those from which it was called unequally often; and every caller of a division.
called = os.environ.get("CT_CALLS")
if called:
    for h in [h for h in found if re.fullmatch(HELPERS, h)]: del found[h]
    to = {}
    for l in subprocess.run([objdump, "-d", "--no-show-raw-insn", program], capture_output=True, text=True).stdout.splitlines():
        m = re.match(rf"\s*([0-9a-f]+):\s+bl?x?\w*\s.*<({HELPERS})>", l)
        if m: to[int(m[1], 16) - base] = m[2]
    for l in open(called):
        f = l.split()
        if f[:1] not in (["varies"], ["site"]) or f[3] != only: continue
        h = to[int(f[1], 16)]
        if (f[0] == "varies" or "div" in h) and not re.fullmatch(HELPERS, name(int(f[1], 16))): found[f"{h} from {name(int(f[1], 16))}"][0].add(int(f[1], 16))
ok = {l.split("  ", 1)[0]: l.split("  ", 1)[1].strip() for l in open(sys.argv[5]) if l.strip() and not l.startswith("#")} if len(sys.argv) > 5 else {}
bad = 0
for n, (c, p, ks) in sorted(found.items(), key=lambda x: -len(x[1][0]) - len(x[1][1])):
    why = next((w for a, w in ok.items() if re.fullmatch(a.split('@')[0], n) and len(c) + len(p) <= int((a + '@999999').split('@')[1])), None); bad += why is None
    print(f"{'  ' if why else '? '}{n}: {len(c)} instructions run another number of times, {len(p)} at other addresses{'  [' + why + ']' if why else ''}")
if os.environ.get("CT_TWO"): sys.exit(third > 0)          # two ways to go are known; a third is not
sys.exit((bool(ok) or sys.argv[5:] == ["/dev/null"]) and bad > 0)
