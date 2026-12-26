// What AgentRotation.swift and AgentMCP.swift use of files that need the whole app: a vault in memory by the same
// rules, the clock, and English.
import Foundation

final class Clock: @unchecked Sendable { static let shared = Clock(); var ms: Int64 = 0 }

func tr(_ en: String, _ args: String...) -> String { en }
enum Words { static func inEnglish<T>(_ f: () throws -> T) rethrows -> T { try f() } }
enum FailureText { static func describe(_ e: Error) -> String { "Failed" } }
enum VaultOps {
    static func now() -> UInt64 { UInt64(Clock.shared.ms / 1000) }
    static func newId() -> String { Wire.hex(Wire.random(16)) }
}
struct StorageError: Error { let message: String }
enum ProtocolError: Error { case malformed(String) }
struct Closed: Error {}
struct ChangedMeanwhile: Error {}
public protocol Redacted {}

struct Stored: Sendable { let vaultPublicKey: Data }

actor VaultSession {
    nonisolated let stored: Stored
    /// Another number for each unlock.
    nonisolated let unlock: UInt64
    private nonisolated(unsafe) static var unlocks: UInt64 = 0
    private var all: [Entry]
    private var waiting: [PendingSave] = []
    private var records = 0
    var contents: VaultContents {
        VaultContents(entries: all, pending: waiting.map { var p = $0; p.matches = matching(p); return p }, accepted: 0, dropped: 0)
    }

    init(name: String, entries: [Entry]) { Self.unlocks += 1; unlock = Self.unlocks; stored = Stored(vaultPublicKey: Data(name.utf8)); all = entries; records = name == "B" ? 1000 : 0 }

    /// The same vault unlocked again: what waited still does, each under its own record.
    func carryOn(_ last: VaultSession) async { (waiting, records) = await last.waits }
    private var waits: ([PendingSave], Int) { (waiting, records) }

    private func matching(_ p: PendingSave) -> [String] {
        guard let site = siteOfLogin(host: p.host) else { return [] }
        return all.filter { !$0.deleted && $0.item == nil && $0.file == nil && $0.passkey == nil
            && siteOfLogin(host: $0.host) == site && $0.username.utf8.elementsEqual((p.editOf ?? p.username).utf8) }.map(\.id)
    }

    /// `over`: only over what the vault still has (from 5bd88c5 on; the commits before it never give one).
    func save(_ e: Entry, over read: Entry? = nil) throws {
        if let read, all.first(where: { $0.id == read.id }) != read { throw ChangedMeanwhile() }
        if let i = all.firstIndex(where: { $0.id == e.id }) { all[i] = e } else { all.append(e) }
        settle()
    }

    /// An agent's save for a login that is not there is dropped, as the engine does.
    private func settle() {
        waiting.removeAll { $0.agentChange && matching($0).isEmpty }
    }

    func propose(_ e: Entry) throws -> VaultContents {
        records += 1
        waiting.append(PendingSave(record: "record-\(records)", host: e.host, username: e.username, password: e.password, notes: e.notes,
                                   editOf: e.editOf, secondFactor: nil, keepsPassword: e.keepsPassword, savedAt: e.updatedAt, matches: [], agentChange: e.agentChange))
        settle()
        return contents
    }

    func resolve(_ p: PendingSave, _ how: SaveResolution) throws {
        waiting.removeAll { $0.record == p.record }
        if case .update(let id) = how, let e = all.first(where: { $0.id == id }) {
            var x = e
            if !p.keepsPassword { x.password = p.password }
            if p.editOf != nil { (x.host, x.username) = (p.host, p.username) }
            x.updatedAt = max(VaultOps.now(), e.updatedAt + 1)
            try save(withPasswordHistory(previous: e, edited: x, now: VaultOps.now()))
        }
    }
}
