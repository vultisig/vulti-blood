#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/tcaddr, each of which run.sh must
catch: broken.py SCRATCH TAILCAT [NUMBER ...]."""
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
    ("'i' => { a.region_id = c.i64(d)? },\n                _ => c.skip(d)?,", "'i' => { a.region_id = c.i64(d)? },\n                _ => fail bad(0),", "a released app's address refused for its iroh part"),
]
only = [int(x) for x in sys.argv[3:]] or range(len(COPIES))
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
    env = dict(os.environ, VN_SRC=str(d / "src"), VN_BACK_ENDS="libllvm")
    r = subprocess.run([HERE / "run.sh", d / "out", sys.argv[2], "20000"], env=env, capture_output=True, text=True)
    counts = [l.split("MISMATCHES ")[1] for l in r.stdout.splitlines() if "MISMATCHES " in l]
    caught = r.returncode != 0 and len(counts) == 2
    ok += caught
    note = '' if len(counts) == 2 else r.stdout[-300:] + r.stderr[-300:]
    shutil.rmtree(d, ignore_errors=True)
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: mismatches {', '.join(counts)} (seeds 1 and 2) {note}", flush=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))
