#!/usr/bin/env python3
"""Commits that may never be in main's history: push.sh asks before each push. Exit 1: one of them is in it; 2: it could not be looked at.
    kept_out.py [REV]           is one of them REV (HEAD), or before it?
    kept_out.py --add COMMIT    one more. Its content may come as a commit of its own.
kept_out.txt holds the SHA-256 of each id, not the id: the list says that there is one, not where."""
import hashlib, subprocess, sys
from pathlib import Path

here = Path(__file__).resolve().parent
LIST = here / "kept_out.txt"
def git(*a): return subprocess.run(["git", "-C", str(here), *a], capture_output=True, text=True, check=True).stdout.split()
def mark(commit): return hashlib.sha256(commit.encode()).hexdigest()

try:
    known = set(LIST.read_text().split())
    if any(len(k) != 64 or set(k) - set("0123456789abcdef") for k in known): sys.exit(print("kept_out: a line of the list is no SHA-256") or 2)
    if sys.argv[1:2] == ["--add"]:
        known.add(mark(git("rev-parse", "--verify", sys.argv[2] + "^{commit}")[0]))
        LIST.write_text("".join(k + "\n" for k in sorted(known)))
        sys.exit(0)
    rev = sys.argv[1] if len(sys.argv) > 1 else "HEAD"
    # A clone may lack old history. What main has not yet must be here whole: where it is cut off, one of them could stand behind the cut.
    if git("rev-parse", "--is-shallow-repository") != ["false"]:
        cut = set((here / git("rev-parse", "--git-path", "shallow")[0]).read_text().split())
        if cut & set(git("rev-list", rev, "^origin/main", "--")): sys.exit(print("kept_out: a part of what is new is not in this clone: git fetch --unshallow") or 2)
    found = [c for c in git("rev-list", rev, "--") if mark(c) in known]
except (OSError, IndexError, subprocess.CalledProcessError) as e:
    sys.exit(print(f"kept_out: could not look: {e}") or 2)
for c in found: print(f"kept_out: {c[:9]} may not be in main's history; bring its content as one commit of its own")
sys.exit(1 if found else 0)
