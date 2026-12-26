#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/secure/channel.blood and of our patch to blood/net/tls, each of which
the package's own tests must catch: broken.py SCRATCH [NUMBER ...]."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
COPIES = [
    ("    if insecure || (!cert.is_empty() && cert != host) {\n", "    if false {\n", "a node that asks for no check, taken as if it had not"),
    ("tls.ServerName.parse(host)?", "tls.ServerName.parse(\"example.test\")?", "the certificate checked for another host"),
    ("        if what is .NeedMore { return }\n", "        if !(what is .PeerClosed) { return }\n", "one record taken of many"),
    ("        if what is .PeerClosed {", "        if false {", "a goodbye not noticed"),
    ("            put(mut c, move other)\n            fail .NotReady\n        },\n    }\n}\n\nfn end", "            put(mut c, move other)\n        },\n    }\n}\n\nfn end", "data given up before the handshake"),
    ("        .Cert { .. } => .BadCertificate,", "", "a bad certificate told as something else"),
    ("                    put(mut c, .Judging {", "                    wire.push_bytes(out)\n                    put(mut c, .Judging {", "our last word said before the chain is judged"),
    ("            put(mut c, move other)\n            fail .NotReady\n        },\n    }\n    // What", "            put(mut c, move other)\n        },\n    }\n    // What", "a verdict nobody asked for taken"),
    ("            if !yes {", "            if false {", "a no taken for a yes"),
    ("        if c.rx.len() > MAX_EARLY {", "        if false {", "early data without end"),
    ("    let hs = if outside {", "    let hs = if true {", "nobody judges where the roots should"),
    ("{ if c.ready() { c.relay } else { .None } }", "{ c.relay }", "the relay's key told before its chain is judged"),
    ("secure/derpkey.blood", "        if !small_serial(tbs) { continue }\n", "", "any serial number"),
    ("secure/derpkey.blood", "!(name[11] is 0x13 | 0x0c)", "false", "any kind of string"),
    ("secure/derpkey.blood", " || !std.bytes.eq(name[12..20], DERP_NAME[12..20])", "", "any name of that length"),
    ("secure/derpkey.blood", "if good && !std.bytes.eq(key, [0u8; 32])", "if good", "a key of zeros"),
    ("secure/derpkey.blood", "{ key[i] = a * 16 + b } else { good = false }", "{ key[i] = a * 16 + b }", "what is no digit passed over"),
    ("tls/x509/verify.blood", "    if x509_leaf_fault(leaf, x509_seconds(now)) is .Some(fault) { fail CertRejected { fault, depth: 0 } }\n    let covered", "    let covered", "a certificate out of its time shown to the judge"),
    ("tls/x509/verify.blood", "    if !covered { fail CertRejected { fault: CertError.NameMismatch, depth: 0 } }\n    Verified { leaf, chain_len: certs", "    Verified { leaf, chain_len: certs", "another host's certificate shown to the judge"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    file, old, new, why = COPIES[i] if len(COPIES[i]) == 4 else ("secure/channel.blood", *COPIES[i])
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "../tailcat/stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net" / file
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
    shutil.rmtree(d)
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
shutil.rmtree(scratch / "cache", ignore_errors=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
