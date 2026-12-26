"""The golden vectors in one plain form for the test programs: symbol, inputs
in the C function's order (hex for a slice, decimal for a scalar), result (hex,
or - for VB_NONE), tab-separated.

cases.py [--from <vectors folder>] [module ...] > cases.tsv      (default: the
four modules of run-tests.sh)"""

import json
import re
import sys
from pathlib import Path

args = sys.argv[1:]
VECTORS = Path(__file__).resolve().parents[2] / "vectors"
if args[:1] == ["--from"]:
    VECTORS, args = Path(args[1]), args[2:]
modules = args or ["genpass", "usage", "login_page", "code_import"]


def lines(name):
    return (VECTORS / name).read_text().split("\n")[:-1]


def put(symbol, args, out):
    if not all(re.fullmatch("[0-9a-f]*", x) for x in [*args, out or ""]):
        sys.exit(f"cases.py: {symbol}: a case that is not in hex")
    print("\t".join([symbol, *args, "-" if out is None else out]))


def unescape(s):
    one = {"t": "\t", "n": "\n", "r": "\r"}
    text = re.sub(r"\\(x..|.)", lambda m: chr(int(m[1][1:], 16)) if m[1][0] == "x" else one.get(m[1], m[1]), s)
    return text.encode("latin-1").hex()


def genpass():
    for l in lines("genpass.tsv"):
        op, args, random, out = l.split("\t")
        args = [str(int(args, 16))] if op == "human_duration" else args.split()
        if op == "generate_password":
            args.append("" if random == "." else random)
        put(f"vb_genpass_{op}", args, None if out == "-" else out)


def usage():
    for l in lines("usage.jsonl"):
        d = json.loads(l)
        slices = [d["a"]] if d["op"] == "summary" else [d["a"], d["b"]]
        put(f"vb_usage_{d['op']}", [*slices, str(d["now"])], d["out"])


def login_page():
    for l in lines("login_page.tsv"):
        op, *args, out = l.split("\t")
        put(f"vb_login_page_{op}", [unescape(a) for a in args], None if out == "-" else unescape(out))


def code_import():
    for l in lines("code_import.jsonl"):
        d = json.loads(l)
        put(f"vb_code_import_{d['op']}", d["in"], d["out"])


def behind():
    for l in lines("behind.tsv"):
        op, *args, out = l.split("\t")
        put(f"vb_behind_{op}", args, None if out == "-" else out)


def health():
    def plain(s):
        return s[2:].encode().hex() if s[:2] == "t:" else s[2:]

    for l in lines("health.jsonl"):
        d = json.loads(l)
        args = [plain(a) for a in d["args"]]
        if d["op"].startswith("analyze"):
            args.insert(1, str(d["now"]))
        put(f"vb_health_{d['op']}", args, None if d["out"] is None else plain(d["out"]))


def item():
    def plain(v):
        return v.encode().hex() if isinstance(v, str) else v["hex"]

    for l in lines("item.jsonl"):
        d = json.loads(l)
        put(f"vb_item_{d['op']}", [plain(a) for a in d["args"]], None if d["out"] is None else plain(d["out"]))


def totp():
    for l in lines("totp.txt"):
        op, n, *args, out = l.split("\t")
        if op in ("code_at", "piece_for"):  # the only ones with a number, their second input
            args.insert(1, n)
        plain = ["" if x == "-" else x for x in [*args, out]]  # none is VB_NONE
        put(f"vb_totp_{op}", plain[:-1], None if out == "none" else plain[-1])


def list_model():
    b, at = (VECTORS / "list_model.bin").read_bytes(), 6
    assert b[:at] == b"VBLM2\n"

    def number(n):
        nonlocal at
        at += n
        return int.from_bytes(b[at - n:at], "little")

    def slice():
        nonlocal at
        n = number(4)
        at += n
        return b[at - n:at]

    lists = [slice().hex() for _ in range(number(4))]
    for _ in range(number(4)):
        op, args = slice().decode(), []
        for _ in range(number(1)):
            kind = number(1)  # a list, a slice, a number
            args.append(lists[number(4)] if kind == 0 else slice().hex() if kind == 1 else str(number(8)))
        put(f"vb_list_model_{op}", args, slice().hex())
    assert at == len(b)


def password_import():
    # A case is a whole import, with the core's answers in the middle, not a
    # call: only what `read` refuses is one call's answer. All of them run in
    # the app's own tests (Vulti: desktop, BloodTest), through its adapter.
    for l in lines("password_import.tsv"):
        _, case, answer, *_ = l.split("\t")
        n = int.from_bytes(bytes.fromhex(case[:8]), "little")
        if answer in ("02", "03", "05"):
            put("vb_password_import_read", [case[8:8 + 2 * n]], answer)


for m in modules:
    globals()[m]()
