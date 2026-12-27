"""surface.py VULTI_CHECKOUT EXPORTED [DETAIL.tsv]: what the generated Kotlin binding asks of libvulti_ffi.so, and what of it the Blood library has under the same name.
EXPORTED: one vb_mac_ name a line. "Called" is by name in the app's Kotlin (comments and texts out), so it counts too much where two types have a method alike."""
import re, sys
from pathlib import Path
from collections import Counter
v, exported = Path(sys.argv[1]), {l.strip().removeprefix("vb_mac_") for l in open(sys.argv[2]) if l.strip()}
kt = (v / "bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt").read_text()
sym = sorted(set(re.findall(r"\bfun (uniffi_vulti_ffi_\w+|ffi_vulti_ffi_\w+)", kt)))
kinds = Counter("checksum" if "_checksum_" in s else s.split("_fn_")[1].split("_")[0] if "_fn_" in s else "runtime" for s in sym)
print("symbols the binding declares:", len(sym), dict(kinds))
objects = sorted({s.split("_fn_free_")[1] for s in sym if "_fn_free_" in s}, key=len, reverse=True)
print("objects:", len(objects))
def app(which):
    text = ""
    for d in which:
        for f in sorted((v / d).rglob("*.kt")):
            t = re.sub(r"/\*.*?\*/", " ", f.read_text(), flags=re.S); text += re.sub(r'"""(?:.|\n)*?"""', '""', re.sub(r"//[^\n]*", "", t)) + "\n"
    return set(re.findall(r"(\w+)`?\s*\(", text)) | set(re.findall(r"::(\w+)", text))
called = app(["android/vault/src/main/java", "android/vault/src/rust/off", "android/shared"])
camel = lambda s: (lambda p: p[0] + "".join(x[:1].upper() + x[1:] for x in p[1:]))(s.split("_"))
rows, flat = [], {x.replace("_", "") for x in exported}   # UniFFI writes unlockedvault, Blood unlocked_vault
for s in sym:
    m = re.match(r"uniffi_vulti_ffi_fn_(func|method|constructor)_(\w+)", s)
    if not m: continue
    kind, name = m.groups(); obj = "" if kind == "func" else next(o for o in objects if name.startswith(o + "_") or name.startswith(o))
    short = name if kind == "func" else name[len(obj):].lstrip("_")
    pascal = "".join(x.capitalize() for x in obj.split("_"))
    use = camel(short) in called or (kind == "constructor" and short == "new" and (pascal in called or any(p.lower() == obj.replace("_", "") for p in called)))
    rows.append((kind, obj, short, use, (obj + short).replace("_", "") in flat))
for kind in ("func", "constructor", "method", "all"):
    r = [x for x in rows if kind in (x[0], "all")]; c = [x for x in r if x[3]]
    print(f"{kind:12} binding {len(r):4}, same name in Blood {sum(x[4] for x in r):4}; called by the Android app {len(c):4}, of them same name in Blood {sum(x[4] for x in c):4}")
print("in Blood, no such call in the binding:", len(extra := sorted(e for e in exported if e.replace("_", "") not in {(x[1] + x[2]).replace("_", "") for x in rows})), *extra)
if len(sys.argv) > 3:
    with open(sys.argv[3], "w") as f:
        f.write("kind\tobject\tname\tcalled_by_android\tsame_name_in_blood\n")
        for x in rows: f.write("\t".join([x[0], x[1], x[2], "yes" if x[3] else "no", "yes" if x[4] else "no"]) + "\n")
