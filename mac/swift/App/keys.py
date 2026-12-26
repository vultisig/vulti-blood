#!/usr/bin/env python3
"""Writes BloodKeys.swift: the core's classes that hold key shares, held by Blood,
and the functions that take or give one.

  keys.py <vulti_ffi.swift> > BloodKeys.swift
  keys.py <vulti_ffi.swift> --names       the classes and the functions, for make-room.py --keys

They have the core's names, methods and parameters, read from vulti_ffi.swift; each
must be in VbMac.swift with the same ones, or this stops. They are no subclasses of
the core's: a share of Blood's that is given to a function of the Rust's is then an
error of the compiler, and no crash. So a build with them needs ALL functions that
take one. As long as `Vault` and `UnlockedVault` are the Rust's there is none.
"""
import re, sys
from pathlib import Path

here = Path(__file__).resolve().parent
sys.argv, given = [sys.argv[0], sys.argv[1]], sys.argv[2:]
CLASSES = "KeyShare SetupSession ReshareSession SshShare SshSignSession HiddenPicture EmergencyKey".split()
# What the call for an object names it by.
FIRST = dict(KeyShare="share", SetupSession="session", ReshareSession="session", SshShare="share", SshSignSession="session", HiddenPicture="picture", EmergencyKey="key")
# Asked for once, when the object is made: they do not change, and the core's cannot fail.
KEPT = {"KeyShare": "deviceId epoch members hasEmergencyKey isOneDevice sealedKey hasSigningRoot signingEpoch vaultPublicKey".split(),
        "SetupSession": ["members"], "SshShare": ["deviceId", "epoch"], "SshSignSession": ["commitment"], "EmergencyKey": ["epoch", "isHidden"]}
# Not in Blood yet, and what needs a device's key: by hand below.
NOT_HERE = "createVaultUnlocked restoreUnlock sshOpenShare".split()
RECORDS = {"SshKey": "sshKey", "MarkedPicture": "markedPicture"}

bare = lambda p: re.sub(r"^\s*///?.*$", "", re.sub(r"/\*.*?\*/", "", Path(p).read_text(), flags=re.S), flags=re.M)
one = lambda s: re.sub(r"\s+", " ", s).strip()
def split(p):
    out, depth, piece = [], 0, ""
    for c in p + ",":
        if c == "," and depth == 0:
            if piece.strip():
                n, k = piece.split(":", 1); out.append((n.strip(), k.split("=")[0].strip()))
            piece = ""; continue
        depth += (c in "([") - (c in ")]"); piece += c
    return out

blood, core = bare(here / "../Sources/VultiBlood/VbMac.swift"), bare(sys.argv[1])
bf = {n: (split(one(p)), r) for n, p, r in re.findall(r"^    public static func (\w+)\(([^{]*?)\) throws -> ([^{\n]+?) \{", blood, re.M)}
used = set()


def arg(kind, name):
    """The argument for Blood; an object's number is `n<name>`."""
    if kind in CLASSES: return f"n{name.capitalize()}"
    if kind == "[UInt8: Data]": return f"{name}.map {{ .init(device: $0.key, share: $0.value) }}"
    if kind in ("Data", "String", "UInt8", "UInt32", "[Data]"): return name
    sys.exit(f"keys: no conversion for {kind}")


def call(blood_name, own, params, throws, result):
    """The body of a method or function. `own`: the first argument's name, for a method."""
    if blood_name not in bf: sys.exit(f"keys: VbMac.swift has no {blood_name}")
    used.add(blood_name)
    want = ([(own, "UInt64")] if own else []) + [(p, "UInt64" if k in CLASSES else "[PrivateShare]" if k == "[UInt8: Data]" else k) for p, k in params]
    gives = "UInt64" if result in CLASSES else result
    if bf[blood_name] != (want, gives): sys.exit(f"keys: {blood_name} differs: {bf[blood_name]} / {want} {gives}")
    args = ([f"{own}: nSelf"] if own else []) + [f"{p}: {arg(k, p)}" for p, k in params]
    inner = f"try VBMac.{blood_name}({', '.join(args)})"
    if result in RECORDS: inner = f"try {RECORDS[result]}({inner[4:]})"
    for p, k in reversed(params):
        if k in CLASSES: inner = f"try {p}.object.held {{ n{p.capitalize()} in {inner} }}"
    if own: inner = f"try object.held {{ nSelf in {inner} }}"
    how = "try BloodKeys.call" if throws else "BloodKeys.must"
    line = f"{how}(\"{blood_name}\") {{ {inner} }}"
    if result in CLASSES: return f"{'try ' if throws else 'try! '}{result}(number: {line})"
    return line


sig = lambda params: ", ".join(f"{p}: {k}" for p, k in params)
low = lambda c: c[0].lower() + c[1:]
cap = lambda s: s[0].upper() + s[1:]
if "--names" in given:
    # The classes, then on a line of their own the functions that take or give one.
    print(" ".join(CLASSES))
    print(" ".join(n for n, p, _, r in re.findall(r"^public func (\w+)\(([^{]*?)\)\s*(throws)?\s*->\s*([^{\n]+?)\s*\{", core, re.M)
                   if not n.startswith("Ffi") and re.search(rf"\b({'|'.join(CLASSES)})\b", p + " " + r)))
    sys.exit()
out = []
for c in CLASSES:
    start = core.index(f"\nopen class {c}:"); body = core[start:core.index(f"\npublic struct FfiConverterType{c}:", start)]
    found = [("method", n, split(one(p)), bool(t), (r or "Void").strip()) for n, p, t, r in re.findall(r"^open func (\w+)\(([^{]*?)\)\s*(throws)?\s*(?:->\s*([^{\n]+?))?\s*\{", body, re.M)]
    found += [("static", n, split(one(p)), bool(t), r.strip()) for n, p, t, r in re.findall(r"^public static func `?(\w+)`?\(([^{]*?)\)\s*(throws)?\s*->\s*([^{\n]+?)\s*\{", body, re.M)]
    inits = [(split(one(p)), bool(t)) for p, t in re.findall(r"^public convenience init\(([^{]*?)\)\s*(throws)?\s*\{", body, re.M)]
    kept = KEPT.get(c, [])
    lines = [f"public final class {c}: @unchecked Sendable {{", "    fileprivate let object: BloodObject"]
    kinds = {n: r for k, n, _, _, r in found if k == "method"}
    lines += [f"    private let {n}Kept: {kinds[n]}" for n in kept]
    lines += ["", "    /// Takes the object `number` over: it is ended when this goes.", "    fileprivate init(number: UInt64) throws {", f"        let o = BloodObject(number, kind: \"{c}\")"]
    for n in kept:
        name = low(c) + cap(n); used.add(name)
        if bf.get(name) != ([(FIRST[c], "UInt64")], kinds[n]): sys.exit(f"keys: {name} differs: {bf.get(name)}")
        lines.append(f"        {n}Kept = try BloodKeys.call(\"{name}\") {{ try o.held {{ try VBMac.{name}({FIRST[c]}: $0) }} }}")
    lines += ["        object = o", "    }"]
    for params, throws in inits:
        inner = call(low(c) + "New", None, params, throws, "UInt64")
        lines += ["", f"    public convenience init({sig(params)}){' throws' if throws else ''} {{", f"        {'try ' if throws else 'try! '}self.init(number: {inner})", "    }"]
    for kind, n, params, throws, result in found:
        if n in kept: lines += ["", f"    public func {n}() -> {result} {{ {n}Kept }}"]; continue
        body = call(low(c) + cap(n), FIRST[c] if kind == "method" else None, params, throws, result)
        lines += ["", f"    public {'static ' if kind == 'static' else ''}func {n if n != 'open' else '`open`'}({sig(params)}){' throws' if throws else ''} -> {result} {{", f"        {body}", "    }"]
    out.append("\n".join(lines + ["}"]))
functions = []
for n, p, t, r in re.findall(r"^public func (\w+)\(([^{]*?)\)\s*(throws)?\s*->\s*([^{\n]+?)\s*\{", core, re.M):
    params = split(one(p))
    if n.startswith("Ffi") or n in NOT_HERE or not (r in CLASSES or any(k in CLASSES for _, k in params)): continue
    functions.append(f"public func {n}({sig(params)}){' throws' if t else ''} -> {r} {{\n    {call(n, None, params, bool(t), r)}\n}}")
left = [n for n in bf if re.match(rf"({'|'.join(low(c) for c in CLASSES)})[A-Z]", n) and n not in used]
if left: sys.exit(f"keys: VbMac.swift has calls of these objects that no method makes: {left}")
print('''// Written by mac/swift/App/keys.py. Do not edit. NEVER COMPILED (../README.md).
//
// The core's classes that hold key shares, held by Blood: Swift has a number.
// VULTI_BLOOD_KEYS: only for a build in which every function that takes one of them
// is Blood's. There is none yet; keys.py says why.
#if VULTI_BLOOD && VULTI_BLOOD_KEYS
import Foundation
''')
print('''enum BloodKeys {
    /// A call that the core's version can refuse. There is no Rust to ask instead: the
    /// share is in Blood alone. After a trap the object is lost and was not wiped
    /// (BloodObject.use), so the app must lock, as for any error it does not know.
    static func call<T>(_ name: StaticString, _ body: () throws -> T) throws -> T {
        guard BloodCore.usable else { throw VultiError.Other(reason: "Vulti cannot open this vault's keys.") }
        do { return try body() } catch let e as VBMac.MacError {
            throw VultiError(e)
        } catch let trap as VBTrap {
            Log.net("blood: \\(name) trapped, code \\(trap.code)")
        } catch let e as VultiError {
            throw e
        } catch {
            Log.net("blood: \\(name) failed")
        }
        throw VultiError.Other(reason: "Vulti stopped a step that went wrong. Lock and unlock again.")
    }

    /// A call that the core's version cannot refuse. No answer can be made up, so the
    /// app stops; what the library held goes with it.
    static func must<T>(_ name: StaticString, _ body: () throws -> T) -> T {
        guard BloodCore.usable else { fatalError("blood: a library of another version") }
        do { return try body() } catch { fatalError("blood: \\(name) gave no answer") }
    }
}

private extension BloodObject {
    /// As `use`, for an object that must be there.
    func held<T>(_ body: (UInt64) throws -> T) throws -> T {
        guard let r = try use(body) else { throw VultiError.Other(reason: "Vulti no longer holds this key. Lock and unlock again.") }
        return r
    }
}

private func sshKey(_ k: VBMac.SshKey) -> SshKey { SshKey(keyId: k.keyId, publicKey: k.publicKey) }
private func markedPicture(_ m: VBMac.MarkedPicture) -> MarkedPicture { MarkedPicture(rgba: m.rgba, width: m.width, height: m.height) }
''')
print("\n\n".join(out)); print("\n// MARK: functions that take or give one\n"); print("\n\n".join(functions))
print('''
/// The device's key is asked between the two halves.
public func sshOpenShare(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> SshShare {
    let point = try BloodKeys.call("sshOpenShareBegin") { try VBMac.sshOpenShareBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try bloodDeviceKey(key, point)
    return try SshShare(number: BloodKeys.call("sshOpenShareFinish") { try VBMac.sshOpenShareFinish(ownKey: ownKey, sealed: sealed, shared: shared) })
}
#endif''')
