#!/usr/bin/env python3
"""Searches the app's memory after EACH step of a walk, not only after Lock, for the secrets the walk itself put in. Linux.
  steps.py [-v] <vulti-ui, built with --symbols> <folder walk.sh made>      from a checkout with walk.patch applied
Three counts for each step and secret:
  places   in the whole process. An open vault has some; what counts is that a page left behind leaves none: each page is gone through twice, and the list
           after the second time may hold no more than after the first. After Lock: none.
  freed    places in the program that first gave back, in this step, a block with the secret still in it (freed.c). A copy that nobody wipes shows there, whatever lies over it later. None is right.
  inline   places where a secret of up to 23 bytes lay in a value itself, on the stack (inline.c). Such a one now and then stays in memory after Lock, about once in
           40 runs, which the first two then miss. None but the walk's own reading of the screen, which is there to be seen: it shows that somebody looked.
The secrets come from files (`typefile`), so that neither the script nor the walk's log has one. -v: every step. Ends with 1 if either count is wrong."""
import bisect, concurrent.futures, os, re, shutil, subprocess, sys, tempfile, time, json
from pathlib import Path
loud = "-v" in sys.argv; app, base = (Path(a).resolve() for a in [a for a in sys.argv[1:] if a != "-v"][:2])
here = Path(__file__).absolute().parent.parent; room = Path(tempfile.mkdtemp(prefix="steps")); so = room / "freed.so"
subprocess.run([shutil.which("clang-23") or "clang", "-std=c2x", "-O2", "-fno-omit-frame-pointer", "-shared", "-fPIC", here / "freed.c", "-o", so, "-ldl"], check=True)
flat = room / "inline.so"; subprocess.run([shutil.which("clang-23") or "clang", "-std=c2x", "-O2", "-fno-omit-frame-pointer", "-shared", "-fPIC", here / "inline.c", "-o", flat, "-ldl"], check=True)
g = {}; src = (here.parent / "ui_app/leftovers.py").read_text(); argv, sys.argv = sys.argv, ["leftovers.py", str(app), str(base)]
exec(src[:src.index("VERBOSE =")], g); sys.argv = argv
F = g["FIND"]
WORDS = {k: F[k] for k in ("password", "notes", "card number", "key", "key's passphrase", "one-time code's secret", "browser's password", "browser's setup key")}
WORDS |= {"new password": "Next-3? copper " + "kettle", "new card number": "55555555" + "55554444", "wifi password": "tin roof " + "rain 882"}
raw = lambda w: w if isinstance(w, bytes) else w.encode()
# As a QR code has it before it is drawn: half a byte on (qr.blood, `encode`).
shifted = raw(WORDS["wifi password"]); WORDS["wifi password in its code"] = bytes((a & 15) << 4 | b >> 4 for a, b in zip(shifted, shifted[1:]))
FILES = {"pw": "new password", "card": "new card number", "wifi": "wifi password", "oldcard": "card number", "oldpw": "password"}
card = lambda f: ["press\tTest Bank Visa •• %s" % ("1111" if f == "card" else "4444"), "press\tReveal", "read", "press\tEdit", f"typefile\t#2\t{f}", "press\tSave", "nav\tback"]
login = lambda f: ["openentry\tamber.example", "press\tReveal", "read", "press\tEdit", f"typefile\t#2\t{f}", "press\tSave", "nav\tback"]
wifi = ["press\tHome net", "press\tReveal", "read", "press\tShow QR", "read", "press\tDone", "nav\tback"]
# (name of a page that is left by its last step, its steps); a name that comes twice is compared.
WALK = [("", g["OPEN"].strip().split("\n")),
    ("", ["nav\titem:wifi", "tree", "type\t#0\tHome net", "typefile\t#1\twifi", "press\tSave", "nav\tback"])]
for _ in range(2):
    WALK += [("the login", ["openentry\tamber.example", "press\tReveal", "read", "press\tCopy password", "press\tEdit", "read", "press\tCancel", "nav\tback"]),
        ("the key", ["press\tServer", "press\tReveal", "read", "press\tEdit", "press\tReveal to edit", "read", "press\tCancel", "nav\tback"]), ("the join code", wifi)]
for _ in range(2): WALK += [("a card saved, new", card("card")), ("a card saved, old", card("oldcard"))]
WALK += [("", login("pw")), ("", login("oldpw"))]  # not compared: a login keeps its past passwords
for _ in range(2): WALK += [("the browser", ["browser\tquery.json", "browser\tfind.json"])]
# While it is open: what the browser sends is then in the vault, which shows that the search finds it.
WALK += [("", ["browser\tcode.json", "browser\tedit.json"])]
WALK += [("locked", ["lock"]), ("locked", ["browser\tquery.json"]), ("locked", ["browser\tfind.json"]), ("locked", ["browser\tcode.json"]), ("locked", ["browser\tsave.json"]), ("locked", ["browser\tedit.json"])]
STEPS = [s for _, a in WALK for s in a]; ENDS = {}; n = 0
for name, a in WALK:
    n += len(a)
    if name: ENDS[n - 1] = name

def run(tag, each, env={}):
    """The walk; `each(process, step)` while it waits after each step."""
    d = room / tag; shutil.copytree(g["made"], d); (d / "held").unlink(missing_ok=True)
    for f, k in FILES.items(): (d / f).write_text(WORDS[k])
    for k, a in g["ASKS"].items(): (d / f"{k}.json").write_text(json.dumps(a))
    (d / "s.txt").write_text("\n".join(STEPS) + "\n")
    p = subprocess.Popen([app, "walk", d, d / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=dict(os.environ, VULTI_STOPS="1", **env))
    end = time.time() + 300; out = []
    for i in range(len(STEPS)):
        while not (d / "held").exists() and p.poll() is None and time.time() < end: time.sleep(0.002)
        if not (d / "held").exists(): break
        out.append(each(p, i)); (d / "held").unlink()
    said = p.communicate()[0].decode(errors="replace")
    bad = [l for l in said.splitlines() if l.startswith("FAIL")]
    if bad or len(out) < len(STEPS): sys.exit(f"{tag}: did not go as written: " + "; ".join(bad) + ("" if bad else said[-800:]))
    shutil.rmtree(d); return out

NEAR = []
def look(p, i):
    c = dict.fromkeys(WORDS, 0)
    with open(f"/proc/{p.pid}/mem", "rb", 0) as mem:
        for line in open(f"/proc/{p.pid}/maps"):
            m = re.match(r"([0-9a-f]+)-([0-9a-f]+) (r\S+) \S+ \S+ \S+\s*(.*)", line)
            if not m or "[v" in m[4] or "w" not in m[3]: continue
            a = int(m[1], 16)
            try: mem.seek(a); b = mem.read(int(m[2], 16) - a)
            except OSError: continue
            for k, w in WORDS.items():
                c[k] += b.count(raw(w))
                # A copy that is left after Lock: what lies around it names the record it was in. These are test values.
                if ENDS.get(i) == "locked" and (o := b.find(raw(w))) >= 0: NEAR.append(f"{i} {k}, {m[4] or 'no name'} +{o:x}: {b[max(0, o - 64):o].hex(' ', 4)} | {len(w)} | {b[o + len(raw(w)):][:64].hex(' ', 4)}")
    return c

def freed(k):
    out = room / ("freed-" + re.sub(r"\W", "_", k)); word = "".join("%02x" % (b ^ 0x5A) for b in raw(WORDS[k]))
    lines = lambda: out.read_text().count("\n") if out.exists() else 0
    at = run("run-" + out.name, lambda p, i: lines(), dict(FREED_PIECE="12", FREED_ONLY=app.name, FREED_TO=str(out), FREED_WORD=word, LD_PRELOAD=str(so)))
    if not Path(f"{out}.watched").exists(): sys.exit(f"{k}: nobody looked")
    places = subprocess.run([sys.executable, here / "freed.py", out], capture_output=True, text=True).stdout
    calls = [" < ".join(re.sub(r"_[0-9a-f]{12,}$|^vulti_app_", "", l.strip()) for l in p.split("\n")[1:5]) for p in re.split(r"(?m)^UTF-", places)[1:]]
    return at, calls

def inline(k):
    out = room / ("inline-" + re.sub(r"\W", "_", k)); word = "".join("%02x" % (b ^ 0x5A) for b in raw(WORDS[k]))
    lines = lambda: out.read_text().splitlines() if out.exists() else []
    at = run("run-" + out.name, lambda p, i: len(lines()), dict(INLINE_TO=str(out), INLINE_WORD=word, LD_PRELOAD=str(flat)))
    names = sorted((int(p[0], 16), p[2]) for p in (l.split(" ", 2) for l in subprocess.run(["nm", "--defined-only", app], capture_output=True, text=True).stdout.splitlines()) if len(p) == 3 and p[1] in "tTwW")
    starts = [a for a, _ in names]; found = {}
    for n, l in enumerate(lines()):
        f = [names[bisect.bisect_right(starts, int(a, 16) - 1) - 1][1] for a in l.split()]
        f = [re.sub(r"_[0-9a-f]{10,}$", "", x.split("$")[1] if "$" in x else x).replace("vulti_app_", "") for x in f]
        f = [x for x in f if not x.startswith(("std.", "__blood", "vault.text.own"))]
        found.setdefault(" < ".join(f[:5]), next((i for i, a in enumerate(at) if n < a), len(at)))
    return {f: i for f, i in found.items() if not f.startswith("app.walk.Walk.")}, len(found)

wrong = 0
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    first = pool.submit(run, "places", look); gone = {k: pool.submit(freed, k) for k in WORDS}
    flats = {k: pool.submit(inline, k) for k in WORDS if len(raw(WORDS[k])) <= 23 and isinstance(WORDS[k], str)}
    there = first.result(); flats = {k: v.result() for k, v in flats.items()}; gone = {k: v.result() for k, v in gone.items()}
blind = [k for k in WORDS if isinstance(WORDS[k], str) and not any(c[k] for c in there)]
if blind: sys.exit("the search does not find what is there: " + ", ".join(blind))
first = {}
for i, s in enumerate(STEPS):
    say = lambda c: ", ".join(f"{k} {v}" for k, v in c.items() if v)
    new = {k: at[i] - (at[i - 1] if i else 0) for k, (at, _) in gone.items()}
    text = s.replace("\t", " "); known = "" if not say(new) else f"  FREED: {say(new)}"
    if loud: print(f"{i:3} {text}: {say(there[i]) or 'none'}{known}")
    elif known: print(f"{i:3} {text}:{known}")
    if i not in ENDS: continue
    name = ENDS[i]
    if name == "locked": more = {k: v for k, v in there[i].items() if v}
    elif name in first: more = {k: v - first[name][k] for k, v in there[i].items() if v > first[name][k]}
    else: first[name] = there[i]; more = {}
    if more: wrong += 1; print(f"{i:3} {name}, left after `{text}`: {say(more)}" + ("" if name == "locked" else " more than the first time"))
total = sum(at[-1] for at, _ in gone.values())
for k, (at, _) in flats.items():
    if at: print(f"{k}: inline on the stack in {len(at)} places"); [print(f"    {STEPS[i][:30]!r}: {f}") for f, i in list(at.items())[:12]]
if not any(n for _, n in flats.values()): sys.exit("nobody looked at the stack")
total += sum(len(at) for at, _ in flats.values())
for l in NEAR[:12]: print("    " + l)
for k, (at, calls) in gone.items():
    if at[-1]: print(f"{k}: freed as it was in {at[-1]} places"); [print("    " + c) for c in calls[:12]]
print(f"{len(STEPS)} steps, {len(WORDS)} secrets: {total} places that free one as it is or have it inline, {wrong} pages that leave more")
shutil.rmtree(room); sys.exit(1 if total or wrong else 0)
