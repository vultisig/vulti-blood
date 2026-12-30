#!/usr/bin/env python3
"""No core dump of the Linux programs (decision 63). Linux, as any user; as root in a machine of one's own it also puts a
program in core_pattern, as systemd-coredump and apport are, and puts the old pattern back.

  dumps.py [--quiet] PROGRAM [ARGUMENT...]

Starts it with no limit on core files, sees that it is there, ends it with SIGSEGV and looks whether the kernel dumped.
A program without the limit has to be dumped by the same means, or the check says nothing. --quiet: its standard error, a file here, has
to go nowhere too, since a trap's text has values in it. Exit 1: a dump was made, or it does not."""
import os, resource, signal, subprocess, sys, tempfile, time
from pathlib import Path

PATTERN = Path("/proc/sys/kernel/core_pattern")

def free():
    hard = resource.getrlimit(resource.RLIMIT_CORE)[1]
    if os.geteuid() == 0: hard = resource.RLIM_INFINITY
    resource.setrlimit(resource.RLIMIT_CORE, (hard, hard))

def dumped(argv, at):
    for f in at.iterdir(): f.unlink()
    with open(at.parent / "said", "wb") as said: p = subprocess.Popen(argv, cwd=at, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=said, preexec_fn=free)
    time.sleep(1)
    if p.poll() is not None: sys.exit(f"{argv[-1]} ended by itself ({p.returncode}): nothing was looked at")
    limit = next(l.split()[4] for l in open(f"/proc/{p.pid}/limits") if l.startswith("Max core"))
    global loud
    if QUIET and argv[0] != "sleep" and os.readlink(f"/proc/{p.pid}/fd/2") != "/dev/null": loud = True
    p.send_signal(signal.SIGSEGV)
    _, status = os.waitpid(p.pid, 0); p.returncode = status
    time.sleep(0.5)
    return os.WCOREDUMP(status) or any(at.iterdir()), limit

def look(argv, how):
    with tempfile.TemporaryDirectory(prefix="dumps") as t:
        at = Path(t) / "at"; at.mkdir(); os.chmod(at, 0o777)
        old = None
        if how == "a program":
            catch = Path(t) / "catch"; catch.write_text(f"#!/bin/sh\ncat > {at}/caught\n"); catch.chmod(0o755)
            old = PATTERN.read_text(); PATTERN.write_text(f"|{catch}")
        elif os.geteuid() == 0: old = PATTERN.read_text(); PATTERN.write_text("core")
        try:
            if not dumped(["sleep", "60"], at)[0]: print(f"{how}: not looked at, this machine dumps nothing that way"); return None
            bad, limit = dumped(argv, at)
        finally:
            if old is not None: PATTERN.write_text(old)
    print(f"{how}: " + ("DUMPED" if bad else "no dump") + f", limit {limit}")
    return bad

QUIET, loud = sys.argv[1:2] == ["--quiet"], False
args = sys.argv[2 if QUIET else 1:]
if not args: sys.exit(__doc__)
# In a network of its own with nothing in it: the app looks for its relay as soon as it runs, and a test must not reach a public one.
argv = ["unshare", "--net" if os.geteuid() == 0 else "-rn", str(Path(args[0]).resolve())] + args[1:]
said = [look(argv, "a file")] + ([look(argv, "a program")] if os.geteuid() == 0 else [])
if all(s is None for s in said): sys.exit("nothing was looked at")
if QUIET: print("standard error: " + ("KEPT" if loud else "nowhere"))
sys.exit(1 if any(said) or loud else 0)
