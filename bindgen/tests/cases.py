"""The golden vectors of the four modules in one plain form for the test
programs: symbol, inputs (hex for a slice, decimal for a scalar), result
(hex, or - for VB_NONE), tab-separated. Usage: cases.py > cases.tsv"""

import json
import re
from pathlib import Path

VECTORS = Path(__file__).resolve().parents[2] / "vectors"


def lines(name):
    return (VECTORS / name).read_text().splitlines()


def put(symbol, args, out):
    print("\t".join([symbol, *args, "-" if out is None else out]))


for l in lines("genpass.tsv"):
    op, args, random, out = l.split("\t")
    args = [str(int(args, 16))] if op == "human_duration" else args.split()
    if op == "generate_password":
        args.append("" if random == "." else random)
    put(f"vb_genpass_{op}", args, None if out == "-" else out)

for l in lines("usage.jsonl"):
    d = json.loads(l)
    slices = [d["a"]] if d["op"] == "summary" else [d["a"], d["b"]]
    put(f"vb_usage_{d['op']}", [*slices, str(d["now"])], d["out"])


def unescape(s):
    one = {"t": "\t", "n": "\n", "r": "\r"}
    text = re.sub(r"\\(x..|.)", lambda m: chr(int(m[1][1:], 16)) if m[1][0] == "x" else one.get(m[1], m[1]), s)
    return text.encode("latin-1").hex()


for l in lines("login_page.tsv"):
    op, *args, out = l.split("\t")
    put(f"vb_login_page_{op}", [unescape(a) for a in args], None if out == "-" else unescape(out))

for l in lines("code_import.jsonl"):
    d = json.loads(l)
    put(f"vb_code_import_{d['op']}", d["in"], d["out"])
