#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/tcaddr, each of which run.sh must
catch: broken.py SCRATCH TAILCAT VULTI JAR [NUMBER ...]. JAR is run.sh's kotlin/a.jar."""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "../../../blood/net/tcaddr"
COPIES = [
    ("if !(c.peek_kind(d)? is .Unsigned | .Negative) { fail bad(at) }", "", "null keys passed over"),
    ("for b in of { if lower(b) == lower(k[0]) { fail bad(at) } }", "", "a key of the other case passed over"),
    ("if s.got & (1u64 << i) != 0 { fail bad(at) }", "", "the second of two keys taken"),
    ("if half && !hybrid { fail bad(0) }", "", "half a pre-shared key taken"),
    ("        c.expect_end()?\n", "", "bytes after the map"),
    ("a.regions[i].id = i.to_i64() + 1", "a.regions[i].id = i.to_i64()", "regions counted from 0"),
    ("let name = if n.host.is_empty() { n.name.clone() } else { \"\" }", "let name = n.name.clone()", "names written that tailcat leaves out"),
    ("if hybrid {\n", "if false {\n", "hybrid addresses taken"),
    ("bytes[0] > 0xB6", "bytes[0] > 0xB7", "a map of 24 pairs joined"),
    ("if n < 256 { return [0x78, n.to_u8()] }", "if n < 255 { return [0x78, n.to_u8()] }", "a text of 255 bytes headed wrongly"),
    ("if out.len() <= MAX_TEXT { out }", "if out.len() < MAX_TEXT { out }", "an address of just 600 characters not joined"),
    ("const MAX_VN: u64 = 400", "const MAX_VN: u64 = 399", "an iroh address of 400 bytes not joined"),
]
only = [int(x) for x in sys.argv[5:]] or range(len(COPIES))
scratch = pathlib.Path(sys.argv[1]).resolve()
text = (SRC / "tcaddr.blood").read_text()
ok = 0
for i in only:
    old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(SRC, d / "src")
    assert text.count(old) == 1, (i, why, text.count(old))
    (d / "src/tcaddr.blood").write_text(text.replace(old, new))
    env = dict(os.environ, VN_SRC=str(d / "src"), VN_BACK_ENDS="libllvm", VN_JAR=sys.argv[4])
    r = subprocess.run([HERE / "run.sh", d / "out", sys.argv[2], sys.argv[3], "20000"], env=env, capture_output=True, text=True)
    counts = [l.split("MISMATCHES ")[1] for l in r.stdout.splitlines() if "MISMATCHES " in l]
    caught = r.returncode != 0 and len(counts) == 3
    ok += caught
    note = '' if len(counts) == 3 else r.stdout[-300:] + r.stderr[-300:]
    shutil.rmtree(d, ignore_errors=True)
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: mismatches {', '.join(counts)} (tailcat, seeds 1 and 2; Kotlin) {note}", flush=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
