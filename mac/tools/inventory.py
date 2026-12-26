#!/usr/bin/env python3
"""What of vulti-ffi's surface the Mac app's Swift calls, and where.

  inventory.py <vulti checkout> <out.tsv> [--json out.json]

Reads the generated bindings (bindings/swift/vulti_ffi.swift) for the surface and
the Swift sources for the calls. There is no Swift compiler here, so a call is
found by name AND by its argument labels, after comments and texts are blanked
and `#if` is evaluated for the platform. A method whose name and labels another
type has too is settled by RECEIVERS below, which a person filled in by reading.
"""
import bisect, json, re, sys
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

def blank(src):
    """Comments and string texts become spaces (newlines kept; \\( ) kept)."""
    out, i, n = [], 0, len(src)
    stack = []            # open strings: (quote, hashes); 'paren' depth entries
    def put(c): out.append(c if c == "\n" else " ")
    mode = "code"; ctx = []
    while i < n:
        c = src[i]
        if mode == "code":
            if src.startswith("//", i):
                while i < n and src[i] != "\n": put(src[i]); i += 1
                continue
            if src.startswith("/*", i):
                d = 0
                while i < n:
                    if src.startswith("/*", i): d += 1; put(" "); put(" "); i += 2; continue
                    if src.startswith("*/", i):
                        d -= 1; put(" "); put(" "); i += 2
                        if d == 0: break
                        continue
                    put(src[i]); i += 1
                continue
            m = re.compile(r'(#*)("""|")').match(src, i)
            if m:
                ctx.append((m.group(1), m.group(2)))
                out.append('"' * 1 + " " * (len(m.group(0)) - 1)); i = m.end(); mode = "str"; continue
            if ctx and isinstance(ctx[-1], int):
                if c == "(": ctx[-1] += 1
                elif c == ")":
                    ctx[-1] -= 1
                    if ctx[-1] == 0:
                        ctx.pop(); out.append(")"); i += 1; mode = "str"; continue
            out.append(c); i += 1
        else:
            h, q = ctx[-1]
            if src.startswith(q + h, i):
                out.append(" " * (len(q + h) - 1) + '"'); i += len(q + h); ctx.pop(); mode = "code"; continue
            if src.startswith("\\" + h + "(", i):
                out.append(" " * (len(h) + 1) + "("); i += len(h) + 2; ctx.append(1); mode = "code"; continue
            if c == "\\" and not h: put(c); put(src[i + 1]); i += 2; continue
            put(c); i += 1
    return "".join(out)

def cond(expr, platform, flags):
    e = expr
    e = re.sub(r"os\((\w+)\)", lambda m: str(m.group(1) == platform), e)
    e = re.sub(r"targetEnvironment\(\w+\)", "False", e)
    e = re.sub(r"canImport\((\w+)\)", lambda m: str(m.group(1) not in {
        "macOS": {"UIKit", "WatchConnectivity", "WatchKit", "CoreNFC", "NearbyInteraction"}}.get(platform, set())), e)
    e = re.sub(r"(swift|compiler)\([^)]*\)", "True", e)
    e = e.replace("&&", " and ").replace("||", " or ").replace("!", " not ")
    e = re.sub(r"\b(?!True|False|and|or|not)[A-Za-z_]\w*\b", lambda m: str(m.group(0) in flags), e)
    return bool(eval(e))

def select(src, platform, flags):
    """Lines not compiled for the platform become empty."""
    out, st = [], []      # st: [parent active, taken, active]
    for line in src.split("\n"):
        s = line.strip()
        if s.startswith("#if "):
            p = st[-1][2] if st else True
            a = p and cond(s[4:], platform, flags); st.append([p, a, a]); out.append("")
        elif s.startswith("#elseif "):
            t = st[-1]; a = t[0] and not t[1] and cond(s[8:], platform, flags); t[1] |= a; t[2] = a; out.append("")
        elif s.startswith("#else"):
            t = st[-1]; t[2] = t[0] and not t[1]; t[1] = True; out.append("")
        elif s.startswith("#endif"):
            st.pop(); out.append("")
        else:
            out.append(line if not st or st[-1][2] else "")
    return "\n".join(out)

def close(s, i):
    d = 0
    for j in range(i, len(s)):
        if s[j] in "([{": d += 1
        elif s[j] in ")]}":
            d -= 1
            if d == 0: return j
    return len(s)

def split(s):
    out, d, cur, angle = [], 0, "", 0
    for k, c in enumerate(s):
        if c in "([{": d += 1
        elif c in ")]}": d -= 1
        if c == "," and d == 0: out.append(cur); cur = ""
        else: cur += c
    if cur.strip(): out.append(cur)
    return out

def params(sig):
    r = []
    for p in split(sig):
        name, _, ty = p.partition(":")
        r.append((name.split()[0], ty.split("=")[0].strip() if "=" in ty else ty.strip(), "=" in ty))
    return r

def labels(args):
    return [m.group(1) if (m := re.match(r"\s*`?([A-Za-z_]\w*)`?\s*:(?!:)", a)) else "_" for a in split(args)]

def fits(sig, got):
    i = 0
    for name, _, dflt in sig:
        if i < len(got) and got[i] == name: i += 1
        elif not dflt: return False
    return i == len(got)

def surface(root):
    raw = (root / "bindings/swift/vulti_ffi.swift").read_text()
    s = blank(raw)
    items = []
    line = lambda i: s.count("\n", 0, i) + 1
    for m in re.finditer(r"^(?:public )?(func|struct|enum|protocol)\s+(\w+)(?=(?:.*Swift\.Error)?)|^open class (\w+)|^extension", s, re.M):
        kind, name = (m.group(1), m.group(2)) if m.group(1) else ("class", m.group(3))
        if s.startswith("enum", m.start()) and "Swift.Error" not in s[m.end():s.index("{", m.end())]: continue
        if m.group(1) in ("func", "struct", "protocol") and not s.startswith("public", m.start()): continue
        if not name or name.startswith("FfiConverter") or name.startswith("uniffi"): continue
        if kind == "func":
            a = s.index("(", m.end()); b = close(s, a)
            tail = s[b + 1:s.index("{", b)]
            items.append(dict(kind="function", owner="", name=name, params=params(s[a + 1:b]),
                throws="throws" in tail, result=(tail.split("->")[1].strip() if "->" in tail else ""), at=line(m.start())))
            continue
        b0 = s.index("{", m.end()); b1 = close(s, b0); body = s[b0:b1]
        if kind == "protocol":
            if name.endswith("Protocol"): continue
            for f in re.finditer(r"\bfunc (\w+)\(", body):
                a = f.end() - 1; e = close(body, a); nl = body.find("\n", e)
                items.append(dict(kind="callback", owner=name, name=f.group(1), params=params(body[a + 1:e]),
                    throws="throws" in body[e:nl], result=body[e:nl].split("->")[-1].strip() if "->" in body[e:nl] else "", at=line(b0 + f.start())))
            continue
        if kind == "class":
            if name.endswith("Impl"): continue
            items.append(dict(kind="object", owner="", name=name, params=[], throws=False, result="", at=line(m.start())))
            for f in re.finditer(r"^(public convenience init|public static func `?(\w+)`?|open func `?(\w+)`?)\s*\(", body, re.M):
                a = f.end() - 1; e = close(body, a); tail = body[e + 1:body.index("{", e)]
                k = "method" if f.group(3) else "constructor"
                items.append(dict(kind=k, owner=name, name=f.group(3) or f.group(2) or "init", params=params(body[a + 1:e]),
                    throws="throws" in tail, result=(tail.split("->")[1].strip() if "->" in tail else (name if k == "constructor" else "")), at=line(b0 + f.start())))
            continue
        if kind == "struct":
            fields = re.findall(r"^    public var (\w+): (.*)$", body, re.M)
            items.append(dict(kind="record", owner="", name=name, params=[(a, b.strip(), False) for a, b in fields], throws=False, result="", at=line(m.start())))
        else:
            cases = re.findall(r"^    case (\w+)", body, re.M)
            items.append(dict(kind="error" if name.endswith("Error") else "enum", owner="", name=name,
                params=[(c, "", False) for c in cases], throws=False, result="", at=line(m.start())))
    return items

# Read by hand: "Type.method" -> regex the receiver (the text left of the dot) must match.
RECEIVERS = {}
rfile = Path(__file__).with_name("receivers.json")
if rfile.exists(): RECEIVERS = json.loads(rfile.read_text())

def sources(root, which):
    ap = root / "apple"
    g = lambda *ds: sorted(p for d in ds for p in (ap / d).rglob("*.swift"))
    core, ui, ext = g("Shared/Core"), g("Shared/UI"), g("Shared/Extension")
    return {
        "app": core + ui + g("Mac"), "macautofill": core + g("MacAutoFill"),
        "safari": g("SafariExtension"), "helpers": g("NativeHost", "MCP", "Helpers"),
        "harness": g("Harness"),
        "ios": core + ui + ext + g("Phone", "PhoneWatch", "AutoFill", "ShareAction"),
        "watch": g("Watch", "PhoneWatch") + [ap / "Shared/Core" / f for f in
            "Async Connection Cosigner CosignLink CosignWatch Identity TotpWire Wire Words".split() for f in [f + ".swift"]],
    }[which]

_blank = {}
def text(p):
    if p not in _blank: _blank[p] = blank(p.read_text())
    return _blank[p]

def scan(root, files, platform, items, flags):
    """One pass over the identifiers of each file, looked up by name."""
    hits, own, amb = {}, {}, []
    funcs, inits, statics, types, methods = {}, {}, {}, set(), {}
    for it in items:
        k = it["kind"]
        if k == "function": funcs[it["name"]] = it
        elif k == "constructor":
            if it["name"] == "init": inits.setdefault(it["owner"], []).append(it)
            else: statics[(it["owner"], it["name"])] = it
        elif k == "method": methods.setdefault(it["name"], []).append(it)
        elif k != "callback": types.add(it["name"])
    for p in files:
        s = select(text(p), platform, flags)
        rel = str(p.relative_to(root)); lines = s.split("\n")
        starts = [0]
        for l in lines: starts.append(starts[-1] + len(l) + 1)
        ln = lambda i: bisect.bisect_right(starts, i)
        def add(key, i): hits.setdefault(key, []).append(f"{rel}:{ln(i)}")
        call = lambda j: labels(s[j + 1:close(s, j)]) if s[j:j + 1] == "(" else None
        for m in re.finditer(r"[A-Za-z_]\w*", s):
            n, i, j = m.group(0), m.start(), m.end()
            dot = s[i - 1:i] == "."
            if not dot and n in types: add(n, i)
            if not dot and n in inits and s[j:j + 1] == "(":
                got = call(j)
                for it in inits[n]:
                    if fits(it["params"], got): add(n + ".init", i)
            if not dot and s[j:j + 1] == "." and (f := re.compile(r"\w+").match(s, j + 1)):
                if (n, f.group(0)) in statics: add(n + "." + f.group(0), i)
            if not dot and n in funcs:
                it = funcs[n]
                if s[max(0, i - 5):i] == "func ": own.setdefault(n, []).append(f"{rel}:{ln(i)}")
                elif re.search(r"\b(let|var|case|class|struct|enum)\s+$", s[max(0, i - 8):i]): pass
                elif s[j:j + 1] == "(":
                    if fits(it["params"], call(j)): add(n, i)
                elif re.search(r"[(,:]\s*$", s[max(0, i - 3):i]) and re.match(r"\s*[),]", s[j:j + 3]):
                    amb.append((n, f"{rel}:{ln(i)}", "REF " + lines[ln(i) - 1].strip()))
            if dot and n in methods and s[j:j + 1] == "(":
                got = call(j); left = s[max(0, i - 61):i - 1].split("\n")[-1]; where = f"{rel}:{ln(i)}"
                for it in methods[n]:
                    if not fits(it["params"], got): continue
                    key = f"{it['owner']}.{n}"; r = RECEIVERS.get(key)
                    if r is None: amb.append((key, where, lines[ln(i) - 1].strip()))
                    elif re.search(r, left) or (".swift" in r and re.search(r, where)): hits.setdefault(key, []).append(where)
    return hits, own, amb

TARGETS = [("app", "macOS"), ("macautofill", "macOS"), ("safari", "macOS"), ("helpers", "macOS"),
           ("harness", "macOS"), ("ios", "iOS"), ("watch", "watchOS")]

def one(a):
    root, w, plat, items = a
    return scan(root, sources(root, w), plat, items, {"VULTI_RUST", "DEBUG"})

if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    items = surface(root)
    with Pool(4) as pool: rs = pool.map(one, [(root, w, p, items) for w, p in TARGETS], chunksize=1)
    res = dict(zip([w for w, _ in TARGETS], rs))
    Path(sys.argv[2]).write_text(json.dumps(dict(items=items, hits={w: r[0] for w, r in res.items()},
        own={w: r[1] for w, r in res.items()}, amb={w: r[2] for w, r in res.items()}), indent=1))
    print(Counter(i["kind"] for i in items))
    for w, r in res.items(): print(w, len(r[0]), "ambiguous", len(r[2]))
