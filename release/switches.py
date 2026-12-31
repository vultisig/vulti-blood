#!/usr/bin/env python3
"""Whether a program still takes its orders from the environment (reports/secure/environment.md; blood/ui_app/in_release/no_switches.c).

  switches.py [--ends N] PROGRAM [WORD ...]      a release build. Red when Blood's runtime wrote its profile
  switches.py [--ends N] --must-write PROGRAM [WORD ...]    a test build. Red when it wrote none: then this check sees nothing

Linux and Mac; Windows' runtime has no profile. The program is started with BLOOD_PROFILE_STATS_FD naming an open file, and has to end by itself within 20 s:
the app does when words are said to it that it does not know, a helper when its input is at its end. It must not end by a signal, for then nothing is written,
nor with 126 or 127, which is the loader's word that it never began (a library not found: the Linux app until 2026-12-31).
--ends N: it has to end with N, the way on which a test build does write; a program that ends early for a reason of its own (no display) writes nothing either."""
import os, subprocess, sys, tempfile
a = sys.argv[1:]; ends = None
if a[:1] == ["--ends"]: ends = int(a[1]); a = a[2:]
must = a[:1] == ["--must-write"]; a = a[must:]
if not a: sys.exit(__doc__)
a[0] = os.path.abspath(a[0])
with tempfile.TemporaryDirectory(prefix="switches") as home, tempfile.TemporaryFile() as f:
    env = {**os.environ, "HOME": home, "XDG_DATA_HOME": home, "XDG_RUNTIME_DIR": home, "BLOOD_PROFILE_STATS_FD": str(f.fileno()), "BLOOD_PROFILE_ALLOC_SITES": "1"}
    try: r = subprocess.run(a, env=env, pass_fds=[f.fileno()], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20, cwd=home)
    except subprocess.TimeoutExpired: sys.exit(f"switches: {a[0]} did not end by itself; nothing was learned")
    if r.returncode < 0: sys.exit(f"switches: {a[0]} was ended by signal {-r.returncode}; nothing was learned")
    if r.returncode in (126, 127): sys.exit(f"switches: {a[0]} ended with {r.returncode}: it did not start (a library that is not found?); nothing was learned")
    if ends is not None and r.returncode != ends: sys.exit(f"switches: {a[0]} ended with {r.returncode}, not with {ends}; nothing was learned")
    n = f.seek(0, 2)
print(f"switches: {os.path.basename(a[0])} ended with {r.returncode}, and wrote {n} bytes of a profile")
sys.exit(0 if (n > 0) == must else "switches: " + ("a test build wrote none: the check has gone blind" if must else "a release build hears the runtime's switches"))
