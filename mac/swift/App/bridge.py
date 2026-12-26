#!/usr/bin/env python3
"""Writes BloodBridge.swift: vulti-ffi's functions that Blood answers with the same
parameters, and the conversions between the two sides' types.

  bridge.py <vulti_ffi.swift> [> BloodBridge.swift]      --names: what make-room.py renames

Read from the two generated files, so a field or a parameter that one of them has
and the other has not stops it here. The few functions whose parameters differ are
in BloodCore.swift and BloodObjects.swift by hand (BY_HAND).
"""
import re, sys
from pathlib import Path

here = Path(__file__).resolve().parent
BY_HAND = "passwordHealth breachPrefixes pendingPassword usageLine idFromText planPasswordImport planImportRows openEnrollPart".split()
# A call whose device-key callback is outside has two halves, xBegin and xFinish: openEnrollPart, by hand.
# Methods of an object: BloodObjects.swift or BloodKeys.swift has its class; Vault and UnlockedVault have none yet.
OBJECTS = "loginImport keyShare setupSession reshareSession sshShare sshSignSession hiddenPicture emergencyKey vault unlockedVault".split()
SKIP = ["interfaceVersion", "objectEnd"]
# Types that differ on purpose: BloodCore.swift converts them.
FIELDS_DIFFER = {("Item", "fields"): ("[ItemField]", "[String: String]")}
# The app's name for a type that has another here.
APP = {"FormField": "ItemField"}
def app(kind): return re.sub(r"\w+", lambda m: APP.get(m[0], m[0]), kind)
PLAIN = {"String", "Bool", "Data", "UInt8", "UInt16", "UInt32", "UInt64", "Int32", "Int64"}


def bare(path):
    s = re.sub(r"/\*.*?\*/", "", Path(path).read_text(), flags=re.S)
    return re.sub(r"^\s*///?.*$", "", s, flags=re.M)


def one_line(s): return re.sub(r"\s+", " ", s).strip()


def split(params):
    """`a: T, b: U = x` as [(a, T, default)]."""
    out, depth, piece = [], 0, ""
    for c in params + ",":
        if c == "," and depth == 0:
            if piece.strip():
                name, kind = piece.split(":", 1)
                kind, _, default = kind.partition("=")
                out.append((name.strip(), kind.strip(), default.strip()))
            piece = ""
            continue
        depth += (c in "([") - (c in ")]")
        piece += c
    return out


def functions(s, word):
    """Those at the outermost level: `word` holds the indentation."""
    found = {}
    for name, params, throws, result in re.findall(rf"^{word}(\w+)\(([^{{]*?)\)\s*(throws)?\s*->\s*([^{{\n]+?)\s*\{{", s, re.M):
        if name in found: sys.exit(f"bridge: {name} is there twice")
        found[name] = (split(one_line(params)), bool(throws), result)
    return found


def types(s):
    records, enums = {}, {}
    for kind, name, body in re.findall(r"^\s*public (struct|enum) (\w+)\s*:?[^{\n]*\{(.*?)^(?=\s*public (?:struct|enum|protocol|func|static func)|\s*(?:open|private|fileprivate|public final) |#)", s + "\n#", re.M | re.S):
        if kind == "struct":
            init = re.search(r"public init\((.*?)\)\s*\{", body, re.S)
            if init: records[name] = split(one_line(init[1]))
        else:
            enums[name] = [(c, [f[:2] for f in split(one_line(f or ""))]) for c, f in re.findall(r"^\s*case (\w+)(?:\(([^)]*)\))?\s*(?:=\s*\d+)?\s*$", body, re.M)]
    return records, enums


blood, core = bare(here / "../Sources/VultiBlood/VbMac.swift"), bare(sys.argv[1])
bf, cf = functions(blood, "    public static func "), functions(core, "public func ")
(br, be), (cr, ce) = types(blood), types(core)
# What takes or gives a key share, or another of keys.py's classes, is in BloodKeys.swift.
KEYS = re.compile(r"\b(KeyShare|SetupSession|ReshareSession|SshShare|SshSignSession|HiddenPicture|EmergencyKey)\b")
takes_keys = lambda n: n in cf and any(KEYS.search(k) for k in [p[1] for p in cf[n][0]] + [cf[n][2]])
names = [n for n in bf if not takes_keys(n) and n not in SKIP + BY_HAND and not re.match(rf"({'|'.join(OBJECTS)})[A-Z]", n) and not re.search("(Begin|Finish)$", n)]
if missing := [n for n in names + BY_HAND if n not in cf]: sys.exit(f"bridge: not in vulti_ffi.swift: {missing}")
if "--names" in sys.argv: print(" ".join(names + BY_HAND)); sys.exit()
used = {"toBlood": set(), "toApp": set()}


def convert(way, kind, value):
    """`value`, of the type `kind`, on the other side."""
    if kind in PLAIN: return value
    if kind.endswith("?"):
        inner = convert(way, kind[:-1], "$0")
        return value if inner == "$0" else f"{value}.map {{ {inner} }}"
    if kind.startswith("["):
        if ":" in kind: sys.exit(f"bridge: no conversion for {kind}")
        inner = convert(way, kind[1:-1], "$0")
        return value if inner == "$0" else f"{value}.map {{ {inner} }}"
    if kind not in used[way]:
        used[way].add(kind)
        for f, k, _ in br.get(kind, []):
            if (kind, f) not in FIELDS_DIFFER: convert(way, re.sub(r"[\[\]?]", "", k), "")
        for _, fields in be.get(kind, []):
            for _, k in fields: convert(way, re.sub(r"[\[\]?]", "", k), "")
    return f"{way}({value})"


calls = []
for n in names:
    (bp, _, bres), (cp, throws, cres) = bf[n], cf[n]
    if [p[:2] for p in bp] != [p[:2] for p in cp] or bres != cres: sys.exit(f"bridge: {n} differs: {bp} {bres} / {cp} {cres}")
    sign = ", ".join(f"{p}: {k}" + (f" = {d}" if d else "") for p, k, d in cp)
    args = ", ".join(f"{p}: {convert('toBlood', k, p)}" for p, k, _ in cp)
    rust = f"rust{n[0].upper()}{n[1:]}(" + ", ".join(f"{p}: {p}" for p, _, _ in cp) + ")"
    if bres in PLAIN or convert("toApp", bres, "x") == "x": body = f"try VBMac.{n}({args})"
    elif bres[-1] in "?]": body = convert("toApp", bres, f"try VBMac.{n}({args})")
    else: body = f"{convert('toApp', bres, f'try VBMac.{n}({args})')}".replace("toApp(try ", "try toApp(")
    if throws:
        calls.append(f"public func {n}({sign}) throws -> {cres} {{\n    try BloodCore.answer(\"{n}\", {{ {body} }}, else: {{ try {rust} }})\n}}")
    else:
        calls.append(f"public func {n}({sign}) -> {cres} {{\n    BloodCore.answer(\"{n}\", {{ {body} }}, orElse: {{ {rust} }})\n}}")

# BloodCore.swift's own need these too.
for way, kind in [("toBlood", "PastPassword"), ("toBlood", "DeviceUses"), ("toApp", "PendingPassword")]: convert(way, kind, "")
conversions = []
for way in ("toBlood", "toApp"):
    for t in sorted(used[way]):
        there, here_ = (f"VBMac.{t}", app(t)) if way == "toBlood" else (app(t), f"VBMac.{t}")
        if t in br:
            if app(t) not in cr: sys.exit(f"bridge: {t} is no struct of vulti_ffi.swift")
            bk, ck = [f[:2] for f in br[t]], [f[:2] for f in cr[app(t)]]
            parts = []
            for (f, k), (g, j) in zip(bk, ck):
                if (t, f) in FIELDS_DIFFER and FIELDS_DIFFER[t, f] == (k, j) and f == g:
                    parts.append(f"{f}: " + ("bloodFields(v.fields)" if way == "toBlood" else "appFields(v.fields)"))
                elif (f, app(k)) == (g, j): parts.append(f"{f}: {convert(way, k, 'v.' + f)}")
                else: sys.exit(f"bridge: {t}.{f} differs: {k} / {g} {j}")
            if len(bk) != len(ck): sys.exit(f"bridge: {t} has {len(bk)} fields here and {len(ck)} there")
            lines, line = [], ""
            for p in parts:
                if len(line) + len(p) > 120: lines.append(line.rstrip()); line = ""
                line += p + ", "
            lines.append(line.rstrip(", "))
            conversions.append(f"func {way}(_ v: {here_}) -> {there} {{\n    {there}(\n        " + "\n        ".join(lines) + ")\n}")
        elif t in be:
            if t not in ce or [(c, f) for c, f in be[t]] != [(c, f) for c, f in ce[t]]: sys.exit(f"bridge: the cases of {t} differ: {be[t]} / {ce.get(t)}")
            lines = []
            for c, fields in be[t]:
                get = f"(" + ", ".join(f"let {f}" for f, _ in fields) + ")" if fields else ""
                put = f"(" + ", ".join(f"{f}: {convert(way, k, f)}" for f, k in fields) + ")" if fields else ""
                lines.append(f"    case .{c}{get}: .{c}{put}")
            conversions.append(f"func {way}(_ v: {here_}) -> {there} {{\n    switch v {{\n" + "\n".join(lines) + "\n    }\n}")
        else: sys.exit(f"bridge: what is {t}?")

print("// Written by mac/swift/App/bridge.py. Do not edit. NEVER COMPILED (../README.md).\n//\n"
      f"// {len(names)} of vulti-ffi's functions under their own names, answered by Blood; BloodCore.swift says\n"
      "// what happens when a call fails, and has the functions that are not one to one.\n"
      "// The conversions copy every field; a String or Data they make cannot be wiped.\n#if VULTI_BLOOD\nimport Foundation\n")
print("\n\n".join(calls)); print("\n// MARK: conversions\n"); print("\n\n".join(conversions)); print("#endif")
