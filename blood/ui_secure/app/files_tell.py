#!/usr/bin/env python3
"""Whether the plain files of the folder say more of the vault's files than `blobs/` does, to somebody who has opened a vault and wonders whether it is the decoy. Linux.
  files_tell.py <vulti-ui> <folder walk.sh made>
Four vaults, with a file in the main one or not and in the decoy or not, each opened by the vault's name and by another. Prints what the screen lists and what
lies on the disk. `blobs/` with more files than the screen lies in the format, and is only shown here. What no other file may do is say
how many the MAIN one has, or which: with one in the decoy alone "none" beside a file on the screen would be a proof. Ends with 1 if one does."""
import itertools, re, shutil, subprocess, sys, tempfile
from pathlib import Path
app, base = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "wrong"
MAIN, OTHER = "blood test one", "some other name"
def unlock(n): return f"wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\t{n}\npress\tOpen\nwait\tunlocked\t10\n"
ADD = "press\tFiles\ntree\npress\tAdd\ntree\npress\tFile\ntree\npress\tSave\nsleep\t2\n"
LOCK = "lock\nwait\tlocked\t5\n"
def run(d, s):
    (d / "s.txt").write_text(s + "end\n"); o = subprocess.run([app, "walk", d, d / "s.txt"], capture_output=True).stdout.decode(errors="replace"); (d / "s.txt").unlink()
    bad = [l for l in o.splitlines() if l.startswith("FAIL")]
    if bad or "\nok   end" not in o: sys.exit("did not go as written: " + "; ".join(bad))
    return o
wrong = 0
with tempfile.TemporaryDirectory(prefix="tell") as room:
    print(f"{'files in':12}{'open is':9}{'on screen':>10}{'blobs':>7}  other files that tell")
    for m, d in itertools.product((0, 1), (0, 1)):
        v = Path(room) / f"{m}{d}"; shutil.copytree(base, v); (v / "held").unlink(missing_ok=True)
        # As a build of 30 December left it.
        (v / "main/file-ids").write_text("0" * 16 + "[]")
        for name, put, file in ((MAIN, m, "quiet-one.txt"), (OTHER, d, "other-two.txt")):
            if put: (v / "open/any").mkdir(parents=True); (v / "open/any" / file).write_text(file * 50)
            run(v, unlock(name) + (ADD if put else "") + LOCK); shutil.rmtree(v / "open", ignore_errors=True)
        for name in (MAIN, OTHER):
            w = Path(room) / "w"; shutil.rmtree(w, ignore_errors=True); shutil.copytree(v, w)
            shown = len(set(re.findall("quiet-one|other-two", run(w, unlock(name) + "press\tFiles\nsleep\t1\ntree\n" + LOCK))))
            if shown != (m if name == MAIN else d): sys.exit("the screen does not list what was put in")
            blobs = [b.name for b in (w / "blobs").glob("*")] if (w / "blobs").exists() else []
            tell = [str(f.relative_to(w)) for f in sorted(w.rglob("*")) if f.is_file() and f.parent.name != "blobs" and (f.name == "file-ids" or any(b.encode() in f.read_bytes() for b in blobs))]
            wrong += len(tell)
            print(f"{(('main ' if m else '') + ('decoy' if d else '')).strip() or 'neither':12}{'main' if name == MAIN else 'decoy':9}{shown:>10}{len(blobs):>7}  {', '.join(tell) or '-'}")
print(f"{wrong} tell"); sys.exit(1 if wrong else 0)
