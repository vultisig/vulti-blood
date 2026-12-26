// For the check only: TEST keys made and opened by Vulti's own Swift, unchanged, under test names of their own.
//   vulti-real-keys make     the three keys, each with its public key beside it, for `ui-keys-probe open`
//   vulti-real-keys open     the keys that `ui-keys-probe make` made
//   vulti-real-keys clean    deletes what this program made: without a profile no other program can
//   vulti-real-keys moved GROUP   the quick key where `ui-keys-probe move` put it, as the AutoFill extension reads it
// Prints yes or no, never a key or a handle.
import CryptoKit
import Foundation

func say(_ what: String, _ yes: Bool) { print("\(what): \(yes ? "yes" : "no")") }

switch CommandLine.arguments.dropFirst().first ?? "" {
case "make":
    let s = KeychainStore(service: "org.vulti.blood.probe.keys.swift")
    if case .found = s.read("public.identity") { print("already made: run `vulti-real-keys clean` first"); exit(1) }
    if case .ready(let id, let place) = IdentityLoader.loadOrCreate(s, vaultHere: false) {
        try s.set("public.identity", try id.publicKey())
        say("Swift made the identity, in the \(place.rawValue)", true)
    } else { say("Swift made the identity", false) }
    if let q = QuickKeyLoader.load(s, create: true) {
        try s.set("public.quick", try q.publicKey())
        say("Swift made the quick key, in the \(q.storage.rawValue)", true)
    } else { say("Swift made the quick key", false) }
    let (blob, key) = try SshDeviceKeys.create(s)
    try s.set("public.ssh", blob)
    try s.set("public.sshpoint", try key.publicKey())
    say("Swift made the SSH key, in the \(key.storage.rawValue)", true)
case "open":
    let s = KeychainStore(service: "org.vulti.blood.probe.keys.blood")
    if case .ready(let id, let place) = IdentityLoader.loadOrCreate(s, vaultHere: true) {
        say("Swift opens Blood's identity, in the \(place.rawValue)", try id.publicKey() == s.get("public.identity"))
        let message = Data("vulti probe".utf8)
        let signature = try P256.Signing.ECDSASignature(derRepresentation: try id.sign(message: message))
        say("and it signs", try P256.Signing.PublicKey(x963Representation: try id.publicKey()).isValidSignature(signature, for: message))
    } else { say("Swift opens Blood's identity", false) }
    if let q = QuickKeyLoader.load(s, create: false) {
        say("Swift opens Blood's quick key, in the \(q.storage.rawValue)", try q.publicKey() == s.get("public.quick"))
    } else { say("Swift opens Blood's quick key", false) }
case "clean":
    // The store's own delete tells nothing, so each item is looked for afterwards.
    let s = KeychainStore(service: "org.vulti.blood.probe.keys.swift")
    if let blob = s.get("public.ssh") { SshDeviceKeys.delete(s, blob: blob); say("the SSH key is gone", SshDeviceKeys.load(s, blob: blob) == nil) }
    let all = [IdentityLoader.enclaveAccount, IdentityLoader.softwareAccount, IdentityLoader.pqAccount, QuickKeyLoader.enclaveAccount,
               QuickKeyLoader.softwareAccount, "public.identity", "public.quick", "public.ssh", "public.sshpoint"]
    all.forEach { s.delete($0) }
    say("its service is empty now", all.allSatisfy { s.get($0) == nil })
case "moved":
    guard let group = CommandLine.arguments.dropFirst(2).first else { print("moved needs the group"); exit(2) }
    let want = KeychainStore(service: "org.vulti.blood.probe.keys.swift").get("public.quick")
    if let q = QuickKeyLoader.load(KeychainStore(service: "org.vulti.blood.probe.keys.shared", accessGroup: group), create: false) {
        say("Swift opens the moved quick key, in the \(q.storage.rawValue)", try q.publicKey() == want)
    } else { say("Swift opens the moved quick key", false) }
default: print("make, open, clean or moved GROUP"); exit(2)
}
