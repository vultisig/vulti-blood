#!/usr/bin/env python3
"""Makes room for BloodCore.swift and BloodBridge.swift in a vulti_ffi.swift: each function it answers
is renamed (totpCode -> rustTotpCode), and without VULTI_BLOOD the old name calls it.

  make-room.py vulti_ffi.swift [--keys] > new.swift

With --keys the classes that hold key shares are renamed too (KeyShare -> RustKeyShare), with the functions
that take or give one: BloodKeys.swift has their names under VULTI_BLOOD_KEYS.

A last step for scripts/build-bindings.sh, as guard-kotlin-handles.sh is for Kotlin.
Twice over the same file is refused. It stops when a function is not there once.
"""
import re, subprocess, sys
from pathlib import Path

NAMES = subprocess.run([sys.executable, Path(__file__).with_name("bridge.py"), sys.argv[1], "--names"],
                       check=True, capture_output=True, text=True).stdout.split()
s = Path(sys.argv[1]).read_text()
if "rustTotpCode" in s: sys.exit("make-room: there is room already")


def rename(names, condition, by):
    global s
    out = [f"\n// Added by mac/swift/App/make-room.py: with {condition}, {by} have these names.\n#if !{condition}"]
    for n in names:
        found = re.findall(rf"^public func {n}\((.*)\)(throws)?\s*->\s*(.*?)\s*\{{$", s, re.M)
        if len(found) != 1: sys.exit(f"make-room: {n} is there {len(found)} times")
        params, throws, result = found[0]
        args = ", ".join(f"{p}: {p}" for p in re.findall(r"(\w+): (?=[\[A-Z])", re.sub(r"\[(String|UInt8): (String|Data)\]", "[X]", params)))
        new = "rust" + n[0].upper() + n[1:]
        s = re.sub(rf"^public func {n}\(", f"public func {new}(", s, flags=re.M)
        out.append(f"public func {n}({params}){' throws' if throws else ''} -> {result} {{ {'try ' if throws else ''}{new}({args}) }}")
    return out


added = rename(NAMES, "VULTI_BLOOD", "BloodCore.swift and BloodBridge.swift") + ["#endif\n"]
if "--keys" in sys.argv:
    classes, functions = (l.split() for l in subprocess.run([sys.executable, Path(__file__).with_name("keys.py"), sys.argv[1], "--names"],
                                                            check=True, capture_output=True, text=True).stdout.splitlines())
    s = re.sub(rf"\b({'|'.join(classes)})\b", r"Rust\1", s)
    added += rename(functions, "VULTI_BLOOD_KEYS", "BloodKeys.swift's classes and functions")
    added += [f"public typealias {c} = Rust{c}" for c in classes] + ["#endif\n"]
sys.stdout.write(s + "\n".join(added))
