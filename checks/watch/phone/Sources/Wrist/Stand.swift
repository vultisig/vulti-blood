// What the released app's CosignOwner.swift stands on, for its messages alone (../../cut.py).
import BloodPhone
import CryptoKit
import Foundation

final class Fake: @unchecked Sendable {
    let mailbox = Mailbox()
    private let lock = NSLock(); private var _sent: [JSON] = [], _closed = false
    var sent: [JSON] { lock.withLock { _sent } }
    var closed: Bool { lock.withLock { _closed } }
    /// The other side: it gets every message, and its answers come back.
    var to: ((JSON) -> [JSON])?
    func send(_ m: JSON) throws {
        lock.withLock { _sent.append(m) }
        for a in to?(m) ?? [] { mailbox.push(a) }
    }
    func next(_ t: String) async throws -> JSON { try await mailbox.next(t) }
    func next(_ f: @escaping (JSON) -> Bool) async throws -> JSON { try await mailbox.next(f) }
    func closeSoon() { lock.withLock { _closed = true } }
    func fail(_ why: String) { lock.withLock { _closed = true } }
}
final class Link: @unchecked Sendable {
    let isOpen = true, peerId: UInt8, peerName = "Al's Mac", channel = Fake()
    var cosignReplies: Mailbox { channel.mailbox }
    init(_ id: UInt8) { peerId = id }
}
struct StoredVault: @unchecked Sendable {
    let share: KeyShare, vault: Vault, deviceId: UInt8, deviceIds: [UInt8] = [1, 2, 3]
    var isDecoy = false
}
enum VaultOps { static func now() -> UInt64 { UInt64(Date().timeIntervalSince1970) } }
enum ShareOps { static func mark(_ b: Data) -> String { Wire.hex(Data(SHA256.hash(data: b)).prefix(8)) } }
typealias CodePieces = TotpWire

/// The messages the watch opened, for a look at each as it was.
enum Heard {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var all: [JSON] = []
    static func note(_ m: JSON) { lock.withLock { if all.count > 5000 { all = [] }; all.append(m) } }
    static func clear() { lock.withLock { all = [] } }
    static func last(_ t: String) -> JSON? { lock.withLock { all.last { $0.t == t } } }
}
func text(_ j: Any?) -> String { j.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys, .fragmentsAllowed]) }.map { String(decoding: $0, as: UTF8.self) } ?? "none" }

/// Under freed.c: a secret whose copies the library must not free.
private let lookFor = dlsym(nil, "wrist_look_for").map { unsafeBitCast($0, to: (@convention(c) (UnsafePointer<UInt8>, Int, UnsafePointer<CChar>) -> Void).self) }
let looking = lookFor != nil
func secret(_ d: Data, _ what: String) { if let lookFor, !d.isEmpty { d.withUnsafeBytes { lookFor($0.bindMemory(to: UInt8.self).baseAddress!, d.count, what) } } }
/// In memory it is there as text, as base64 and as bytes.
func secretBytes(_ d: Data, _ what: String) { secret(d, what); secret(Data(d.base64EncodedString().utf8.prefix(40)), what + ", base64") }
func found() -> (Int, Int) {
    guard let f = dlsym(nil, "wrist_found") else { return (0, 0) }
    var all = 0; let n = unsafeBitCast(f, to: (@convention(c) (UnsafeMutablePointer<Int>) -> Int).self)(&all); return (n, all)
}
func onStack() -> (found: Int, times: Int, deep: Int, registers: Int) {
    var t = 0, d = 0, r = 0
    typealias F = @convention(c) (UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>) -> Int
    let n = dlsym(nil, "wrist_on_stack").map { unsafeBitCast($0, to: F.self)(&t, &d, &r) } ?? 0
    return (n, t, d, r)
}
/// The runs of 12 bytes and more that `a` has and `b` has not at the same place (`other`), or that both have.
func runs(_ a: Data, _ b: Data, same: Bool) -> [Data] {
    let a = [UInt8](a), b = [UInt8](b); var out: [Data] = [], from = 0
    for i in 0...a.count where i == a.count || i >= b.count || (a[i] == b[i]) != same { if i - from >= 12 { out.append(Data(a[from..<i])) }; from = i + 1 }
    return out
}
/// Every string of 16 bytes and more in base64, and where it is.
func numbers(_ v: Any, _ at: String) -> [(String, Data)] {
    if let o = v as? JSON { return o.flatMap { numbers($1, at + "/" + $0) } }
    if let a = v as? [Any] { return a.flatMap { numbers($0, at + "[]") } }
    if let s = v as? String, let d = Data(base64Encoded: s), d.count >= 16 { return [(at, d)] }
    return []
}
/// The vault's secrets, once it is made: each device's share, and its answer to the challenge but for what is random in it. Numbers in both orders.
func secrets(_ v: BloodVault) throws {
    guard looking else { return }
    let k = [v.shareBytes(0), v.shareBytes(1), v.shareBytes(2)], vault = try Vault.fromBytes(bytes: v.vaultBytes), c = try vault.unlockChallenge()
    // What everybody may know, a dealing's numbers too: none of it is looked for.
    let open = try k.map { try KeyShare.fromBytes(bytes: $0) }.map { try $0.publicShares() } + [v.vaultBytes, v.vaultKey]
    var n = 0, m = 0
    for i in 0..<3 {
        // The share is JSON with its numbers in base64: those of it that are not public, as text and as bytes in both orders.
        guard let j = try JSONSerialization.jsonObject(with: k[i]) as? JSON else { check(false, "a share is JSON"); return }
        for (name, d) in numbers(j, "") where !open.contains(where: { $0.range(of: d) != nil || $0.range(of: d.base64EncodedData()) != nil }) {
            n += 1; if verbose { print("looked for: \(name), \(d.count) bytes") }
            // A number of 32 bytes lies in memory on its own, and 16 of its bytes in a row are enough.
            for at in stride(from: 0, through: d.count - 16, by: 8) { let w = d.dropFirst(at).prefix(16); if Set(w).count > 8 { secret(Data(w), "a share"); secret(Data(w.reversed()), "a share, reversed") } }
            secret(Data(d.base64EncodedData().prefix(40)), "a share, base64")
        }
        let s = try KeyShare.fromBytes(bytes: k[i]), a = try s.partialUnlock(challenge: c), b = try s.partialUnlock(challenge: c)
        for r in runs(a, b, same: true) { m += 1; secret(r, "a partial"); secret(Data(r.reversed()), "a partial, reversed"); secret(Data(r.base64EncodedString().utf8.dropFirst(4).prefix(32)), "a partial, base64") }
    }
    check(n >= 3 && m >= 3, "the search has the shares and the partials: \(n), \(m)")
}
