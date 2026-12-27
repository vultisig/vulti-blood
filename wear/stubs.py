#!/usr/bin/env python3
"""stubs.py VULTI_FFI.kt CALLS OUT_DIR: which of UniFFI's symbols the watch's library answers.

CALLS lists the calls the watch app reaches (checks/wear/reach.py). Every other uniffi_..._fn_func/method/constructor symbol is still exported,
as JNA looks each one up when the app starts, but answers with a panic that names it (InternalException in Kotlin, never a crash):
  OUT_DIR/absent.h   renames the real function, so that the linker leaves out what nothing reaches
  OUT_DIR/absent.c   the ones that answer in its place, with the same C types"""
import re, sys
from pathlib import Path
kt, calls, out = Path(sys.argv[1]).read_text(), set(Path(sys.argv[2]).read_text().split()), Path(sys.argv[3])
C = {"RustBuffer.ByValue": "Buf", "Long": "uint64_t", "Int": "uint32_t", "Byte": "uint8_t", "Short": "uint16_t", "Unit": "void", "Float": "float", "Double": "double"}
syms = re.findall(r"external fun (uniffi_vulti_ffi_fn_((?:func|method|constructor)_\w+))\(([^)]*)\)\s*:\s*([\w.]+)", kt)
have = {short for _, short, _, _ in syms}
if calls - have: sys.exit(f"stubs: not in the Kotlin: {sorted(calls - have)}")
h, c, n = ["/* Written by wear/stubs.py. */"], ['/* Written by wear/stubs.py: do not edit. */', '#include "vu.h"'], 0
for sym, short, params, ret in syms:
    if short in calls: continue
    n += 1; h.append(f"#define {sym} vw_real_{short}")
    types = [q.split(":")[1].strip() for q in params.split(",") if q.strip()]
    if types[-1] != "Pointer": sys.exit(f"stubs: {sym}: no status last: {types}")
    args = [f"{C[t]} a{i}" for i, t in enumerate(types[:-1])]
    # What the call was given is its own to end, as in a real one: a buffer, or a method's object.
    drop = " ".join(f"buf_free(a{i});" if C[t] == "Buf" else f"obj_drop(a{i});" if i == 0 and short.startswith("method_") else f"(void)a{i};" for i, t in enumerate(types[:-1]))
    r = C[ret]; back = "" if r == "void" else " Buf none = {0, 0, 0}; return none;" if r == "Buf" else " return 0;"
    c.append(f'EXPORT {r} {sym}({", ".join(args + ["Status *st"])}) {{ {drop} panic(st, "{short}", "not in the watch\'s library");{back} }}')
(out / "absent.h").write_text("\n".join(h) + "\n"); (out / "absent.c").write_text("\n".join(c) + "\n")
print(f"stubs: {len(syms)} calls, {len(syms) - n} answered, {n} refused")
