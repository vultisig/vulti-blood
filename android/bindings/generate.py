#!/usr/bin/env python3
"""Writes the C between UniFFI's Kotlin and the Blood core.

    generate.py VULTI_FFI.kt OUT.c SCHEMA.toml ... [--status]

Reads the app's own generated vulti_ffi.kt, which is not changed, and the schemas of the Blood library. For each of UniFFI's symbols it writes
the function; a call whose types are one to one with Blood's becomes a table, checked here field by field, by name, order and type: any other
difference stops this program unless calls.c has the call by hand (a function uniffi_vulti_ffi_fn_... there). What Blood does not have
answers with a panic that says so. --status lists each call and how it is answered.

    generate.py VULTI_FFI.kt TWIN_GEN.c --twin      the tables of android/checks/twin.c, from the Kotlin alone
    generate.py VULTI_FFI.kt CASES.kt --cases       values and calls for android/checks/Cases.kt"""
import re, sys, tomllib
from pathlib import Path

args = [a for a in sys.argv[1:] if not a.startswith("--")]
kt, out_file, schemas = Path(args[0]).read_text(), Path(args[1]), args[2:]
hand = (Path(__file__).parent / "calls.c").read_text()
die = lambda s: sys.exit(f"generate: {s}")
snake = lambda s: re.sub(r"(?<!^)([A-Z])", r"_\1", s).lower()
flat = lambda s: s.replace("_", "").lower()

# ------------------------------------------------------------------ Blood's
BT, BF = {}, {}
for p in schemas:
    d = tomllib.loads(Path(p).read_text())
    for n, t in d.get("types", {}).items():
        if n in BT and BT[n] != t: die(f"two types {n}")
        BT[n] = t
    for f in d.get("functions", []):
        if f["name"] in BF: die(f"two functions {f['name']}")
        BF[f["name"]] = f

def btype(s):
    """A schema's type as a tree."""
    s = s.strip(); m = re.fullmatch(r"(\w+)<(.*)>", s)
    if not m: return (s,)
    depth, parts, last = 0, [], 0
    for i, c in enumerate(m[2] + ","):
        if c == "," and depth == 0: parts.append(m[2][last:i]); last = i + 1
        depth += (c == "<") - (c == ">")
    return (m[1], *map(btype, parts))

# ----------------------------------------------------------------- UniFFI's
PRIM = {"Boolean": "bool", "UByte": "u8", "UInt": "u32", "ULong": "u64", "Float": "f32", "Double": "f64", "String": "string", "ByteArray": "bytes"}
OBJECTS = re.findall(r"^open class (\w+): Disposable", kt, re.M)
OBJECTS = [o for o in OBJECTS if not o.endswith("Impl")]
CALLED_BACK = re.findall(r"object uniffiCallbackInterface(\w+)", kt)
def utype(c):
    """A converter's name (FfiConverter...) as a tree: UniFFI builds it of its parts' names."""
    if c in PRIM: return (PRIM[c],)
    if c.startswith("Type"): return (c[4:],)
    for word, k in (("Optional", "optional"), ("Sequence", "list")):
        if c.startswith(word): return (k, utype(c[len(word):]))
    if c.startswith("Map"):
        for k in PRIM:
            if c[3:].startswith(k): return ("map", utype(k), utype(c[3 + len(k):]))
    die(f"no such converter: {c}")

READ = r"FfiConverter(\w+)\.read\(buf\)"
RECORDS, ENUMS, VARIANTS = {}, {}, {}
for n, body in re.findall(r"^(?:public )?object FfiConverterType(\w+)\s*:\s*FfiConverterRustBuffer<\w+>\s*\{(.*?)^\}", kt, re.M | re.S):
    read = body[body.index("override fun read"):body.index("override fun allocationSize")]
    if "values()[buf.getInt() - 1]" in read:
        ENUMS[n] = re.findall(r"^\s*([A-Z][A-Z0-9_]*)[,;(]", re.search(rf"^enum class {n}\b[^{{]*\{{(.*?)^\}}", kt, re.M | re.S)[1], re.M)
    elif "when(buf.getInt())" in read:
        cases = re.split(r"\n\s*\d+ -> ", read)[1:]
        VARIANTS[n] = []
        cls = None
        for c in cases:
            m = re.match(r"(\w+)\.(\w+)", c); cls = m[1]
            decl = re.search(rf"^sealed class {cls}\b.*?\bclass {m[2]}\(([^)]*)\)", kt, re.M | re.S) if re.search(READ, c) else None
            names = re.findall(r"va[lr] `(\w+)`", decl[1]) if decl else []
            types = [utype(t) for t in re.findall(READ, c)]
            if len(names) != len(types): die(f"{n}.{m[2]}: {names} {types}")
            VARIANTS[n].append((m[2], list(zip(names, types))))
    else:
        types = [utype(t) for t in re.findall(READ, read)]
        body = re.search(rf"^data class {n} ?\((.*?)^\)", kt, re.M | re.S)[1]
        names = re.findall(r"^\s*va[lr] `(\w+)`:", body, re.M)
        if len(names) != len(types): die(f"{n}: {names} {types}")
        RECORDS[n] = list(zip(names, types))

# ---------------------------------------------------------------- the tables
TY, FIELDS, CASES, SEEN = [], [], [], {}
K = {"bool": "T_BOOL", "u8": "T_U8", "u32": "T_U32", "u64": "T_U64", "f32": "T_F32", "f64": "T_F64", "string": "T_STR", "bytes": "T_BYTES"}
ERROR = {"VultiError": "MacError"}     # Blood's name where it is another
SAME = lambda a, b: flat(a) == flat(b)

def table(u, b, where):
    """The number of the type that is `u` for UniFFI and `b` for Blood; stops where they differ."""
    if (u, b) in SEEN: return SEEN[u, b]
    no = lambda: die(f"{where}: {u} is {b} in Blood")
    i = len(TY); TY.append(None); SEEN[u, b] = i
    if u[0] in K:
        if u != b: no()
        TY[i] = (K[u[0]], 0, 0)
    elif u[0] in ("optional", "list"):
        if b[0] != u[0]: no()
        TY[i] = ("T_OPT" if u[0] == "optional" else "T_LIST", table(u[1], b[1], where), 0)
    elif u[0] == "map":
        if b[0] != "map": no()
        TY[i] = ("T_MAP", table(u[1], b[1], where), table(u[2], b[2], where))
    elif u[0] in OBJECTS:
        if b != ("u64",): no()
        TY[i] = ("T_OBJ", OBJECTS.index(u[0]), 0)
    else:
        n = u[0]; t = BT.get(b[0])
        if not t or b[0] != ERROR.get(n, n): no()
        def fields(us, bs, w):
            if [flat(x) for x, _ in us] != [flat(x["name"]) for x in bs]: die(f"{w}: the fields differ:\n  {[x for x, _ in us]}\n  {[x['name'] for x in bs]}")
            if any("bit" in x for x in bs): die(f"{w}: bits")
            got = [table(ut, btype(x["type"]), f"{w}.{un}") for (un, ut), x in zip(us, bs)]
            FIELDS.extend(got); return len(FIELDS) - len(got)
        if n in RECORDS:
            if t["kind"] != "record": no()
            TY[i] = ("T_REC", fields(RECORDS[n], t["fields"], n), len(RECORDS[n]))
        elif n in ENUMS:
            if t["kind"] != "enum" or [flat(v["name"]) for v in t["values"]] != [flat(v) for v in ENUMS[n]]: die(f"{n}: the values differ: {ENUMS[n]}")
            TY[i] = ("T_ENUM", len(CASES), len(ENUMS[n])); CASES.extend((v["code"], 0, 0) for v in t["values"])
        else:
            by = {flat(c["name"]): c for c in t["cases"]}
            if t["kind"] not in ("variant", "error") or set(by) != {flat(c) for c, _ in VARIANTS[n]}: die(f"{n}: the cases differ")
            rows = [(by[flat(c)]["tag"], fields(f, by[flat(c)].get("fields", []), f"{n}.{c}"), len(f)) for c, f in VARIANTS[n]]
            TY[i] = ("T_VAR", len(CASES), len(rows)); CASES.extend(rows)
    return i

ERRORS = ["VultiError", "LoginImportError"]
errors = [] if len(args) == 2 else [table((e,), (ERROR.get(e, e),), e) for e in ERRORS]
error_no = {ERROR.get(e, e): i + 1 for i, e in enumerate(ERRORS)}

# ------------------------------------------------------ Blood's functions
def c_args(f):
    """How the C function takes its parameters: 's' a slice, 'x' a number."""
    out = []
    for p in f.get("params", []):
        t, w = btype(p["type"]), p.get("pass")
        if w == "scalars": out += ["x"] * len(BT[t[0]]["fields"])
        elif w not in (None, "raw", "frame", "scalar"): die(f"{f['name']}: pass {w}")
        elif t[0] in ("bool", "u8", "u32", "u64"): out.append("x")
        else: out.append("s")
    return out

lines = []
for n, f in BF.items():
    s = x = 0; a = []
    for k in c_args(f):
        if k == "s": a.append(f"s[{s}].p, s[{s}].n"); s += 1
        else: a.append(f"x[{x}]"); x += 1
    room = -1
    if "room" in f:
        at = [p["name"] for p in f["params"]].index(f["room"]); room = c_args(f)[:at].count("s")
    lines.append(f"static int32_t f_{n}(const Slice *s, const uint64_t *x, uint8_t *o, size_t c) {{ (void)s; (void)x; return vb_mac_{n}({', '.join(a + ['o', 'c'])}); }}")
    lines.append(f"Fn B_{n} = {{f_{n}, \"{n}\", {error_no[f['throws']] if 'throws' in f else ('1' if f.get('ok_tag') == 0 else 0)}, {int(f.get('none') == 'nil')}, {room}, 0}};")
    if f.get("ok_tag") not in (None, 0): die(f"{n}: ok_tag")

# ------------------------------------------------------- UniFFI's symbols
FFI = {"RustBuffer.ByValue": "Buf", "Long": "uint64_t", "Int": "uint32_t", "Byte": "uint8_t", "Short": "uint16_t", "Unit": "void", "Float": "float", "Double": "double", "Pointer": "Status *"}
SYM = re.findall(r"external fun ((?:uniffi|ffi)_vulti_ffi_\w+)\(([^)]*)\)\s*:\s*([\w.]+)", kt)
declared = set(re.findall(r"external fun (\w+)\(", kt))
if {s for s, _, _ in SYM} != declared: die(f"not read: {declared - {s for s, _, _ in SYM}}")
checks = dict(re.findall(r"lib\.(uniffi_vulti_ffi_checksum_\w+)\(\) and 0xFFFF\) != (\d+)", kt))
version = re.search(r"bindings_contract_version = (\d+)", kt)[1]
defined = set(re.findall(r"^EXPORT [^;{]*?\b((?:uniffi|ffi)_vulti_ffi_\w+)\([^;{]*\{", hand + (Path(__file__).parent / "vu.c").read_text(), re.M))
defined |= {f"uniffi_vulti_ffi_fn_func_{n}" for n in re.findall(r"^SEALED\((\w+),", hand, re.M)}
short = {}
status, calls_no = [], 0

def body_of(sym):
    """The converters of the call's arguments, of what it gives back, and its error."""
    at = [m.start() for m in re.finditer(rf"UniffiLib\.{sym}\(", kt)]
    if len(at) != 1: die(f"{sym}: called in {len(at)} places")
    start = kt.rfind("\n    }", 0, at[0]); g = kt.rfind("\nfun ", 0, at[0]); head = kt[max(start, g, kt.rfind("uniffiRustCall", 0, at[0]) - 400):at[0]]
    end = kt.index("_status)", at[0])
    params = [(m[2], utype(m[1])) for m in re.finditer(r"FfiConverter(\w+)\.lower\(`(\w+)`\)", kt[at[0]:end])]
    err = re.findall(r"uniffiRustCall(?:WithError\((\w+)\)|\(\))", head)[-1]
    lift = re.findall(r"return FfiConverter(\w+)\.lift\(", head[head.rfind("fun `"):]) if "fun `" in head else []
    return params, (utype(lift[-1]) if lift else None), err

# ----------------------------------------------------- for android/checks/twin.c
def twin(path):
    """Every call with its types as UniFFI has them, from the Kotlin alone."""
    WT, WF, WC, seen = [], [], [], {}
    def w(u):
        if u in seen: return seen[u]
        i = seen[u] = len(WT); WT.append(None)
        if u[0] in ("bool", "u8"): WT[i] = ("W1", 0, 0)
        elif u[0] in ("u32", "f32"): WT[i] = ("W4", 0, 0)
        elif u[0] in ("u64", "f64"): WT[i] = ("W8", 0, 0)
        elif u[0] in ("string", "bytes"): WT[i] = ("WTEXT", 0, 0)
        elif u[0] == "list": WT[i] = ("WLIST", w(u[1]), 0)
        elif u[0] == "optional": WT[i] = ("WOPT", w(u[1]), 0)
        elif u[0] == "map": WT[i] = ("WMAP", w(u[1]), w(u[2]))
        elif u[0] in OBJECTS: WT[i] = ("WOBJ", OBJECTS.index(u[0]), 0)
        elif u[0] in RECORDS:
            got = [w(t) for _, t in RECORDS[u[0]]]; WT[i] = ("WREC", len(WF), len(got)); WF.extend(got)
        else:
            cases = [[]] * len(ENUMS[u[0]]) if u[0] in ENUMS else [[w(t) for _, t in f] for _, f in VARIANTS[u[0]]]
            rows = []
            for c in cases: rows.append((len(WF), len(c))); WF.extend(c)
            WT[i] = ("WVAR", len(WC), len(rows)); WC.extend(rows)
        return i
    out, names_ = [], []
    RULE = {"constructor_quickstore_rebuild": "REBUILD", "constructor_quickstore_rebuild_with": "REBUILD", "constructor_quickstore_rebuild_ranked": "REBUILD",
            "func_generate_password": "MORE_RANDOM", "method_quickkeymemo_seal": "OWN_ORDER", "method_unlockedvault_reconcile": "LIST_OUT", "func_entry_index": "LIST_IN",
            # Asked from inside a rebuild, which the Rust is in and Blood has not begun: Cases.kt looks at that.
            "method_quickkeymemo_count": "NOT_INSIDE"}
    for sym, params, ret in SYM:
        r = FFI[ret]; types = [q.split(":")[1].strip() for q in params.split(",") if q.strip()]; n = len(types) - 1
        if sym in checks: out.append(f"EXPORT uint32_t {sym}(void) {{ return {checks[sym]}; }}"); continue
        if "contract_version" in sym: out.append(f"EXPORT int32_t {sym}(void) {{ return {version}; }}"); continue
        if "rust_future" in sym: out.append(f"EXPORT void {sym}(void) {{ abort(); }}"); continue
        if "rustbuffer" in sym or "init_callback" in sym: continue
        m = re.fullmatch(r"uniffi_vulti_ffi_fn_(clone|free)_(\w+)", sym)
        own_ = re.fullmatch(r"uniffi_vulti_ffi_fn_method_(devicekeyprovider|identitykeyprovider)_\w+", sym)
        if own_ or (m and m[2] in [c.lower() for c in CALLED_BACK]): out.append(f"EXPORT void {sym}(void) {{ abort(); }}"); continue
        if m: out.append(f"EXPORT {r} {sym}(uint64_t h, Status *s) {{ (void)s; {'return twin_clone(h);' if m[1] == 'clone' else 'twin_free(h);'} }}"); continue
        kind, rest = re.fullmatch(r"uniffi_vulti_ffi_fn_(func|method|constructor)_(\w+)", sym).groups()
        ps, gives, _ = body_of(sym); own = None
        if kind != "func": own = max((o for o in OBJECTS if rest.startswith(o.lower() + "_")), key=len)
        ps = ([("ptr", (own,))] if kind == "method" else []) + ps
        if kind == "constructor": gives = (own,)
        if len(ps) != n: die(f"{sym}: {ps}")
        def how(u): return ("AFOREIGN", int(u[0].startswith("Identity"))) if u[0] in CALLED_BACK else ("AOBJ", OBJECTS.index(u[0])) if u[0] in OBJECTS else ("ARAW", 0) if u == ("string",) else ("ANUM", 0) if u[0] in ("bool", "u8", "u32", "u64") else ("ABUF", w(u))
        g = ("AVOID", 0) if gives is None else how(gives)
        cs = [FFI[t] for t in types[:-1]]; f = [("b" if c == "Buf" else "x") for c in cs]
        out.append(f"static Arg g_{sym}(void *f, Arg *a, Status *s) {{ Arg r; r.b = (Buf){{0, 0, 0}}; (void)a; "
                   + ("" if r == "void" else "r.b = " if r == "Buf" else "r.x = ") + f"(({r} (*)({', '.join(cs + ['Status *'])}))f)({', '.join([f'({c})a[{i}].x' if c != 'Buf' else f'a[{i}].b' for i, c in enumerate(cs)] + ['s'])}); return r; }}")
        out.append(f"static Twin t_{sym} = {{\"{sym}\", {n}, {{{', '.join('{%s, %d}' % how(u) for _, u in ps) or '{0, 0}'}}}, {{{g[0]}, {g[1]}}}, g_{sym}, {RULE.get(sym[20:], 'SAME')}, 0, 0, 0, 0, 0, 0, 0}};")
        sig = ", ".join([f"{c} a{i}" for i, c in enumerate(cs)] + ["Status *s"])
        out.append(f"EXPORT {r} {sym}({sig}) {{ Arg a[] = {{{', '.join(f'{{.{k} = a{i}}}' for i, k in enumerate(f)) or '{.x = 0}'}}}; {'' if r == 'void' else 'return ' if r == 'Buf' else f'return ({r})'}twin(&t_{sym}, a, s){'' if r == 'void' else '.b' if r == 'Buf' else '.x'}; }}")
        names_.append(f"&t_{sym}")
    Path(path).write_text('/* Written by android/bindings/generate.py --twin: do not edit. TESTS ONLY. */\n#include "twin.h"\n#include <stdlib.h>\n'
        + "const Wt WT[] = {" + ", ".join(f"{{{a}, {b}, {c}}}" for a, b, c in WT) + "};\nconst uint16_t WF[] = {" + ", ".join(map(str, WF)) + "};\nconst Wc WC[] = {" + ", ".join(f"{{{a}, {b}}}" for a, b in WC) + "};\n"
        + "const char *const OBJECT[] = {" + ", ".join(f'"{o.lower()}"' for o in OBJECTS) + "};\n" + "\n".join(out) + "\nTwin *const ALL[] = {" + ", ".join(names_) + f"}};\nconst int ALL_N = {len(names_)};\n")
    print(f"generate: twin of {len(names_)} calls", file=sys.stderr)
if "--twin" in sys.argv: twin(args[1]); sys.exit()

# ------------------------------------------------------------ for android/checks
def cases(path):
    """Kotlin that makes a value of each type and calls each call with them (android/checks/Cases.kt has the rest)."""
    KT = {"bool": "Boolean", "u8": "UByte", "u32": "UInt", "u64": "ULong", "f32": "Float", "f64": "Double", "string": "String", "bytes": "ByteArray"}
    camel = lambda s: s[0].lower() + s[1:]
    def ty(u): return KT[u[0]] if u[0] in KT else f"List<{ty(u[1])}>" if u[0] == "list" else f"{ty(u[1])}?" if u[0] == "optional" else f"Map<{ty(u[1])}, {ty(u[2])}>" if u[0] == "map" else u[0]
    def make(u, name):
        k = u[0]
        if k == "list": return f"list(r) {{ {make(u[1], name)} }}"
        if k == "optional": return f"(if (r.odds(3)) null else {make(u[1], name)})"
        if k == "map": return f"map(r, {{ {make(u[1], name + 'Key')} }}) {{ {make(u[2], name)} }}"
        if k in KT: return f"r.{ {'bool': 'flag', 'u8': 'u8', 'u32': 'u32', 'u64': 'u64', 'f32': 'f32', 'f64': 'f64', 'string': 'text', 'bytes': 'bytes'}[k] }(\"{name}\")"
        if k in OBJECTS: return f"r.held<{k}>(\"{k}\")"
        if k in CALLED_BACK: return "r.key()" if k.startswith("Device") else "r.identity()"
        return f"new{k}(r)"
    out = []
    for n, f in RECORDS.items():
        out.append(f"fun new{n}(r: Cases): {n} = r.again<{n}>(\"{n}\") ?: {n}({', '.join(make(t, fn) for fn, t in f)})")
    for n in ENUMS: out.append(f"fun new{n}(r: Cases): {n} = {n}.entries[r.below({n}.entries.size)]")
    for n, cs in VARIANTS.items():
        if n in ERRORS: continue
        out.append(f"fun new{n}(r: Cases): {n} = when (r.below({len(cs)})) {{ " + " ".join(f"{'else' if i == len(cs) - 1 else i} -> {n}.{c}{'(' + ', '.join(make(t, fn) for fn, t in f) + ')' if f else ''};" for i, (c, f) in enumerate(cs)) + " }")
    # What a call gave goes back into the pools, with all that is in it.
    out.append("fun keep(r: Cases, x: Any?) { when (x) {\n    null -> {}\n    is String -> r.texts.add(x)\n    is ByteArray -> r.blobs.add(x)\n    is List<*> -> x.forEach { keep(r, it) }\n    is Map<*, *> -> x.forEach { (k, v) -> keep(r, k); keep(r, v) }")
    for o in OBJECTS: out.append(f"    is {o} -> r.hold(\"{o}\", x)")
    for n, f in RECORDS.items(): out.append(f"    is {n} -> {{ r.record(\"{n}\", x); {' '.join(f'keep(r, x.`{fn}`);' for fn, t in f if t[0] not in ('bool', 'u8', 'u32', 'u64', 'f32', 'f64'))} }}")
    out.append("} }")
    rows = []
    for sym, params, ret in SYM:
        m = re.fullmatch(r"uniffi_vulti_ffi_fn_(func|method|constructor)_(\w+)", sym)
        if not m or m[2].startswith(("devicekeyprovider", "identitykeyprovider")): continue
        ps, gives, _ = body_of(sym); at = kt.index(f"UniffiLib.{sym}("); a = ", ".join(make(t, fn) for fn, t in ps)
        if m[1] == "func": call = re.findall(r"\n.*?fun `(\w+)`\(", kt[:at])[-1]; e = f"`{call}`({a})"
        elif m[1] == "method":
            o = max((o for o in OBJECTS if m[2].startswith(o.lower() + "_")), key=len); call = re.findall(r"\n.*?fun `(\w+)`\(", kt[:at])[-1]; e = f"r.held<{o}>(\"{o}\").`{call}`({a})"
        else:
            o = max((o for o in OBJECTS if m[2].startswith(o.lower() + "_")), key=len)
            if m[2] == o.lower() + "_new": e = f"{o}({a})"
            else: call = re.findall(r"\n.*?fun `(\w+)`\(", kt[:at])[-1]; e = f"{o}.`{call}`({a})"
        rows.append(f"    Row(\"{m[2]}\") {{ r -> {e} }},")
    # In pieces, as a method of the JVM has a largest size.
    parts = [rows[i:i + 40] for i in range(0, len(rows), 40)]
    for i, p in enumerate(parts): out.append(f"private fun rows{i}(): List<Row> = listOf(\n" + "\n".join(p) + "\n)")
    out.append("val ROWS: List<Row> = " + " + ".join(f"rows{i}()" for i in range(len(parts))))
    Path(path).write_text("// Written by android/bindings/generate.py --cases: do not edit. TESTS ONLY.\n@file:OptIn(ExperimentalUnsignedTypes::class)\nimport uniffi.vulti_ffi.*\n\n" + "\n".join(out) + "\n")
    print(f"generate: cases of {len(rows)} calls", file=sys.stderr)
if "--cases" in sys.argv: cases(args[1]); sys.exit()

for sym, params, ret in SYM:
    r = FFI[ret]
    names = [q.split(":") for q in params.split(",") if q.strip()]
    sig = ", ".join(f"{FFI[t.strip()] if t.strip() in FFI else 'void *'}{'' if t.strip() == 'Pointer' else ' '}a{i}" for i, (_, t) in enumerate(names) if t.strip() in FFI) or "void"
    head = f"EXPORT {r} {sym}({sig})"
    if sym in defined: status.append(("by hand", sym)); continue
    st = f"a{len(names) - 1}"
    if sym in checks: lines.append(f"EXPORT uint32_t {sym}(void) {{ return {checks[sym]}; }}"); continue
    if sym.startswith("ffi_vulti_ffi_uniffi_contract"): lines.append(f"EXPORT int32_t {sym}(void) {{ return {version}; }}"); continue
    if sym.startswith("ffi_vulti_ffi_rust_future"): lines.append(f"EXPORT void {sym}(void) {{ abort(); }}   /* no call is async */"); continue
    if m := re.fullmatch(r"uniffi_vulti_ffi_fn_(clone|free)_(\w+)", sym):
        if m[2] in [c.lower() for c in CALLED_BACK]: lines.append(f"{head} {{ (void)a0; panic({st}, \"{m[2]}\", \"made by the app alone\");{' return 0;' if r != 'void' else ''} }}")
        elif m[1] == "clone": lines.append(f"{head} {{ (void){st}; return obj_clone(a0); }}")
        else: lines.append(f"{head} {{ (void){st}; obj_drop(a0); }}")
        continue
    kind, rest = re.fullmatch(r"uniffi_vulti_ffi_fn_(func|method|constructor)_(\w+)", sym).groups()
    own = None
    if kind != "func":
        own = max((o for o in OBJECTS + CALLED_BACK if rest.startswith(o.lower() + "_")), key=len); rest = rest[len(own) + 1:]
    blood = rest if own is None else f"{snake(own)}_{rest}"
    drops = " ".join(f"obj_drop(a{i});" if FFI[t.strip()] == "uint64_t" and i == 0 and own and kind == "method" else f"buf_free(a{i});" if FFI[t.strip()] == "Buf" else f"(void)a{i};" for i, (_, t) in enumerate(names[:-1]))
    zero = "" if r == "void" else " Buf none = {0, 0, 0}; return none;" if r == "Buf" else " return 0;"
    if own in CALLED_BACK or blood not in BF:
        status.append(("missing", sym)); lines.append(f"{head} {{ {drops} panic({st}, \"{blood}\", \"not in the Blood core\");{zero} }}"); continue
    f = BF[blood]; ps, gives, err = body_of(sym); bp = f.get("params", [])
    ps = ([("ptr", (own,))] if kind == "method" else []) + ps
    if kind == "constructor": gives = (own,)
    if [flat(p) for p, _ in ps[kind == "method":]] != [flat(p["name"]) for p in bp[kind == "method":]] or len(ps) != len(bp):
        die(f"{sym}: the parameters differ:\n  {[p for p, _ in ps]}\n  {[p['name'] for p in bp]}")
    if len(ps) != len(names) - 1: die(f"{sym}: {ps} {names}")
    par, given = [], []
    for i, ((pn, ut), b) in enumerate(zip(ps, bp)):
        bt = btype(b["type"]); w = f"{sym}.{pn}"
        if ut[0] in CALLED_BACK: die(f"{w}: the app's object: by hand")
        t = table(ut, bt, w)
        if ut == ("string",): how = "P_STR"
        elif ut == ("bytes",): how = "P_BYTES"
        elif ut[0] in OBJECTS: how = "P_OBJ"
        elif b.get("pass") == "scalars": how = "P_SPREAD"
        elif ut[0] in ("bool", "u8", "u32", "u64"): how = "P_NUM"
        else: how = "P_FRAME"
        par.append(f"{{{how}, {t}}}"); given.append(f"{{.{'b' if FFI[names[i][1].strip()] == 'Buf' else 'x'} = a{i}}}")
    limits = dict(re.findall(r"MOST_(\w+) = (\d+)", (Path(__file__).parent / "vu.h").read_text())); ks = c_args(f)
    for what, n in (("PARAMS", len(ps)), ("SLICES", ks.count("s")), ("NUMBERS", ks.count("x")), ("OBJECTS", sum(u[0] in OBJECTS for _, u in ps))):
        if n > int(limits[what]): die(f"{sym}: {n} {what}, vu.h has room for {limits[what]}")
    want = {"": None, "VultiException": "MacError", "LoginImportException": "LoginImportError"}[err]
    if want and f.get("throws") not in (want, None): die(f"{sym}: throws {f.get('throws')}, not {want}")
    if not want and "throws" in f: status.append(("note: Blood can refuse, the Rust cannot", sym))
    bt = btype(f["result"]); nil = f.get("none") == "nil"; ty = 0
    if gives is None: g = "G_VOID"
    elif gives[0] in OBJECTS and bt == ("u64",): g, ty = "G_OBJ", OBJECTS.index(gives[0])
    elif nil:
        if gives[0] != "optional": die(f"{sym}: none, but {gives}")
        g, ty = "G_OPT", table(gives[1], bt, sym)
    elif bt[0] == "rest": g = {"string": "G_REST_STR", "bytes": "G_REST_BYTES"}[bt[1][0]] if gives == bt[1] else die(f"{sym}: {gives} {bt}")
    elif gives[0] in ("bool", "u8", "u32", "u64"):
        if gives != bt: die(f"{sym}: gives {gives}, Blood {bt}")
        g = "G_NUM"
    else: g, ty = ("G_STR" if gives == ("string",) else "G_BUF"), table(gives, bt, sym)
    calls_no += 1; status.append(("one to one", sym))
    lines.append(f"{head} {{\n    static const Call c = {{&B_{blood}, {len(par)}, {{{', '.join(par) or '{0, 0}'}}}, {g}, {ty}}};\n    Arg a[] = {{{', '.join(given) or '{.x = 0}'}}};\n"
                 f"    {'' if r == 'void' else 'return (' + r + ')'}{'call(&c, a, ' + st + ')'}{'' if r == 'void' else '.b' if r == 'Buf' else '.x'};\n}}".replace("return (Buf)", "return "))
if left := defined - {s for s, _, _ in SYM}: die(f"calls.c has what the Kotlin has not: {left}")

# What calls.c needs of the tables, by name.
for n in re.findall(r"\bTY_(\w+)\b", hand):
    if f"TY_{n}" in short: continue
    u = utype(n); b = {("list", ("bytes",)): ("list", ("bytes",))}.get(u)
    def as_blood(t): return (t[0], *map(as_blood, t[1:])) if t[0] in ("optional", "list", "map") else t
    short[f"TY_{n}"] = table(u, b or as_blood(u), n)
kinds = "".join(f"    KIND_{o} = {i},\n" for i, o in enumerate(OBJECTS))
tys = "".join(f"    TY_{k[3:]} = {v},\n" for k, v in short.items())
out_file.with_suffix(".h").write_text("/* Written by generate.py: do not edit. */\nenum {\n" + kinds + tys + "};\n" + "".join(f"extern Fn B_{n};\n" for n in BF))
wrap = lambda xs, k: "".join("    " + " ".join(xs[i:i + k]) + "\n" for i in range(0, len(xs), k))
out_file.write_text(f'''/* Written by android/bindings/generate.py from the app's vulti_ffi.kt and mac/blood-ffi/schema: do not edit.
 * EXPERIMENT. Nothing ships; no cryptographer has read any of it. */
#include "vu.h"
#include "vb_mac.h"
#include "{out_file.with_suffix(".h").name}"
#include <stdlib.h>
const Ty TY[] = {{
{wrap([f"{{{k}, {a}, {b}}}," for k, a, b in TY], 8)}}};
const uint16_t FIELDS[] = {{
{wrap([f"{x}," for x in FIELDS or [0]], 24)}}};
const Case CASES[] = {{
{wrap([f"{{{a}, {b}, {c}}}," for a, b, c in CASES], 10)}}};
const uint16_t ERRORS[] = {{0, {', '.join(map(str, errors))}}};
''' + "\n".join(lines) + "\n")
from collections import Counter
print(f"generate: {len(SYM)} symbols, {len(TY)} types; calls:", dict(Counter(k for k, _ in status)), file=sys.stderr)
if "--status" in sys.argv: print("\n".join(f"{k}\t{s}" for k, s in status))
