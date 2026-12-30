// What the released app's CosignOwner.swift stands on, for its messages alone (../../cut.py).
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
