// What the engine says, against what the released app's own functions make of the same vault (Cut.swift): the same members and values.
import BloodPhone
import CryptoKit
import Foundation

/// The vault of the Blood phone, on the core of this program.
struct Same {
    let stored: StoredVault, other: StoredVault, unlocked: UnlockedVault, entries: [Entry]
    init(_ v: BloodVault, codes: Int) throws {
        let vault = try Vault.fromBytes(bytes: v.vaultBytes)
        stored = StoredVault(share: try KeyShare.fromBytes(bytes: v.shareBytes(0)), vault: vault, deviceId: 1)
        other = StoredVault(share: try KeyShare.fromBytes(bytes: v.shareBytes(1)), vault: vault, deviceId: 2)
        let c = try vault.unlockChallenge()
        unlocked = try vault.unlock(publicShares: try stored.share.publicShares(), partials: [try stored.share.partialUnlock(challenge: c), try other.share.partialUnlock(challenge: c)])
        entries = try (0..<codes).map { n in
            Entry(id: "entry-\(n)", host: "bank\(n).example", username: "al", password: "pw", notes: "", quick: true, createdAt: 1, updatedAt: 1, deleted: false,
                  totp: try totpFromSecret(secret: BloodVault.secret, issuer: "Bank é\"\\", account: "al"))
        }
    }
}
/// An ask says two things more than 26.9's: the press that it is of, and how long it stands. That watch passes over them (the rest of this program).
func same(_ got: JSON?, _ want: JSON, _ what: String) {
    var got = got
    if what == "cosign_unlock" || what == "cosign_code" { check(got?["of"] is String && got?["ends"] != nil, "\(what): the press that it is of, and its end"); got?["of"] = nil; got?["ends"] = nil }
    check(text(got) == text(want), "\(what): the released app's message\(text(got) == text(want) ? "" : "\n  got  \(text(got).prefix(900))\n  want \(text(want).prefix(900))")") }
func isUUID(_ v: Any?) -> Bool { (v as? String).flatMap { UUID(uuidString: $0)?.uuidString == $0 } ?? false }

func messages(_ n: Int) async throws {
    Heard.clear()
    let p = try Pair(most: 60_000), v = try BloodVault(codes: 1), s = try Same(v, codes: 1)
    defer { p.end() }
    guard let k = try await p.join(v, mark: "home"), let m = Heard.last("cosign_enroll") else { check(false, "messages: joined"); return }
    let its = try CosignEnrollMessage(m)
    var want = CosignEnrollMessage(id: k.id, publicShares: try s.stored.share.publicShares(), parts: its.parts, challenges: its.challenges, owners: its.owners, names: [1: "Al's iPhone", 2: "Al's Mac"],
                                   vaultKey: s.stored.share.vaultPublicKey(), pieces: try s.unlocked.cosignerPieces(entries: s.entries, id: k.id))
    want.mark = "home"
    same(m, want.json, "cosign_enroll")
    let real = try s.stored.vault.unlockChallenge()
    check(its.challenges.count == 2 && its.challenges.contains(real) && its.owners[1] == p.phone.pin, "cosign_enroll: the vault's challenge and its decoy's")
    p.phone.home("home", [k])
    guard await p.open(k.id) else { check(false, "messages: a session"); return }
    if let m = Heard.last("finish") { same(m, ["t": "finish", "finish": m["finish"] ?? 0, Wire.rawKey: 1, Wire.packKey: 1, Wire.sketchKey: Wire.sketchFlag], "finish") } else { check(false, "finish") }
    for me in UInt8(1)...3 { check(p.phone.pieceName(.init(v, 0, of: me)) == CosignPhone.pieceId(try s.unlocked.codePieces(entries: s.entries, me: me)[0].totp!), "a piece's name, of device \(me)") }
    _ = await p.unlock(v, mark: "home")
    if let m = Heard.last("cosign_unlock") {
        check(isUUID(m["id"]), "cosign_unlock: an id of its own")
        same(m, CosignAsk.unlockAsk(id: m["id"] as! String, challenge: try s.stored.vault.unlockChallenge(), stored: s.stored, home: "home"), "cosign_unlock")
    } else { check(false, "cosign_unlock") }
    if let m = Heard.last("near_started") { same(m, ["t": "near_started", "id": m["id"] ?? ""], "near_started") } else { check(false, "near_started") }
    p.room.uwb = true; _ = await p.unlock(v, mark: "home"); p.room.uwb = false
    if let m = Heard.last("near_started") { same(m, ["t": "near_started", "id": m["id"] ?? "", "uwb": m["uwb"] ?? 0], "near_started with UWB"); check((try? m.bytes("uwb"))?.count == 32, "near_started: the phone's token") }
    p.phone.givePieces(v, mark: "home")
    _ = await eventually { Heard.last("cosign_pieces") != nil }
    same(Heard.last("cosign_pieces"), try CosignAsk.pieces(s.unlocked, entries: s.entries, id: k.id, mark: "home", vaultKey: s.stored.share.vaultPublicKey()), "cosign_pieces")
    _ = await p.code(v)
    if let m = Heard.last("cosign_code") { check(isUUID(m["id"]), "cosign_code: an id of its own"); same(m, ["t": "cosign_code", "id": m["id"] ?? "", "entry": "entry-0", "mark": "home"], "cosign_code") } else { check(false, "cosign_code") }
}

private func json(_ d: Data) -> JSON { (try? Wire.parse(d)) ?? [:] }
private func bytes(_ j: JSON) -> Data { try! Wire.json(j) }

/// The vault's other device: the released app's asker with Blood's helper, and Blood's asker with the released helper; over a link and after a scan.
func helping(_ n: Int) async throws {
    let v = try BloodVault(), s = try Same(v, codes: 0), phone = try BloodPhone(name: "a", most: 1500), seed = newEnrollSeed(), id = UInt8(6 + n % 10)
    secretBytes(seed, "the helper's seed")
    let part = P256.KeyAgreement.PrivateKey(), key = part.publicKey.x963Representation, pin = Wire.random(phone.pin.count)
    let record = CosignerEntry(id: id, pin: pin, key: key, name: "Al's \"watch\" é", at: 1_800_000_000 + Int64(n), epoch: 0)
    let want = try enrollPart(share: s.other.share, participants: Data([1, 2]), newId: id, seed: seed)
    func opens(_ sealed: Data) -> Bool { (try? openEnrollPart(key: SoftwareDeviceKey(raw: part.rawRepresentation), ownKey: key, sealed: sealed)) == want }
    func blood(_ m: JSON) -> [JSON] { phone.helped(bytes(m)).say.map { [json($0)] } ?? [] }

    // Released asker, Blood helper, over a link.
    check(phone.helper(v, linked: true), "help: over a link")
    let link = Link(2); nonisolated(unsafe) var kept: Data?
    link.channel.to = { m in let a = phone.helped(bytes(m)); kept = a.kept ?? kept; return a.say.map { [json($0)] } ?? [] }
    guard let h = await CosignHost.linked([link], stored: s.stored, unlocked: s.unlocked, id: id, seed: seed) else { check(false, "help: Blood is ready"); return }
    let p1 = try await h.part(id, seed, key, pin, record.name)
    check(h.id == 2 && opens(p1), "help: Blood's part for the released host, over a link")
    h.done(record)
    check(kept.map { text(json($0)) } == text(record.json), "help: and it keeps the released record: \(kept.map { text(json($0)) } ?? "none")")
    let theirs = link.channel.sent

    // Blood asker, released helper, over a link.
    nonisolated(unsafe) var took: CosignerEntry?
    func helper() -> CosignLinkHelp { CosignLinkHelp(stored: s.other, unlocked: s.unlocked, host: 1) { took = $0 }! }
    let rel = helper(), ask = json(phone.askRequest(v, linked: true, id: id, host: 1, seed: seed)), run = ask["run"] as? String ?? ""
    check(isUUID(run), "ask: a run of its own")
    func as_(_ m: JSON, _ more: JSON = [:]) -> JSON { m.merging(["run": run]) { $1 }.merging(more) { $1 } }
    same(ask, as_(theirs[0]), "cosign_request")
    let ready = rel.answer(ask)!
    check(phone.askHeard(bytes(["t": "cosign_ready", "run": "another", "nonce": ready["nonce"]!])).0 == 0, "ask: another run's answer is not this one's")
    check(phone.askHeard(bytes(ready)).0 == 1, "ask: the released helper is ready")
    let k = json(phone.askKey(v, key: key, pin: pin, name: record.name)), nonce = try ready.bytes("nonce")
    same(k, as_(theirs[1], ["proof": Wire.b64(s.unlocked.cosignProof(request: CosignLinkHelp.request(nonce: nonce, id: id, host: 1, seed: seed, key: key, pin: pin)))]), "cosign_key")
    let a = phone.askHeard(bytes(rel.answer(k)!))
    check(a.0 == 2 && opens(a.1), "ask: the released part, over a link")
    let done = json(phone.askDone(bytes(record.json)))
    same(done, as_(theirs[2]), "cosign_done")
    check(rel.answer(done) == nil && took == record, "ask: and the released device keeps the record")
    same(json(phone.askEnd()), ["t": "cosign_end", "run": run], "cosign_end")

    // The same after a scan.
    check(phone.helper(v, linked: false), "help: after a scan")
    let other = Fake(); kept = nil
    other.to = { m in let a = phone.helped(bytes(m)); kept = a.kept ?? kept; return a.say.map { [json($0)] } ?? [] }
    let h2 = try await CosignHost.scanned(other: other, otherId: 2, stored: s.stored, id: id, seed: seed)
    let p2 = try await h2.part(id, seed, key, pin, record.name)
    check(opens(p2), "help: Blood's part after a scan")
    h2.done(record); check(kept.map { text(json($0)) } == text(record.json), "help: and the record")
    let ch = Fake(), req = json(phone.askRequest(v, linked: false, id: id, host: 1, seed: seed))
    same(req, other.sent[0], "cosign_request after a scan")
    ch.to = { m in
        guard phone.askHeard(bytes(m)).0 != 0 else { check(false, "ask: \(m.t) after a scan"); return [] }
        switch m.t {
        case "cosign_ready": let k = json(phone.askKey(v, key: key, pin: pin, name: record.name)); same(k, other.sent[1], "cosign_key after a scan"); return [k]
        case "cosign_part": check(opens((try? m.bytes("part")) ?? Data()), "ask: the released part after a scan"); let d = json(phone.askDone(bytes(record.json))); same(d, other.sent[2], "cosign_done after a scan"); return [d]
        default: return []
        }
    }
    let taken = try await CosignSurvivor.take(ch, stored: s.other, host: 1, request: req, approve: { true })
    check(taken == record, "ask: the released device after a scan")
    _ = phone.askRequest(v, linked: false, id: id, host: 1, seed: seed)
    check(phone.askHeard(bytes(["t": "denied"])).0 == 3, "ask: denied")

    // Who is not helped.
    check(!phone.helper(v, linked: true, decoy: true) && !phone.helper(v, linked: true, host: 2) && !phone.helper(v, linked: true, host: 9), "help: never in the second vault, nor itself, nor a stranger")

    // Wrong messages: Blood and the released app say the same to each.
    _ = phone.helper(v, linked: true)
    let r2 = helper(); took = nil
    var nb = Data(), nr = Data(), then = "", in_ = "a", g = SystemRandomNumberGenerator(), same_ = 0, yes = 0
    for _ in 0..<1000 {
        // Mostly what may come next, and half of all have nothing wrong.
        let next = ["cosign_ready": ["cosign_key"], "cosign_part": ["cosign_done", "cosign_done", "cosign_key"]][then] ?? ["cosign_request"], usual = Int.random(in: 0..<10, using: &g) < 7
        let run = usual ? in_ : ["a", "b"].randomElement(using: &g)!, at = Bool.random(using: &g) ? 9 : [0, 1, 2, 3, 4, 0, 1, 2, 3, 4, 14, 15].randomElement(using: &g)!
        let t = (usual ? next : ["cosign_request", "cosign_key", "cosign_done", "cosign_end"]).randomElement(using: &g)!
        func make(_ nonce: Data) -> JSON {
            var m: JSON = ["t": t, "run": run]
            switch t {
            case "cosign_request": m["id"] = Int(id); m["seed"] = Wire.b64(seed); if at == 0 { m["seed"] = Wire.b64(seed.dropLast()) }; if at == 1 { m["id"] = 5 }; if at == 2 { m["id"] = nil }
            case "cosign_key":
                var proof = s.unlocked.cosignProof(request: CosignLinkHelp.request(nonce: nonce, id: id, host: at == 0 ? 3 : 1, seed: seed, key: key, pin: pin))
                if at == 1 { proof[proof.startIndex] ^= 1 }
                m["key"] = Wire.b64(at == 2 ? key.dropLast() : key); m["pin"] = Wire.b64(at == 3 ? pin.dropLast() : pin); m["name"] = "x"; m["proof"] = at == 4 ? nil : Wire.b64(proof)
            case "cosign_done": var e = record; if at == 0 { e.id = id == 6 ? 7 : 6 }; if at == 1 { e.pin = Wire.random(pin.count) }; if at == 2 { e.key = Wire.random(65) }; m["cosigner"] = at == 3 ? nil : e.json
            default: break
            }
            if at == 15 { m["run"] = "" }; if at == 14 { m["run"] = String(repeating: "r", count: 65) }
            return m
        }
        took = nil
        let b = phone.helped(bytes(make(nb))), bj = b.say.map(json), rj = r2.answer(make(nr))
        if bj?.t == "cosign_ready" { nb = try bj!.bytes("nonce") }; if rj?.t == "cosign_ready" { nr = try rj!.bytes("nonce") }
        then = bj?.t ?? ""; if then == "cosign_ready" { in_ = run }
        if bj?.t == "cosign_part" { yes += 1; if !opens(try bj!.bytes("part")) { check(false, "help: its part") } }
        func mask(_ j: JSON?) -> String { text(j.map { $0.merging(["nonce": 1, "part": 1].filter { k, _ in j![k] != nil }) { $1 } }) }
        if mask(bj) == mask(rj) && (b.kept != nil) == (took != nil) { same_ += 1 } else { check(false, "help: \(text(make(nb)).prefix(200)): Blood \(mask(bj)), released \(mask(rj))") }
    }
    check(same_ == 1000, "help: 1,000 messages in any order, wrong ones too, answered as released; \(yes) parts given")

    // The roster's records.
    for _ in 0..<20 {
        func one() -> CosignerEntry { CosignerEntry(id: UInt8.random(in: 6...9, using: &g), pin: [pin, Wire.random(pin.count), pin.prefix(65) + Wire.random(pin.count - 65)].randomElement(using: &g)!, key: key, name: "n", at: Int64.random(in: 1...4, using: &g), gone: Bool.random(using: &g), epoch: UInt32.random(in: 0...2, using: &g)) }
        var all: [CosignerEntry] = []; for _ in 0..<Int.random(in: 0...4, using: &g) { let e = one(); if !all.contains(where: { $0.id == e.id }) { all.append(e) } }
        var new = one(); new.gone = false
        let got = (try? JSONSerialization.jsonObject(with: phone.added(text(new.json), to: all.map { text($0.json) }))) as? [Any]
        let want = CosignerBook.adding(new, to: all)
        check(text(got) == text(want.map(\.json)), "added: \(text(got).count) of \(text(want.map(\.json)).count)")
    }
}
