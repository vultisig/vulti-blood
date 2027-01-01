#!/usr/bin/env python3
"""What the iPhone's setup with a watch (screens/d_watch_setup.blood) has in memory on each of its pages, and after Lock on each. Linux, as root or the
program's own user.

  leftovers_watch.py ASSEMBLED [way ...]      ASSEMBLED: a workspace of workspace.sh. VERBOSE=1: where in memory

The app, its core and a watch in memory go through the setup in a process of its own (tests/d_watch_left_tests.blood), which stops on each page; its
whole writable memory is read from here and every place counted of: the passphrase, the code's text, the picture's key, and both secret numbers of shares 1, 4
and 5 (the phone's, the code's and the spare's), as they are, as the core keeps them, in base64 and in hex. The secrets are other ones in each run. Prints counts, never what lies there.
Exit 1: something is there after Lock. The search has to find each of them on the page where it must be, or it says nothing."""
import base64, os, re, secrets, signal, string, subprocess, sys, tempfile, time
from pathlib import Path
at = Path(sys.argv[1])
WAYS = {"form": "Cancel on the form", "code": "Cancel at the code", "watch": "Lock while the watch is waited for", "spare page": "Lock on Make a spare key", "spare shown": "Lock with the spare on the screen", "spare": "a spare is made; Lock on the backup's page",
        "no spare": "no spare; Lock on the backup's page", "list": "no spare, no backup; Lock on the list"}
NAME = 'app.d_watch_tests.left over: one run of the setup, for leftovers_watch.py; without VULTI_LEFT it does nothing'
# Where each of them has to be found at least once.
MUST = {"the passphrase": "the passphrase typed", "the code's text": "the code shown", "the picture's key": "the watch has joined", "share 1": "the watch has joined", "share 4": "the watch has joined", "share 5": None}


def forms(b):
    out = [b, b.hex().encode(), b.hex().upper().encode()]
    for s in range(3):
        p = b[s:]; p = p[:len(p) // 3 * 3]
        if len(p) >= 12: out.append(base64.b64encode(p))
    return out


# The order of P-384: the core keeps the first number of a share times 2^384 modulo it, and the second as it is, both in words with the lowest first.
N384 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973


def share_forms(b):
    one, two = b[:48], b[48:80]
    if len(b) != 80 or not any(two): sys.exit("leftovers: a share is not as expected")
    kept = (int.from_bytes(one, "big") * 2 ** 384 % N384).to_bytes(48, "little")
    return [x for n in (one, two) for x in forms(n) + [n[::-1]]] + [kept]


def places(pid, want):
    out = {k: [] for k in want}
    with open(f"/proc/{pid}/mem", "rb", 0) as mem:
        for line in open(f"/proc/{pid}/maps"):
            m = re.match(r"([0-9a-f]+)-([0-9a-f]+) (r\S+) \S+ \S+ \S+\s*(.*)", line)
            if not m or "[v" in m[4] or "w" not in m[3]: continue
            a, b = int(m[1], 16), int(m[2], 16)
            try: mem.seek(a); d = mem.read(b - a)
            except OSError: continue
            for k, all_ in want.items():
                for f in all_:
                    i = d.find(f)
                    while i >= 0: out[k].append((m[4] or "mapped", a + i)); i = d.find(f, i + 1)
    return out


def child(of):
    """The process that runs the test: it, or one it started, has the folder in its environment and has written `at`."""
    todo, best = [of], None
    while todo:
        p = todo.pop(); best = p
        for t in Path(f"/proc/{p}/task").glob("*/children"): todo += [int(x) for x in t.read_text().split()]
    return best


def run(way):
    with tempfile.TemporaryDirectory(prefix="leftovers") as t:
        t = Path(t); phrase = "".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(28)); (t / "passphrase").write_text(phrase)
        p = subprocess.Popen(["blood", "test", NAME, "--release", "--timeout", "1500"], cwd=at, env=dict(os.environ, VULTI_LEFT=str(t), VULTI_LEFT_WAY=way, BLOOD_NO_VERDICT_CACHE="1"), stdin=subprocess.DEVNULL, stdout=open(t / "said", "w"), stderr=subprocess.STDOUT)
        rows, last = [], ""
        while True:
            end = time.time() + 900
            while not (t / "at").exists() or (t / "at").read_text() in ("", last):
                if p.poll() is not None or time.time() > end: p.kill(); sys.exit(f"{way}: it did not get there (after '{last}')\n" + (t / "said").read_text()[-1500:])
                time.sleep(0.02)
            last = (t / "at").read_text(); time.sleep(0.2)
            want = {"the passphrase": forms(phrase.encode()), "the picture's key": forms((t / "picture").read_bytes())}
            for n in "145": want[f"share {n}"] = share_forms((t / f"share{n}").read_bytes())
            if (t / "code").exists(): want["the code's text"] = [(t / "code").read_bytes(), (t / "code").read_bytes().split(b":")[-1][:64]]
            pid = child(p.pid); os.kill(pid, signal.SIGSTOP); found = places(pid, want); os.kill(pid, signal.SIGCONT)
            rows.append((last, found)); (t / f"go-{last}").write_text("")
            if last == "locked": break
        p.wait()
        if p.returncode: sys.exit(f"{way}: the run failed\n" + (t / "said").read_text()[-1500:])
        return rows


bad, seen = 0, set()
for way in sys.argv[2:] or WAYS:
    print(f"{WAYS[way]}:")
    for page, found in run(way):
        print(f"  {page}: " + ", ".join(f"{k} {len(v)}" for k, v in found.items()))
        for k, v in found.items():
            if v and MUST.get(k) == page: seen.add(k)
            if os.environ.get("VERBOSE") and v and page == "locked":
                for where, a in v: print(f"      {k}: {where} {a:x}")
        left = [k for k, v in found.items() if v] if page == "locked" else []
        if left: bad += 1; print("  STILL THERE: " + ", ".join(left))
if len(sys.argv) == 2:
    blind = [k for k, page in MUST.items() if page and k not in seen]
    if blind: bad += 1; print("the search does not find what must be there: " + ", ".join(blind))
print(f"leftovers_watch: {bad} wrong"); sys.exit(bad > 0)
