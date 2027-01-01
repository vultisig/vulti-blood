#!/usr/bin/env python3
"""A share's id, epoch and vault key, asked of the library once and kept with the Swift object; and the two bounds of a
co-signer's id, constants of the core, once for the program.

  watch/kept-facts.py <vulti_ffi.swift>      rewrites the watch's copy of the wrapper in place

Why: each of these calls borrows the whole share, and wipes after it; the app reads the id and the epoch again and again
(Cosigner.swift's `id` and `epoch`). All three are public and fixed once a share is made. They are asked for at the first
reading, so a share whose facts nobody reads costs nothing more. From the Wear OS session's wear/same.c.

One thing differs from the wrapper without this: a share that a trap has lost still tells a fact that was read before,
as the released app's does. mac/swift/DropIn/vulti_ffi.swift stays as it is. It stops, writing nothing, when the file is
not shaped as it expects.
"""
import re, sys

FACTS = (("deviceId", "UInt8"), ("epoch", "UInt32"), ("vaultPublicKey", "Data"))
BOUNDS = (("cosignerFirstId", "keptFirstId"), ("cosignerLastId", "keptLastId"))
HEAD = """
    /// Written by watch/kept-facts.py: public, and fixed once the share is made.
    private let factsLock = NSLock()
    private var keptDeviceId: UInt8?, keptEpoch: UInt32?, keptVaultPublicKey: Data?
    @inline(__always) private func kept<T>(_ fact: inout T?, _ ask: () -> T) -> T {
        if let v = fact { return v }
        let v = ask(); fact = v
        return v
    }
"""


def rewrite(text):
    if "watch/kept-facts.py" in text: return None
    m = re.search(r"^(?:public )?final class KeyShare: .*?^}\n", text, re.M | re.S)
    if not m: raise ValueError("no class KeyShare")
    body = m[0]
    body, n = re.subn(r"(    let object: BloodObject\n)", lambda k: k[1] + HEAD, body, count=1)
    if n != 1: raise ValueError("KeyShare has no `object`")
    for name, kind in FACTS:
        body, n = re.subn(r"(    (?:public )?func %s\(\) -> %s \{\n)        (Blood\.must\(\"KeyShare\.%s\"\) \{ .* \})\n    \}\n" % (name, kind, name),
                          lambda k: k[1] + "        factsLock.lock(); defer { factsLock.unlock() }\n        return kept(&kept%s) { %s }\n    }\n" % (name[0].upper() + name[1:], k[2]), body)
        if n != 1: raise ValueError(f"KeyShare.{name} is not as expected")
    text = text[:m.start()] + body + text[m.end():]
    for name, kept in BOUNDS:
        # Swift makes a global once, at its first reading, whichever thread comes first.
        text, n = re.subn(r"^((?:public )?func %s\(\) -> UInt8 \{\n)    (Blood\.must\(\"%s\"\) \{ .* \})\n\}\n" % (name, name),
                          lambda k: "/// Written by watch/kept-facts.py: a constant of the core.\nprivate let %s: UInt8 = %s\n%s    %s\n}\n" % (kept, k[2], k[1], kept), text, flags=re.M)
        if n != 1: raise ValueError(f"{name} is not as expected")
    return text


def main():
    if len(sys.argv) != 2: sys.exit(__doc__)
    try: new = rewrite(open(sys.argv[1], encoding="utf-8").read())
    except ValueError as e: sys.exit(f"kept-facts: {e}. Nothing was written.")
    if new is None: print("kept-facts: there already"); return
    open(sys.argv[1], "w", encoding="utf-8").write(new); print("kept-facts: three of KeyShare's, and the two bounds of a co-signer's id")


main()
