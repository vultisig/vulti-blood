// The Swift tool layer as a process: one JSON op a line in, one answer a line out (README in src/lib.rs).
import Foundation

final class World: @unchecked Sendable {
    var session: VaultSession?
    var vaults: [String: ([Entry], VaultSession?)] = [:]
    var choice: AgentChoice?
    var yes: Bool?
    var asked: [Any] = []
    /// Every session there was: AgentRotations tells one unlock from the next by where the session is in memory, and
    /// a new one can be where a freed one was. VB_REUSE=1 lets that happen.
    var kept: [VaultSession] = []
}

func hexed(_ s: String) -> Data {
    let u = Array(s.utf8)
    func d(_ c: UInt8) -> UInt8 { c < 58 ? c - 48 : c - 87 }
    return Data(stride(from: 0, to: u.count, by: 2).map { d(u[$0]) << 4 | d(u[$0 + 1]) })
}

func entry(_ o: JSON) -> Entry {
    func s(_ k: String) -> String { o[k] as? String ?? "" }
    func n(_ k: String) -> UInt64 { (o[k] as? NSNumber)?.uint64Value ?? 0 }
    let second = o["second"] as? [String]
    var e = Entry(id: s("id"), host: s("host"), username: s("username"), password: s("password"), notes: s("notes"),
                 quick: o["quick"] as? Bool ?? false, createdAt: n("created"), updatedAt: n("updated"), deleted: o["deleted"] as? Bool ?? false,
                 totp: s("totp").isEmpty ? nil : try! totpFromSecret(secret: s("totp"), issuer: "i", account: "a"),
                 passkey: o["passkey"] as? Bool == true ? Passkey(rpId: "x.example", credentialId: Data([0]), userHandle: Data([0]), userName: "u", privateKey: Data([0])) : nil,
                 passwordHistory: (o["history"] as? [String] ?? []).enumerated().map { PastPassword(password: $1, replacedAt: UInt64(100 - $0)) },
                 item: s("item").isEmpty ? nil : Item(kind: s("item"), title: "t", fields: [:]),
                 loginUrl: o["page"] as? String, retiredAt: n("retired"), secondFactor: second.map { SecondFactor(method: $0[0], detail: $0[1]) },
                 label: s("label"), altHosts: cleanAltHosts(host: s("host"), alt: o["alts"] as? [String] ?? []))
    e.editOf = o["edit"] as? String
    e.keepsPassword = o["keeps"] as? Bool ?? false
    e.agentChange = o["agent"] as? Bool ?? false
    return e
}

func shown(_ e: Entry) -> JSON {
    ["id": e.id, "host": e.host, "username": e.username, "password": e.password, "notes": e.notes, "quick": e.quick,
     "updated": e.updatedAt, "retired": e.retiredAt, "totp": e.totp.map { [$0.secret, $0.issuer, $0.account] } as Any? ?? NSNull(),
     "history": e.passwordHistory.map(\.password), "page": e.loginUrl as Any? ?? NSNull(),
     "second": e.secondFactor.map { [$0.method, $0.detail] } as Any? ?? NSNull(), "label": e.label, "alts": e.altHosts,
     "item": e.item.map { ["kind": $0.kind, "title": $0.title, "fields": $0.fields] as JSON } as Any? ?? NSNull()]
}

func shown(_ p: PendingSave) -> JSON {
    ["record": p.record, "host": p.host, "username": p.username, "password": p.password, "saved": p.savedAt, "agent": p.agentChange, "keeps": p.keepsPassword, "matches": p.matches]
}

setvbuf(stdout, nil, _IOFBF, 1 << 16)
var w = World()
var agent = make(w)
while let line = readLine() {
    let op = try Wire.parse(Data(line.utf8))
    var answer: Any = NSNull()
    switch op["op"] as! String {
    case "new":
        w = World(); Clock.shared.ms = (op["now"] as! NSNumber).int64Value; agent = make(w)
    case "unlock":
        let name = op["vault"] as! String
        if let list = op["entries"] as? [JSON] { w.vaults[name] = (list.map(entry), nil) }
        let (first, last) = w.vaults[name]!
        let held = await last?.contents
        let s = VaultSession(name: name, entries: held?.entries ?? first)
        if let last { await s.carryOn(last) }
        w.vaults[name] = (first, s)
        w.session = s
        if ProcessInfo.processInfo.environment["VB_REUSE"] == nil { w.kept.append(s) }
    case "lock": w.session = nil; locked(agent)
    case "clock": Clock.shared.ms += (op["add"] as! NSNumber).int64Value
    case "frame": answer = String(decoding: await frame(agent, hexed(op["body"] as! String)), as: UTF8.self)
    case "fill": if let f = await agent.fill(host: op["host"] as! String) { answer = f.json }
    case "filled":
        let r = op["report"] as! JSON
        let a = r["after"] as? [Bool]
        await agent.filled(op["rotation"] as! String, AgentFillReport(
            username: r["username"] as? Bool ?? false, current: r["current"] as? Bool ?? false, new: (r["new"] as? NSNumber)?.intValue ?? 0,
            code: r["code"] as? Bool ?? false, reason: r["reason"] as? String,
            after: a.map { AgentAfterSubmit(leftForm: $0[0], errorShown: $0[1], asksCode: $0[2]) }))
    case "end": await agent.end()
    case "choice": w.choice = (op["ids"] as? [String]).map { AgentChoice(ids: Set($0), minutes: (op["minutes"] as! NSNumber).intValue) }
    case "yes": w.yes = op["yes"] as? Bool
    case "save": try await w.session?.save(entry(op["entry"] as! JSON))
    case "propose": _ = try await w.session?.propose(entry(op["entry"] as! JSON))
    case "typed":
        if let s = w.session, let e = await s.contents.entries.first(where: { $0.id == op["id"] as? String }), !e.password.isEmpty {
            var x = e
            x.password = op["password"] as! String
            x.updatedAt = max(VaultOps.now(), e.updatedAt + 1)
            try await s.save(withPasswordHistory(previous: e, edited: x, now: VaultOps.now()))
        }
    case "put":
        if let s = w.session, var e = await s.contents.entries.first(where: { $0.id == op["id"] as? String }), !e.host.isEmpty {
            e.host = op["host"] as? String ?? e.host
            e.username = op["username"] as? String ?? e.username
            e.updatedAt = max(VaultOps.now(), e.updatedAt + 1)
            try await s.save(e)
        }
    case "alts":
        if let s = w.session, var e = await s.contents.entries.first(where: { $0.id == op["id"] as? String }) {
            e.altHosts = cleanAltHosts(host: e.host, alt: op["alts"] as! [String])
            try await s.save(e)
        }
    case "resolve":
        if let s = w.session, let p = await s.contents.pending.first(where: { $0.record == op["record"] as? String }) {
            try await s.resolve(p, (op["keep"] as? String).map { .update(entryId: $0) } ?? .reject)
        }
    default: fatalError("op")
    }
    let g = await agent.grant
    let c = await w.session?.contents
    let out: JSON = ["a": answer, "v": c?.entries.map(shown) as Any? ?? NSNull(), "p": c?.pending.map(shown) as Any? ?? NSNull(),
                     "g": g.map { [Int64(($0.until.timeIntervalSince1970 * 1000).rounded()), $0.ids.sorted()] as [Any] } as Any? ?? NSNull(), "asked": w.asked]
    w.asked = []
    FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: out, options: [.withoutEscapingSlashes]) + Data("\n".utf8))
}
