#!/usr/bin/env python3
"""Every call the watch app makes into the core, read from its Swift, held against the Mac's drop-in.

  calls.py <checkout of vultisig/vulti at 3f6bfc16> [--list] [--drop-in FILE]

The files are those project.yml gives the target VultiWatch. Names come from UniFFI's vulti_ffi.swift:
its functions, classes, records and protocols by name; a class's methods where the watch has an object of it.
A method's name can be Swift's or the app's own too (`open`, `response`): USES says which lines are the core's,
and any other line with such a name after a dot that is not in ELSEWHERE stops this program.
"""
import re, sys
from pathlib import Path

args = sys.argv[1:]
listing = "--list" in args
if listing: args.remove("--list")
root = Path(__file__).resolve().parents[2]
dropin = root / "mac/swift/DropIn/vulti_ffi.swift"
if "--drop-in" in args: i = args.index("--drop-in"); dropin = Path(args[i + 1]); del args[i:i + 2]
app = Path(args[0])
die = lambda s: sys.exit(f"calls: {s}")

core = (app / "bindings/swift/vulti_ffi.swift").read_text()
functions = set(re.findall(r"^public func (\w+)\(", core, re.M)) - {n for n in re.findall(r"^public func (\w+)\(", core, re.M) if n.startswith(("Ffi", "uniffi"))}
classes = [c for c in re.findall(r"^open class (\w+):", core, re.M) if not c.endswith("Impl")]
records = {n for n in re.findall(r"^public (?:struct|enum) (\w+)", core, re.M) if not n.startswith("Ffi") and n != "NoHandle"}
protocols = {"IdentityKeyProvider", "DeviceKeyProvider"}
methods = {}
for c in classes:
    body = core[core.index(f"\nopen class {c}:"):core.index(f"\npublic struct FfiConverterType{c}:")]
    methods[c] = set(re.findall(r"^open func `?(\w+)`?\(", body, re.M)) | {f"{c}.{n}" for n in re.findall(r"^public static func `?(\w+)`?\(", body, re.M)}

yml = (app / "apple/project.yml").read_text()
block = yml[yml.index("\n  VultiWatch:\n    type: application"):]
block = block[:block.index("\n    dependencies:")]
paths = [p.strip() for p in re.findall(r"^      - (?:path: )?([\w./]+)$", block, re.M)]
files = []
for p in paths:
    f = app / "apple" / p
    files += sorted(f.rglob("*.swift")) if f.is_dir() else [f] if f.suffix == ".swift" and "bindings" not in p else []
if len(files) < 14: die(f"only {len(files)} files of the target found")

# What an object of each class the watch has is called in its Swift.
USES = {"KeyShare": r"\b(?:share|self\.share)", "SecureSession": r"\b(?:session|ch\.session)", "SessionResponder": r"\bresponder"}
# The same names on what is not the core's.
ELSEWHERE = [r"Self\.open\(", r"FramedConnection\(stream: open\(\)\)", r"UWBRanging|NISession"]

calls, types, odd = {}, {}, []
held = {c: {m for m in methods[c] if "." not in m} for c in USES}
for f in files:
    name = f.relative_to(app / "apple")
    for i, line in enumerate(f.read_text().splitlines(), 1):
        code = re.sub(r'"(?:\\.|[^"\\])*"', '""', line).split("//")[0]
        at = f"{name}:{i}"
        for w in re.findall(r"(?<![\w.])(\w+)\(", code):
            if w in functions and not re.search(rf"\bfunc {w}\(", code): calls.setdefault(w, []).append(at)
            if w in classes: calls.setdefault(f"{w}.init", []).append(at)
        for c, m in re.findall(r"\b([A-Z]\w+)\.(\w+)\(", code):
            if c in methods and f"{c}.{m}" in methods[c]: calls.setdefault(f"{c}.{m}", []).append(at)
        for w in set(re.findall(r"\b([A-Z]\w+)\b", code)):
            if w in records or w in classes or w in protocols: types.setdefault(w, []).append(at)
        # Of the arguments a method is given, none is told apart: a name after a dot is enough to be looked at.
        for owner, m in re.findall(r"([\w.()]*)\.(\w+)\(", code):
            mine = [c for c, r in USES.items() if m in held[c] and re.search(r + "$", owner)]
            if mine: calls.setdefault(f"{mine[0]}.{m}", []).append(at)
            elif any(m in {x for x in methods[c] if "." not in x} for c in USES) and not any(re.search(e, line) for e in ELSEWHERE): odd.append(f"{at} {line.strip()}")
if odd: die("a core's method's name on something unknown:\n  " + "\n  ".join(odd))

there = dropin.read_text()
bad = []


def answered(call):
    """The drop-in has it, and it is no `missing`."""
    if "." in call:
        c, m = call.split(".")
        bodies = re.findall(rf"^(?:public final class|extension) {c}\b[^\n]*\{{\n(.*?)^\}}", there, re.M | re.S)
        # The memberwise ones of a hand-written part count too.
        pat = r"^    (?:public )?convenience init\(qr|^    public init\(|^    public convenience init\(" if m == "init" else rf"^    public (?:static )?func `?{m}`?\("
        for b in bodies:
            if x := re.search(pat, b, re.M): return "missing(" not in b[x.start():b.find("\n    }\n", x.start())]
        return False
    x = re.search(rf"^public func {call}\(.*?^\}}", there, re.M | re.S)
    return bool(x) and "missing(" not in x[0]


for c in sorted(calls):
    ok = answered(c)
    if not ok: bad.append(c)
    if listing: print(f"| `{c}` | {len(calls[c])} | {', '.join(calls[c])} | {'yes' if ok else 'NO'} |")
for t in sorted(types):
    ok = bool(re.search(rf"^(?:public typealias {t} = |public (?:struct|enum|final class|protocol) {t}\b)", there, re.M))
    if not ok: bad.append(t)
if listing: print("types: " + ", ".join(sorted(types)))
print(f"calls: {len(files)} files; {len(calls)} calls in {sum(map(len, calls.values()))} places, {len(types)} types; {len(bad)} not in the drop-in{': ' + ', '.join(bad) if bad else ''}")
sys.exit(bool(bad))
