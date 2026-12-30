#!/usr/bin/env python3
"""stubs.py PIN.kt APP.kt CALLS OUT_DIR: which of UniFFI's symbols the watch's library answers, and how.

PIN.kt: vulti_ffi.kt of 3f6bfc16, which android/bindings/generate.py is written for. APP.kt: the released app's own, the same file or a later
version's (26.9). CALLS: the calls the watch reaches (checks/wear/reach.py). First, each of them, with every type it takes or gives, must be the
same text in both files, checksum included: only then is what was made for the one right for the other. Any difference stops this program.
Every symbol of APP.kt is exported, as JNA looks each one up when the app starts:
  OUT_DIR/absent.h   renames what PIN has and the watch does not call, so that the linker leaves out what nothing reaches
  OUT_DIR/absent.c   those of APP answered in their place by a panic that names the call (InternalException in Kotlin, never a crash), and APP's checksums
  OUT_DIR/wanted     APP's symbols

stubs.py --same PIN.kt APP.kt: prints every call that is the same in both files, for a library of tests that answers the phone's too."""
import re, sys
sys.excepthook = lambda t, e, b: print(f"stubs: {e}" if t.__name__ == "Differs" else __import__("traceback").format_exception(t, e, b), file=sys.stderr)
from pathlib import Path
ALL = sys.argv[1] == "--same"
if ALL: sys.argv.pop(1)
pin, app = Path(sys.argv[1]).read_text(), Path(sys.argv[2]).read_text()
calls, out = (set(), None) if ALL else (set(Path(sys.argv[3]).read_text().split()), Path(sys.argv[4]))
class Differs(Exception): pass
def die(s): raise Differs(s)
C = {"RustBuffer.ByValue": "Buf", "Long": "uint64_t", "Int": "uint32_t", "Byte": "uint8_t", "Short": "uint16_t", "Unit": "void", "Float": "float", "Double": "double"}
symbols = lambda kt: {s: (p, r) for s, p, r in re.findall(r"external fun ((?:uniffi|ffi)_vulti_ffi_\w+)\(([^)]*)\)\s*:\s*([\w.]+)", kt)}
sums = lambda kt: dict(re.findall(r"lib\.(uniffi_vulti_ffi_checksum_\w+)\(\) and 0xFFFF\) != (\d+)", kt))
P, A, PS, AS = symbols(pin), symbols(app), sums(pin), sums(app)
if set(re.findall(r"external fun (\w+)\(", app)) != set(A): die("symbols not read")
version = lambda kt: re.search(r"bindings_contract_version = (\d+)", kt)[1]
if version(pin) != version(app): die("another contract of UniFFI's")
FN = "uniffi_vulti_ffi_fn_"
if gone := {c for c in calls if FN + c not in A or FN + c not in P}: die(f"not in both: {sorted(gone)}")

# ---- the calls and their types, in both files
def block(kt, head):
    """The text from the line that matches to its closing brace or, for a declaration without one, to its end."""
    m = re.search(head, kt, re.M)
    if not m: return None
    rest = kt[m.start():]; end = re.search(r"^[})].*$", rest, re.M)
    return rest[:end.end()]
def around(kt, sym):
    """The Kotlin that makes the call."""
    at = kt.index(f"UniffiLib.{sym}("); start = max(kt.rfind("fun `", 0, at), kt.rfind("constructor(", 0, at))
    return kt[start:kt.index("_status)", at) + 8]
def text(kt, name):
    """A converter with the class it is for."""
    t = name.removeprefix("Type"); parts = [block(kt, rf"^(?:public )?object FfiConverter{name}\b")]
    parts += [block(kt, rf"^{k} {t}\b") for k in ("data class", "enum class", "sealed class", "open class")]
    return [p for p in parts if p]
def same(c):
    """The types of the call, when it and all of them are the same in both; stops where they are not."""
    s = FN + c; seen = set()
    if P[s] != A[s] or around(pin, s) != around(app, s): die(f"{c}: another call in the app")
    k = s.replace("_fn_", "_checksum_")
    if PS.get(k) != AS.get(k) or k not in PS: die(f"{c}: another checksum")
    todo = re.findall(r"FfiConverter(\w+)\.", around(pin, s))
    while todo:
        n = todo.pop()
        if n in seen: continue
        a, b = text(pin, n), text(app, n)
        if not a or a != b: die(f"the type {n} is not the same in the app")
        seen.add(n)
        # What an object can do is not its bytes: a class's methods are calls of their own.
        if not any(x.startswith("open class") for x in a): todo += [m for x in a for m in re.findall(r"FfiConverter(\w+)", x) if m != n]
    return seen
for n, head in (("VultiException", r"^sealed class VultiException\b"), ("its converter", r"^(?:public )?object FfiConverterTypeVultiError\b")):
    if not block(pin, head) or block(pin, head) != block(app, head): die(f"{n} is not the same in the app")

if ALL:
    for c in sorted(s.removeprefix(FN) for s in P if s in A and re.match(FN + "(func|method|constructor)_", s) and "keyprovider_" not in s):
        try: same(c); print(c)
        except Differs: pass
    sys.exit()
seen = set().union(*(same(c) for c in sorted(calls)))

# ---- what is written
keep = lambda s: s in A and not (s.startswith(FN) and re.match(r"(func|method|constructor)_", s.removeprefix(FN)) and s.removeprefix(FN) not in calls) and "_checksum_" not in s
h = ["/* Written by wear/stubs.py. */"] + [f"#define {s} vw_real_{s.removeprefix(FN)}" for s in sorted(P) if not keep(s)]
c = ["/* Written by wear/stubs.py: do not edit. */", '#include "vu.h"', "#include <stdlib.h>"]; n = 0
for s, (params, ret) in sorted(A.items()):
    if s in AS: c.append(f"EXPORT uint32_t {s}(void) {{ return {AS[s]}; }}"); continue
    if keep(s) and s in P: continue
    short = s.removeprefix(FN); types = [q.split(":")[1].strip() for q in params.split(",") if q.strip()]
    if not types or types[-1] != "Pointer": die(f"{s}: no status last: {types}")
    n += 1; args = [f"{C[t]} a{i}" for i, t in enumerate(types[:-1])]
    # What the call was given is its own to end, as in a real one: a buffer, or a method's object.
    drop = " ".join(f"buf_free(a{i});" if C[t] == "Buf" else f"obj_drop(a{i});" if i == 0 and short.startswith("method_") else f"(void)a{i};" for i, t in enumerate(types[:-1]))
    r = C[ret]; back = "" if r == "void" else " Buf none = {0, 0, 0}; return none;" if r == "Buf" else " return 0;"
    c.append(f'EXPORT {r} {s}({", ".join(args + ["Status *st"])}) {{ {drop} panic(st, "{short}", "not in the watch\'s library");{back} }}')
(out / "absent.h").write_text("\n".join(h) + "\n"); (out / "absent.c").write_text("\n".join(c) + "\n"); (out / "wanted").write_text("\n".join(sorted(A)) + "\n")
print(f"stubs: {len(A)} symbols; {len(calls)} calls answered, the same with {len(seen)} types in both files; {n} refused")
