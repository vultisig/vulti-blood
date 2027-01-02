

// ---- From here: checks/watch/notice/joint.sh. Above, WatchTalk's main.swift up to its own rounds: a phone on the Rust core.

struct DeviceRadio: NearRadio {
    nonisolated(unsafe) static var used = 0
    func ranging() async -> NearRanging? { nil }
    func hears(_ token: Data, within seconds: Double) async -> Bool { Self.used += 1; return true }
    func advertise(_ token: Data, for seconds: Double) async -> Bool { true }
}
/// What goes to the phone from the app's own SystemLink.
final class ToWatch: MessageLink, @unchecked Sendable {
    let maxMessage = 60_000
    /// The phone sends while the watch app is reached, as WatchConnectivity has it: that can be so when it was only woken.
    func send(_ m: Data) async throws { guard let to = WCSession.default.delegate, WCSession.default.isReachable else { throw ProtocolError.closed }; to.session(WCSession.default, didReceiveMessageData: m) { _ in } }
}

/// The released app's whole watch side as put.py leaves it (model, notice, engine, link) over Blood's core, in the ways that an app can come to the front. `Keychain.reads`
/// counts who takes the share out of it.
@MainActor func joint(_ id: UInt8) async throws {
    let called = Called(), center = UNUserNotificationCenter.current(), s = WCSession.default, phoneLink = WatchLink(ToWatch())
    s.carry = { phoneLink.received($0) }; s.isReachable = true
    called.applicationDidFinishLaunching()
    let m = WatchModel.one, link = s.delegate as! SystemLink, vault = try RustVault(), phone = Phone(phoneLink), share = CosignerState.account(vault.vaultKey)
    var n = 0
    func settle() async { try? await Task.sleep(nanoseconds: 60_000_000) }
    /// How often the share was read since the last time.
    func reads() -> Int { let now = Keychain.reads(share); defer { n = now }; return now - n }
    func left() async { m.phase(.background); WKApplication.shared().applicationState = .background; await settle() }
    func opened() async { m.phase(.active); WKApplication.shared().applicationState = .active; await settle() }
    func asks(_ what: String, _ id: String) async { link.session(s, didReceiveUserInfo: ["t": "asks", "id": id, "for": what, "at": Date().timeIntervalSince1970]); await settle() }
    func tap() async { guard !center.shown.isEmpty else { check(false, "joint: a notice to tap"); return }; called.userNotificationCenter(center, didReceive: UNNotificationResponse(center.shown.last!)) {}; await settle() }

    // By hand, and a helper of the vault.
    await opened()
    async let joining = phone.session(cosign: true, allowed: nil, raw: true)
    for _ in 0..<200 { if case .ask = m.joining { break }; try await Task.sleep(nanoseconds: 5_000_000) }
    m.answer("Al's watch")
    guard let j = try await joining else { check(false, "joint: it joins"); return }
    let key = try await withTimeout(5) { try await j.box.next("cosign_hello") }.bytes("key"), pin = j.s.peer
    func enroll() throws -> JSON {
        ["t": "cosign_enroll", "id": Int(id), "public": Wire.b64(vault.publicShares), "parts": try vault.parts(id, for: key).map(Wire.b64), "challenges": [Wire.b64(vault.challenge)],
         "owners": Wire.idMap([1: phone.core.identity, 2: RustPhone().identity]), "names": ["1": "Al's iPhone", "2": "Al's Mac"], "vault_key": Wire.b64(vault.vaultKey), "pieces": [["entry": "bank", "totp": code(id, "JBSWY3DP")] as JSON]]
    }
    try j.send(try enroll()); _ = try await withTimeout(5) { try await j.box.next("cosign_saved") }; await settle()
    check(m.helps.map(\.phone) == ["Al's iPhone"], "joint: it helps the phone")
    let own = Phone(phoneLink, core: phone.core)
    func session() async throws -> PhoneSession? { try await own.session(cosign: false, allowed: [pin], raw: true) }
    /// `call`: the number of the notice that the phone gave for it.
    func ask(_ p: PhoneSession, _ t: String, _ call: String? = nil) async throws -> JSON {
        var m: JSON = t == "code" ? ["t": "cosign_code", "entry": "bank"] : ["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": Int(0)]
        if let call { m["of"] = call }
        return try await p.ask(m)
    }
    func locked(_ a: JSON) -> Bool { a.t == "cosign_none" && a["reason"] as? String == "locked" }

    /// The phone's codes, as it sends them once its vault is open: that of a new login with them. Nothing is answered; what the watch keeps is looked at.
    func gives(_ p: PhoneSession, _ entry: String, _ key: Data? = nil) async throws {
        try p.send(["t": "cosign_pieces", "pieces": [["entry": entry, "totp": code(id, "MFRGGZDF")] as JSON, ["entry": "bank", "totp": code(id, "JBSWY3DP")] as JSON], "vault_key": Wire.b64(key ?? vault.vaultKey)])
        try await Task.sleep(nanoseconds: 120_000_000); await settle()
    }
    func has(_ entry: String) -> Bool { CosignerStore(secrets: PasscodeKeychain(service: "joint")).all().contains { $0.pieces[entry] != nil } }

    // Left and not ended; the phone reaches it and offers a session, by itself and when it was woken.
    await left(); _ = reads(); let radio = DeviceRadio.used
    check(try await session() == nil, "joint: behind, an offer is not answered")
    await asks("unlock", "a"); check(center.shown.count == 1, "joint: woken, it shows the ask")
    check(try await session() == nil && !m.connected, "joint: nor is one when it was woken")
    check(reads() == 0 && DeviceRadio.used == radio, "joint: no share read and no radio before the tap")

    // The tap: that one thing, once.
    await tap(); await opened()
    guard let p = try await session() else { check(false, "joint: after the tap there is a session"); return }
    await settle(); _ = reads()
    check(locked(try await ask(p, "code", "a")) && reads() == 0, "joint: an unlock's tap gives no code, and the share is not read for it")
    try p.send(["t": "cosign_pieces", "pieces": [["entry": "shop", "totp": code(id, "MFRGGZDF")] as JSON]]); try p.send(try enroll())
    check(try await withTimeout(5) { try await p.box.next("cosign_refused") }["reason"] as? String == "locked" && reads() == 0, "joint: no new pieces and no new part by a tap")
    let newer = try await ask(p, "unlock", "z"), none = try await ask(p, "unlock")
    check(locked(newer) && locked(none) && reads() == 0, "joint: the tap is for its own ask: a newer one, or one with no notice, gets nothing, and nothing is read")
    try await gives(p, "before"); check(!has("before"), "joint: no codes before the yes"); _ = reads()
    // The phone calls no longer once this app is in front, and says so with the notice's number (`callOver`), before its question: the press stands.
    link.session(s, didReceiveUserInfo: ["t": "over", "id": "a"]); await settle(); check(!m.ended, "joint: the call that ends with the tap ends no press"); _ = reads()
    let a = try await ask(p, "unlock", "a"); check(try a.t == "cosign_partial" && vault.opens(id, with: a.bytes("partial")), "joint: the unlock opens the vault")
    await settle(); _ = reads()
    let twice = try await ask(p, "unlock", "a"), other = try await ask(p, "code", "a")
    check(locked(twice) && locked(other) && reads() == 0, "joint: and then nothing more, and nothing read")
    check(m.ended && m.status == "Unlocked", "joint: the page: \(m.status)")
    // Away and back by hand, with no notice about: as ever, with the pieces it had.
    await left(); check(try await session() == nil, "joint: behind again")
    await opened(); guard let q = try await session() else { check(false, "joint: by hand there is a session"); return }
    let c = try await ask(q, "code"); check(c.t == "cosign_piece", "joint: by hand a code")
    check(try await ask(q, "unlock").t == "cosign_partial" && !m.ended, "joint: and an unlock"); check(try await ask(q, "unlock").t == "cosign_partial", "joint: and another")
    // A code's notice.
    // The system says the tap after the app is in front, and the app has taken its notices away by then.
    await left(); await asks("code", "b"); let one = center.shown.last; check(one != nil, "joint: a code's notice"); await opened()
    if let one { called.userNotificationCenter(center, didReceive: UNNotificationResponse(one)) {}; await settle() }
    guard let r = try await session() else { check(false, "joint: a session for a code"); return }
    await settle(); _ = reads()
    check(locked(try await ask(r, "unlock", "b")) && reads() == 0, "joint: a code's tap lets no unlock through")
    check(try await ask(r, "code", "b").t == "cosign_piece", "joint: the code"); check(locked(try await ask(r, "code", "b")), "joint: once")
    await left()
    // Opened by the notice each time and never by hand, it has the code of a new login all the same: one message, after the yes, on its session, for its vault.
    func yes(_ n: String) async throws -> PhoneSession? {
        await asks("unlock", n); await tap(); await opened(); guard let p = try await session() else { check(false, "joint: a session for \(n)"); return nil }
        check(try await ask(p, "unlock", n).t == "cosign_partial", "joint: the yes of \(n)"); return p
    }
    guard let y = try await yes("new") else { return }
    try await gives(y, "new"); check(has("new") && has("bank"), "joint: after the yes the codes are taken"); _ = reads()
    try await gives(y, "second"); let again = reads(); check(!has("second") && has("new") && again == 0, "joint: once"); await left()
    guard let o = try await yes("other") else { return }
    try await gives(o, "other", Data(vault.vaultKey.reversed())); check(!has("other"), "joint: not another vault's"); try await gives(o, "other"); check(!has("other"), "joint: and nothing after it"); await left()
    guard let w = try await yes("between") else { return }
    check(locked(try await ask(w, "code", "between")), "joint: no code after the yes"); try await gives(w, "between"); check(!has("between"), "joint: another ask ends it"); await left()
    guard let u2 = try await yes("unlocks") else { return }
    check(locked(try await ask(u2, "unlock", "unlocks")), "joint: no second unlock after the yes"); check(try await session() == nil, "joint: nor a session for the codes"); await left()
    // A yes whose codes never came is over with its session: a code's press takes none, before its code and after it.
    guard try await yes("unused") != nil else { return }; await left()
    await asks("code", "c"); await tap(); await opened(); guard let g = try await session() else { check(false, "joint: a session for the other code"); return }
    try await gives(g, "press"); check(!has("press"), "joint: no codes by a code's press"); check(try await ask(g, "code", "c").t == "cosign_piece", "joint: which gives its code")
    try await gives(g, "press"); check(!has("press"), "joint: nor after it"); await left()
    let t0 = ContinuousClock.now, after = AfterYes(vault: vault.vaultKey, since: t0), named = Wire.b64(vault.vaultKey)
    check(after.takes(named, at: t0 + .milliseconds(29_999)) && !after.takes(named, at: t0 + .seconds(30)) && !after.takes(nil, at: t0) && !after.takes("", at: t0), "joint: for thirty seconds, and for a vault that is named")
    // Ten in a row, the app closed each time and woken by the ask while the phone goes on offering: ten notices, ten presses, ten times open.
    for i in 1...10 {
        await asks("unlock", "ten\(i)"); let one = center.shown.last
        check(one?.identifier == "ten\(i)", "joint: notice \(i) of ten")
        // The system's receipts take a second here, and no message of the watch's waits for one.
        s.slow = i == 5 ? 1.0 : nil; let began = Date()
        if i % 2 == 0 { check(try await session() == nil, "joint: woken \(i), it answers no offer") }
        guard let one else { return }
        // Every fourth: the phone hears the press at once, and its offer is here before the app is in front.
        if i % 4 == 0 {
            called.userNotificationCenter(center, didReceive: UNNotificationResponse(one)) {}; await settle(); _ = reads()
            async let early = session(); try await Task.sleep(nanoseconds: 150_000_000); check(reads() == 0 && !m.connected, "joint: early, and nothing is done with it \(i)")
            await opened(); guard let e = try await early else { check(false, "joint: an early offer is answered in front \(i)"); return }
            check(try await ask(e, "unlock", "ten\(i)").t == "cosign_partial", "joint: open \(i) of ten, by the early offer"); await settle(); await left(); continue
        }
        if i % 3 == 0 { await opened() }
        called.userNotificationCenter(center, didReceive: UNNotificationResponse(one)) {}; await settle(); await opened()
        guard let t = try await session() else { check(false, "joint: ten, a session \(i)"); return }
        // Every other time a second session follows before the question: the press is for the question, whichever session carries it.
        let u = i % 2 == 0 ? try await session() ?? t : t
        check(try await ask(u, "unlock", "ten\(i)").t == "cosign_partial", "joint: open \(i) of ten"); if i == 5 { check(Date().timeIntervalSince(began) < 1, "joint: no message waits for a receipt") }; await settle(); await left()
    }
}
setvbuf(stdout, nil, _IOLBF, 0)
Log.enabled = false
do { try await joint(7) } catch { check(false, "joint: stopped: \(error)") }
print("notice, joint: \(good + bad) checks, \(bad) wrong"); exit(bad == 0 ? 0 : 1)
