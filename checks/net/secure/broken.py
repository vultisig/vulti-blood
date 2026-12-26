#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/secure/channel.blood, each of which
the package's own tests must catch: broken.py SCRATCH [NUMBER ...]."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
COPIES = [
    ("if insecure || (!cert.is_empty() && cert != host) { fail .NotSupported }", "", "a node that asks for no check, taken as if it had not"),
    ("tls.ServerName.parse(host)?", "tls.ServerName.parse(\"example.test\")?", "the certificate checked for another host"),
    ("        if what is .NeedMore { return }\n", "        if !(what is .PeerClosed) { return }\n", "one record taken of many"),
    ("        if what is .PeerClosed {", "        if false {", "a goodbye not noticed"),
    ("            put(mut c, move other)\n            fail .NotReady", "            put(mut c, move other)", "data given up before the handshake"),
    ("        .Cert { .. } => .BadCertificate,", "", "a bad certificate told as something else"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "../tailcat/stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net/secure/channel.blood"
    s = f.read_text()
    assert s.count(old) == 1, (i, why, s.count(old))
    f.write_text(s.replace(old, new))
    env = dict(os.environ, BLOOD_CACHE_DIR=str(scratch / "cache"))
    (scratch / "cache").mkdir(exist_ok=True)
    try:
        r = subprocess.run(["blood", "--db", str(d / "db"), "test", "--release", "blood/net/secure"], cwd=d / "ws", env=env, capture_output=True, text=True, timeout=120)
        last = [l for l in (r.stdout + r.stderr).splitlines() if "failed=" in l][-1:]
        caught = bool(last) and r.returncode != 0 and "refused=0" in last[0] and "failed=0" not in last[0]
        note = last[0] if last else (r.stdout + r.stderr)[-300:]
    except subprocess.TimeoutExpired:
        caught, note = True, "never ends (120 s; the right one takes 10)"
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
