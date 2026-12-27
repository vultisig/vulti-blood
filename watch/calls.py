#!/usr/bin/env python3
"""The calls the watch app makes into the core, and whether the Blood library has each.

  watch/calls.py <checkout of vulti> [--list] [--header vb_mac.h] [--lib libvulti_blood.a]

Reads the Swift files that apple/project.yml gives the target VultiWatch, finds in them the
names of the core's Swift interface (taken from mac/swift/DropIn/vulti_ffi.swift, which has
UniFFI's names), follows each through the wrapper to the library's C functions (vb_mac_*)
and checks that the header declares each and, with --lib, that the library defines each.

A method is counted as called when a file names its class and has `.method(`: Swift's types
are not resolved, so this can count one too many (CryptoKit's `.seal(`), never one too few.
Exit 1 if a call is missing or is one the wrapper stops the app for ("not here yet").
"""
import re, subprocess, sys
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parent
args = sys.argv[1:]
show = "--list" in args
def opt(name, default):
    return Path(args[args.index(name) + 1]) if name in args else default
header = opt("--header", root / "mac/swift/Sources/CVbMac/vb_mac.h")
lib = opt("--lib", None)
positional = [a for i, a in enumerate(args) if not a.startswith("--") and (i == 0 or args[i - 1] not in ("--header", "--lib"))]
if not positional: sys.exit(__doc__)
app = Path(positional[0]).resolve()
wrapper = (root / "mac/swift/DropIn/vulti_ffi.swift").read_text()


def target_sources(yml, target):
    """The Swift files of one target: no YAML library is needed for this file's shape."""
    lines = yml.splitlines()
    start = next(i for i, l in enumerate(lines) if l == f"  {target}:")
    out, on = [], False
    for l in lines[start + 1:]:
        if re.match(r"  \S", l): break
        if l.strip() == "sources:": on = True; continue
        if on and re.match(r"    \S", l): break
        if not on: continue
        m = re.match(r"\s+- (?:path: )?(\S+)$", l)
        if m: out.append(m.group(1))
    files = []
    for s in out:
        p = (app / "apple" / s).resolve()
        if p.is_dir(): files += sorted(p.rglob("*.swift"))
        elif p.suffix == ".swift" and "bindings" not in p.parts: files.append(p)
    return files


def blocks(text, pattern):
    """(match, body) for each declaration `pattern` finds, the body by counting braces."""
    for m in re.finditer(pattern, text, flags=re.M):
        i = text.index("{", m.end() - 1); depth, j = 0, i
        while True:
            c = text[j]
            if c == "{": depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0: break
            j += 1
        yield m, text[i:j + 1]


# The wrapper: what the app sees (before VbMac.swift) and the generated calls (after).
cut = wrapper.index("// ---- VbMac.swift")
face, generated = wrapper[:cut], wrapper[cut:]
c_of = {}       # VBMac's function -> the C functions it calls
for m, body in blocks(generated, r"^    public static func (\w+)\([^{]*\{"):
    c_of[m.group(1)] = sorted(set(re.findall(r"\bvb_mac_\w+", body)))


def reach(body):
    names = set()
    for f in re.findall(r"\bVBMac\.(\w+)\(", body): names.update(c_of.get(f, [f"?{f}"]))
    return sorted(names), bool(re.search(r"\bnotYet\(|not here yet", body))


api = {}        # "name" or "Class.member" -> (C functions, not yet)
classes = {}
for m, body in blocks(face, r"^public func (\w+)\([^{]*\{"):
    api[m.group(1)] = reach(body)
for m, body in blocks(face, r"^(?:public (?:final )?class|extension) (\w+)[^{]*\{"):
    cls = m.group(1); classes.setdefault(cls, {})
    for f, fbody in blocks(body, r"^    public (?:static |convenience )*(?:func (\w+)|(init))\([^{]*\{"):
        member = f.group(1) or "init"
        static = "static" in f.group(0) or member == "init"
        classes[cls][member] = (static, reach(fbody))

sources = target_sources((app / "apple/project.yml").read_text(), "VultiWatch")
def code(p):
    t = re.sub(r"/\*.*?\*/", "", p.read_text(), flags=re.S)
    return re.sub(r"//[^\n]*", "", t)
text = {p: code(p) for p in sources}
both = "\n".join(text.values())

used = {}
for name, r in api.items():
    if re.search(rf"(?<![.\w]){name}\(", re.sub(rf"func {name}\(", "", both)): used[name] = r
for cls, members in classes.items():
    if not re.search(rf"\b{cls}\b", both): continue
    for member, (static, r) in members.items():
        if member == "init": hit = re.search(rf"(?<![.\w]){cls}\(", both)
        elif static: hit = re.search(rf"\b{cls}\.{member}\(", both)
        else: hit = re.search(rf"\.{member}\(", both)
        if hit: used[f"{cls}.{member}"] = r

declared = set(re.findall(r"\b(vb_mac_\w+)\(", header.read_text()))
defined = None
if lib:
    nm = subprocess.run(["nm", str(lib)], capture_output=True, text=True).stdout
    defined = {l.split()[-1].lstrip("_") for l in nm.splitlines() if " T " in l}

missing = 0
functions = set()
for name in sorted(used):
    cs, not_yet = used[name]
    functions.update(cs)
    bad = [c for c in cs if c not in declared or (defined is not None and c not in defined)]
    if not_yet or bad or not cs: missing += 1
    if show or not_yet or bad or not cs:
        note = " NOT HERE YET (the wrapper stops the app)" if not_yet else " MISSING: " + " ".join(bad) if bad else " NO C FUNCTION FOUND" if not cs else ""
        print(f"{name:32} {' '.join(c.removeprefix('vb_mac_') for c in cs)}{note}")
always = ["vb_mac_object_end", "vb_mac_interface_version"]
for c in always:
    if c not in declared or (defined is not None and c not in defined): missing += 1; print(f"{c} MISSING")
functions.update(always)
print(f"{len(sources)} Swift files of VultiWatch; {len(used)} calls into the core; "
      f"{len(functions)} C functions with object_end and interface_version; "
      f"header declares {len(declared)}{'' if defined is None else f', library defines {len(defined & declared)} of them'}; missing {missing}")
if show:
    (print("functions:", " ".join(sorted(functions))))
sys.exit(1 if missing else 0)
