// The watch app's own engine (CosignWatch.swift and what it needs, as in the app) over the drop-in and the Blood
// library, with a phone on the Rust core. The link and the radios are memory, as in the app's WatchTest.swift.
import CryptoKit
import Foundation
import RustPhone

nonisolated(unsafe) var good = 0, bad = 0
func check(_ ok: Bool, _ what: String) { if ok { good += 1 } else { bad += 1 }; if !ok || CommandLine.arguments.contains("-v") { print(ok ? "ok    \(what)" : "WRONG \(what)") } }
func eventually(_ ok: () -> Bool) async -> Bool { for _ in 0..<600 { if ok() { return true }; try? await Task.sleep(nanoseconds: 5_000_000) }; return ok() }

final class MemoryLink: MessageLink, @unchecked Sendable {
    let maxMessage = 1500          // small, so that every session is cut into many
    weak var to: WatchLink?
    private let lock = NSLock(); private var _count = 0
    var count: Int { lock.withLock { _count } }
    func send(_ m: Data) async throws {
        guard let to, m.count <= maxMessage else { throw ProtocolError.closed }
        lock.withLock { _count += 1 }
        to.received(m)
    }
}

final class Room: @unchecked Sendable {
    private let lock = NSLock(); private var _near = true, _front = true, _asked: [String] = [], _events: [CosignerServe.Event] = []
    var near: Bool { get { lock.withLock { _near } } set { lock.withLock { _near = newValue } } }
    var front: Bool { get { lock.withLock { _front } } set { lock.withLock { _front = newValue } } }
    var asked: [String] { lock.withLock { _asked } }
    var events: [CosignerServe.Event] { lock.withLock { _events } }
    func ask(_ s: String) { lock.withLock { _asked.append(s) } }
    func event(_ e: CosignerServe.Event) { lock.withLock { _events.append(e) } }
}
struct Radio: NearRadio {
    let room: Room
    func ranging() async -> NearRanging? { nil }
    func hears(_ token: Data, within seconds: Double) async -> Bool { room.near }
    func advertise(_ token: Data, for seconds: Double) async -> Bool { true }
}

/// The phone's end of one session, over the app's frames; it seals and opens with the Rust.
final class PhoneSession: @unchecked Sendable {
    let conn: FramedConnection, s: RustSession, raw: Bool, box = Mailbox()
    init(_ conn: FramedConnection, _ s: RustSession, raw: Bool) {
        self.conn = conn; self.s = s; self.raw = raw
        Task.detached { [box] in
            do {
                while true {
                    let f = try await conn.receive(), was = f["c"] is Data
                    let plain = try s.open(try f.bytes("c")), m = was ? try Wire.parseRawPlain(plain) : try Wire.parse(plain)
                    if m.t == "near_start" { try self.send(["t": "near_started", "id": m["id"] as! String]); continue }
                    box.push(m)
                }
            } catch { box.fail(error) }
        }
    }
    func send(_ m: JSON) throws {
        if raw { try conn.sendRaw(try s.seal(try Wire.rawPlain(m))) } else { try conn.send(["t": "s", "c": Wire.b64(try s.seal(try Wire.json(Wire.plainJSON(m))))]) }
    }
    /// An ask with an id of its own, and its answer.
    func ask(_ m: JSON) async throws -> JSON {
        let id = UUID().uuidString; var m = m; m["id"] = id
        try send(m)
        return try await withTimeout(10) { [box] in try await box.next { $0["id"] as? String == id } }
    }
}

final class Phone: @unchecked Sendable {
    let core: RustPhone, link: WatchLink
    private let lock = NSLock(); private var stream: OneShot<LinkStream>?
    init(_ link: WatchLink, core: RustPhone = RustPhone()) { self.core = core; self.link = link; link.onStream { s in let o = self.lock.withLock { () -> OneShot<LinkStream>? in defer { self.stream = nil }; return self.stream }; o?.resolve(s) } }
    /// Offers a session; nil when the watch answers nothing within a second.
    func session(cosign: Bool, allowed: [Data]?, raw: Bool, name: String = "Al's iPhone") async throws -> PhoneSession? {
        let offer = try core.offer(cosign: cosign), wait = OneShot<LinkStream>()
        lock.withLock { stream = wait }
        link.offer(offer.qr, from: name)
        guard let s = try? await withTimeout(1.5, { try await wait.wait() }) else { return nil }
        let conn = FramedConnection(stream: s), hello = try await conn.receive()
        let r = try offer.finish(try hello.bytes("response"), allowed: allowed)
        var m: JSON = ["t": "finish", "finish": Wire.b64(r.finish)]
        if raw { m[Wire.rawKey] = 1; m[Wire.packKey] = 1 }
        try conn.send(m)
        return PhoneSession(conn, r.session, raw: raw)
    }
}

func code(_ id: UInt8, _ secret: String) -> JSON { ["secret": secret, "piece": Int(id), "issuer": "Bank", "account": "al", "digits": 6, "period": 30, "algorithm": "SHA1"] }

func round(_ id: UInt8, raw: Bool) async throws {
    let toWatch = MemoryLink(), toPhone = MemoryLink(), phoneLink = WatchLink(toWatch), watchLink = WatchLink(toPhone)
    toWatch.to = watchLink; toPhone.to = phoneLink
    let room = Room(), secrets = MemorySecrets(), store = CosignerStore(secrets: secrets), joined = OneShot<String>()
    // The identity as the app makes it: here, with no Secure Enclave, a software key.
    guard case .ready(let me, let kind) = IdentityLoader.loadOrCreate(secrets, vaultHere: false), case .ready(let again, _) = IdentityLoader.loadOrCreate(secrets, vaultHere: true) else { check(false, "an identity"); return }
    let pin = try ownIdentity(identity: me)
    check(kind == .software && pin.count == Pin.fullLength, "the watch's identity: both halves")
    check(try ownIdentity(identity: again) == pin, "the identity is the same at the next start")
    let watch = CosignWatch(link: watchLink, identity: { me }, store: store, radio: Radio(room: room), hooks: .init(
        ask: { room.ask($0); return "Al's watch" }, joined: { joined.resolve($0.map { "\($0)" } ?? "") }, changed: {}, event: { room.event($0) }, foreground: { room.front }))
    let phone = Phone(phoneLink), vault = try RustVault(), decoy = try RustVault()
    let owners = Wire.idMap([1: phone.core.identity, 2: RustPhone().identity])
    func enroll(_ key: Data) throws -> JSON {
        ["t": "cosign_enroll", "id": Int(id), "public": Wire.b64(vault.publicShares), "parts": try vault.parts(id, for: key).map(Wire.b64), "challenges": [vault.challenge, decoy.challenge].map(Wire.b64),
         "owners": owners, "names": ["1": "Al's iPhone", "2": "Al's Mac"], "vault_key": Wire.b64(vault.vaultKey), "pieces": [["entry": "bank", "totp": code(id, "JBSWY3DP")] as JSON]]
    }

    // Joining.
    guard let j = try await phone.session(cosign: true, allowed: nil, raw: raw) else { check(false, "the watch answers the offer"); return }
    check(room.asked == ["Al's iPhone"], "it asks once, naming the phone")
    check(j.s.peer == pin, "the phone sees the watch's identity")
    let hello = try await withTimeout(5) { try await j.box.next("cosign_hello") }, key = try hello.bytes("key")
    check(hello["name"] as? String == "Al's watch" && key.count == 65, "cosign_hello: name and part key")
    try j.send(try enroll(key))
    let saved = try await withTimeout(5) { try await j.box.next("cosign_saved") }
    check(try saved.int("epoch") == 0, "cosign_saved at epoch 0")
    let why = try await withTimeout(5) { try await joined.wait() }
    check(why == "", "joined: \(why)")
    check(toWatch.count > 5 && toPhone.count > 5, "the session is cut into messages the link takes")
    let kept = store.find(vaultKey: vault.vaultKey)
    check(kept?.id == id && kept?.epoch == 0 && kept?.partPublic == key && kept?.pieces["bank"]?.secret == "JBSWY3DP", "the store: id, epoch, part key, the code's piece")

    // Helping.
    let stranger = Phone(phoneLink)
    check(try await stranger.session(cosign: false, allowed: nil, raw: raw) == nil, "a phone that is no owner gets nothing")
    let own = Phone(phoneLink, core: phone.core)
    guard let s = try await own.session(cosign: false, allowed: [pin], raw: raw) else { check(false, "a pinned session"); return }
    check(await eventually { watch.connected }, "a session is open")
    func unlock(_ c: Data, epoch: Int = 0) async throws -> JSON { try await s.ask(["t": "cosign_unlock", "challenge": Wire.b64(c), "epoch": epoch]) }
    let a = try await unlock(vault.challenge), partial = try a.bytes("partial")
    check(a.t == "cosign_partial" && a["near"] as? String == "ble" && vault.opens(id, with: partial), "the vault opens with the watch's answer")
    check(await eventually { room.events.last == .unlocked(asker: 1) }, "its screen says it helped")
    let d = try await unlock(decoy.challenge)
    check(try d.t == "cosign_partial" && !vault.opens(id, with: d.bytes("partial")), "the second vault's challenge is answered; it opens nothing here")
    func refused(_ m: JSON, _ why: String, _ what: String) { check(m.t == "cosign_none" && m["reason"] as? String == why, what) }
    refused(try await unlock(try RustVault().challenge), "challenge", "another vault's challenge is refused")
    refused(try await unlock(vault.challenge, epoch: 3), "epoch", "another epoch is refused")
    room.near = false; refused(try await unlock(vault.challenge), "far", "too far: refused"); room.near = true
    room.front = false; refused(try await unlock(vault.challenge), "locked", "not in front: refused"); room.front = true
    let c = try await s.ask(["t": "cosign_code", "entry": "bank"])
    check(c.t == "cosign_piece" && (c["totp"] as? JSON)?["secret"] as? String == "JBSWY3DP", "the code's piece")
    refused(try await s.ask(["t": "cosign_code", "entry": "shop"]), "none", "no piece of another code")
    try s.send(["t": "cosign_pieces", "pieces": [["entry": "shop", "totp": code(id, "MFRGGZDF")] as JSON]])
    check(await eventually { store.find(vaultKey: vault.vaultKey)?.pieces.keys.sorted() == ["shop"] }, "new pieces take the old ones' place")

    // After a key change, on the open session.
    try vault.newKeys()
    let stale = try await unlock(vault.challenge)
    check(try stale.t == "cosign_partial" && !vault.opens(id, with: stale.bytes("partial")), "after a key change the old share opens nothing")
    try s.send(try enroll(key))
    check(try await withTimeout(5) { try await s.box.next("cosign_saved") }.int("epoch") == 1, "it takes its new parts with nothing asked")
    check(try vault.opens(id, with: await unlock(vault.challenge, epoch: 1).bytes("partial")), "and helps again")
    try s.send(try enroll(key))
    let no = try await withTimeout(5) { try await s.box.next("cosign_refused") }
    check(no["reason"] is String && room.asked.count == 1, "the same epoch again is refused, and the session stays")
    check(try vault.opens(id, with: await unlock(vault.challenge, epoch: 1).bytes("partial")), "it still helps")

    // Stopping.
    watch.stop(vaultKey: vault.vaultKey)
    check(try await withTimeout(5) { try await s.box.next("cosign_left") }.t == "cosign_left" && store.all().isEmpty, "stopped: the share is gone and the phone told")
}

/// The released watch app's keychain read by this one, and this one's by the released app.
func upgrade(_ id: UInt8) async throws {
    let toWatch = MemoryLink(), toPhone = MemoryLink(), phoneLink = WatchLink(toWatch), watchLink = WatchLink(toPhone)
    toWatch.to = watchLink; toPhone.to = phoneLink
    let room = Room(), secrets = MemorySecrets(), store = CosignerStore(secrets: secrets), me = SoftwareIdentity(), vault = try RustVault(), phone = Phone(phoneLink)
    let part = P256.KeyAgreement.PrivateKey()
    // Word for word what CosignerState.json writes there (3f6bfc16; 26.7 adds "marks", which may be missing).
    let old: JSON = ["v": 1, "share": Wire.b64(try vault.shareMadeByRust(id)), "part_key": Wire.b64(part.rawRepresentation), "owners": Wire.idMap([1: phone.core.identity]),
                     "names": ["1": "Al's iPhone"], "challenges": [Wire.b64(vault.challenge)], "pieces": ["bank": code(id, "JBSWY3DP")] as JSON, "vault_key": Wire.b64(vault.vaultKey), "tcs": [String: String]()]
    let account = CosignerState.account(vault.vaultKey)
    try secrets.set(account, try Wire.json(old)); try secrets.set("cosigner.index", try JSONSerialization.data(withJSONObject: [account]))
    check(store.all().count == 1 && store.find(vaultKey: vault.vaultKey)?.id == id, "upgrade: the released watch app's share is read")
    let watch = CosignWatch(link: watchLink, identity: { me }, store: store, radio: Radio(room: room), hooks: .init(
        ask: { _ in nil }, joined: { _ in }, changed: {}, event: { room.event($0) }, foreground: { true }))
    guard let s = try await phone.session(cosign: false, allowed: [try ownIdentity(identity: me)], raw: true) else { check(false, "upgrade: a session"); return }
    let a = try await s.ask(["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": 0])
    check(try a.t == "cosign_partial" && vault.opens(id, with: a.bytes("partial")), "upgrade: and helps the phone")
    // Back: what this app writes, the Rust core reads, byte for byte, and answers with.
    try s.send(["t": "cosign_pieces", "pieces": [["entry": "shop", "totp": code(id, "MFRGGZDF")] as JSON]])
    check(await eventually { store.find(vaultKey: vault.vaultKey)?.pieces.keys.sorted() == ["shop"] }, "upgrade: the state is written again")
    let j = try Wire.parse(secrets.get(account) ?? Data())
    check(Set(old.keys).isSubset(of: Set(j.keys)) && (j["v"] as? NSNumber)?.intValue == 1, "back: every field the released app reads is there")
    check(j["share"] as? String == old["share"] as? String, "back: the share's bytes are the ones the Rust wrote")
    check(try vault.opens(id, with: vault.rustAnswers(try j.bytes("share"), allowed: [vault.challenge])), "back: the Rust core answers with it")
    watch.close()
}

if CommandLine.arguments.contains("--leaks") {
    Log.enabled = false
    do { try await leaks(); exit(0) } catch { print("leaks: \(error)"); exit(2) }
}
if CommandLine.arguments.contains("--rough") {
    Log.enabled = false
    do { try await rough() } catch { print("rough: \(error)"); exit(2) }
}
let rounds = CommandLine.arguments.dropFirst().compactMap { Int($0) }.first ?? 10
Log.enabled = CommandLine.arguments.contains("--log")
let from = Date()
for n in 0..<rounds {
    do { try await round(UInt8(6 + n % 10), raw: n % 2 == 1); try await upgrade(UInt8(6 + n % 10)); try await released(UInt8(6 + n % 10)) } catch { check(false, "round \(n) stopped: \(error)") }
}
print("swift: \(rounds) rounds, \(good + bad) checks, \(bad) wrong; \(String(format: "%.1f", Date().timeIntervalSince(from))) s")
exit(bad == 0 ? 0 : 1)
