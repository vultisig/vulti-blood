#!/usr/bin/env python3
"""What a locked app still has of its vault in memory. Linux, as root or the program's own user.

  leftovers.py <vulti-ui> <folder walk.sh made>

Opens a copy of the walk's vault with its picture, looks at a login in every way (its page, Reveal, Copy, the form),
and searches the whole process: once held open, to show that the search finds, and once after Lock. The script that works
the app never has the password in it. Prints counts and places, never what lies there. Ends with 1 if a secret is
still there after Lock."""
import json, os, re, shutil, signal, subprocess, sys, tempfile, time
from pathlib import Path

app, base = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "wrong"
OPEN = "wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\n"
LOOK = "openentry\tamber.example\npress\tReveal\nread\n%spress\tEdit\nread\npress\tCancel\nnav\tback\n" + (
    "press\tTest Bank Visa •• 1111\npress\tReveal\nread\npress\tEdit\nread\npress\tCancel\nnav\tback\n"
    "press\tServer\npress\tReveal\nread\npress\tEdit\npress\tReveal to edit\nread\npress\tCancel\nnav\tback\n"
    "press\tFiles\npress\tquiet-ledger\npress\tOpen\nsleep\t1\nread\nnav\tback\npress\tPasswords\n")
# A change goes through copies of the whole vault (saves.blood).
SAVED = "openentry\tamber.example\npress\tEdit\ntype\t#1\tbob\npress\tSave\nnav\tback\n"
# Written so that neither this file nor the search has them in one piece.
FIND = {"password": "Test-1!" + "amber lamp", "password, 8 bytes of it": "1!am" + "ber ", "notes": "first " + "note é ✓", "username": "ada@" + "mail.example",
        "card number": "41111111" + "11111111", "key's passphrase": "plum-gate" + "-lantern 9",
        "key": "made up key " + "of no use", "one-time code's secret": "JBSWY3DPEHPK3PXP" + "JBSWY3DPEHPK3PXP", "its bytes": "Hello!\xde\xad\xbe\xef" + "Hello!", "a note's text": "slow heron " + "over the weir 58", "file name": "quiet-" + "ledger.txt", "file": "nobody reads " + "this line",
        "browser's password": "Sent-2? wicker " + "boat 71", "browser's setup key": "KRSXG5CTMVRX" + "EZLUKRSXG5CTMVRXEZLU"}
# What the browser's extension asks, each in a file beside the vault: the step has only the file's name.
ASKS = {"query": {"type": "query", "host": "amber.example"}, "find": {"type": "find", "query": "amber"},
        "save": {"type": "save", "host": "birch.example", "username": "kim", "password": FIND["browser's password"], "url": "https://birch.example/new"},
        "edit": {"type": "edit", "host": "amber.example", "username": FIND["username"], "new_username": FIND["username"], "password": FIND["browser's password"]},
        "code": {"type": "add-code", "host": "amber.example", "username": FIND["username"], "text": "otpauth://totp/a?secret=" + FIND["browser's setup key"]}}

def places(pid):
    out = {k: [] for k in FIND}
    with open(f"/proc/{pid}/mem", "rb", 0) as mem:
        for line in open(f"/proc/{pid}/maps"):
            m = re.match(r"([0-9a-f]+)-([0-9a-f]+) (r\S+) \S+ \S+ \S+\s*(.*)", line)
            if not m or "[v" in m[4] or "w" not in m[3]: continue
            a, b = int(m[1], 16), int(m[2], 16)
            try: mem.seek(a); d = mem.read(b - a)
            except OSError: continue
            for k, v in FIND.items():
                w = v.encode("latin-1" if k == "its bytes" else "utf-8"); at = d.find(w)
                while at >= 0:
                    # A folder that was listed, in the buffer the system filled: the name of a plain file (8) after its record's length. The walk lists the
                    # folder that its file is chosen from; the app's window has the system's panel for that.
                    size = int.from_bytes(d[max(at - 3, 0):at - 1], "little") if at >= 3 else 0
                    listed = k == "file name" and d[at - 1] == 8 and size % 8 == 0 and len(w) + 20 <= size <= len(w) + 28
                    if not listed: out[k].append((m[4] or "mapped", a + at))
                    at = d.find(w, at + 1)
    return out

def run(name, script):
    with tempfile.TemporaryDirectory(prefix="leftovers") as t:
        at = Path(t) / "v"; shutil.copytree(made, at)
        (Path(t) / "s.txt").write_text(script)
        for k, v in ASKS.items(): (at / f"{k}.json").write_text(json.dumps(v))
        p = subprocess.Popen([app, "walk", at, Path(t) / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        end = time.time() + 120
        while not (at / "held").exists():
            if p.poll() is not None or time.time() > end: p.kill(); sys.exit(f"{name}: it did not get there\n" + p.stdout.read().decode(errors="replace")[-1500:])
            time.sleep(0.05)
        time.sleep(0.3); p.send_signal(signal.SIGSTOP); found = places(p.pid); p.send_signal(signal.SIGCONT)
        well(name, p.communicate()[0])
    print(f"{name}: " + ", ".join(f"{k} {len(v)}" for k, v in found.items()))
    return found

def well(name, out):
    if os.environ.get("LEFTOVERS_LOG"): print(out.decode(errors="replace"))
    bad = [l for l in out.decode(errors="replace").splitlines() if l.startswith("FAIL")]
    if bad or b"\nok   end" not in out: sys.exit(f"{name}: did not go as written: " + "; ".join(bad))

# The login is made by a run of its own, whose script has the password in it.
room = tempfile.TemporaryDirectory(prefix="leftovers"); made = Path(room.name) / "made"
shutil.copytree(base, made); (made / "held").unlink(missing_ok=True)
(made / "open/any").mkdir(parents=True); (made / "open/any" / FIND["file name"]).write_text(FIND["file"] + "\n")
first = Path(room.name) / "first.txt"
first.write_text(OPEN + f"nav\tadd\ntype\t#0\twww.amber.example\ntype\t#1\t{FIND['username']}\ntype\t#2\t{FIND['password']}\ntype\t#3\t{FIND['notes']}\npress\tSave\nwaitentries\t1\t8\n"
    + f"openentry\tamber.example\npress\tEdit\npress\tEnter setup key\ntype\t#0\t{FIND['one-time code' + chr(39) + 's secret']}\npress\tAdd\npress\tSave\nnav\tback\n"
    + f"nav\titem:card\ntype\t#0\tTest Bank\ntype\t#2\t{FIND['card number']}\npress\tSave\nnav\tback\n"
    + f"nav\titem:secret\ntype\tTitle\tServer\ntree\ntype\tPassphrase\t{FIND['key' + chr(39) + 's passphrase']}\ntype\tPrivate key or mnemonic\t{FIND['key']}\npress\tSave\nnav\tback\n"
    + "press\tFiles\ntree\npress\tAdd\ntree\npress\tFile\ntree\npress\tSave\nwaitentries\t4\t8\n"
    + f"nav\tback\ntree\npress\tAdd\ntree\npress\tNew Note\ntype\tText\t{FIND['a note' + chr(39) + 's text']}\nsleep\t2\npress\tBack\nwaitentries\t5\t8\ntree\nend\n")
well("the login", subprocess.run([app, "walk", made, first], stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout)

VERBOSE = len(sys.argv) > 3
def ask(*names): return "".join(f"browser\t{n}.json\n" for n in names)
COPY = "press\tCopy password\n"
HOLD = "hold\t4\nend\n"
once = [run("open", OPEN + LOOK % COPY + "press\tFiles\npress\tquiet-ledger\nsleep\t1\n" + HOLD), run("open, and the browser asked", OPEN + ask("code", "edit") + HOLD)]
missed = [k for k in FIND if not any(f[k] for f in once) and k != "its bytes"]  # decoded for each code, and never kept
if missed: sys.exit("the search does not find what is there: " + ", ".join(missed))
bad = 0
# The note is written in again, and stands under a sheet when it locks.
NOTE = "press\tFiles\npress\tslow heron\nsleep\t1\nread\npress\tBold\nsleep\t1\nread\npress\tMore\npress\tMove to\nsleep\t1\ntree\n"
for name, what in [("locked, only opened", ""), ("locked, a note under a sheet", NOTE), ("locked, page, Reveal, form", LOOK % ""), ("locked, and copied", LOOK % COPY), ("locked, a login saved again", SAVED + "sleep\t1\nopenentry\tamber.example\nnav\tback\n"), ("locked right after Save", SAVED),
                   ("locked, after what the browser asked", ask("query", "find", "code", "save", "edit"))] + [(f"locked, then the browser's {n}", (n,)) for n in ASKS] + [("locked, then the browser's query, and a minute", ("query", 0))]:
    after, what = ((ask(what[0]) + ("sleep\t62\n" if len(what) > 1 else "")), "") if isinstance(what, tuple) else ("", what)
    f = run(name, OPEN + what + ("lock\n" if what == NOTE or "browser" in what else "press\tLock\n") + "wait\tlocked\t5\n" + after + HOLD)
    for k, v in f.items() if VERBOSE else []:
        for where, at in v: print(f"    {k}: {where} {at:x}")
    # A user name is short, and Blood keeps a text of up to 23 bytes in its struct: each move leaves one, on a stack or in a list that grew, which nobody
    # can wipe. What the browser asked has them in blocks of their own since (`vault.text.own`), and nothing of it is left. After its query the half of the
    # login's code is held for a minute, with the name, in case the page uses it (`app.pieces.HOLD_FOR`): 2 places, and none after that.
    # The six in everyday use lay in the unused parts of the styles of longer frames, and are none with the toolkit for 0.0.27.
    most = 0 if after else 6
    if name.endswith("the browser's query"): most = 2
    left = [k for k in f if len(f[k]) > (most if k == "username" else 0)]
    known = [f"{k} {len(f[k])}" for k in ("username",) if f[k] and k not in left]
    if known: print("  KNOWN: " + ", ".join(known) + f" (of {most} allowed)")
    if left: bad = 1; print("  STILL THERE: " + ", ".join(left))
sys.exit(bad)
