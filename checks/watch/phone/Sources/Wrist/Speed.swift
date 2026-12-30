// The same asks of the same watch: by the released app's own code (CosignAsk, its session and NearCheck, on this program's core), and
// by the engine in Blood. In WristRust the first is the released iPhone app's path whole, but for the system's link and radios.
import BloodPhone
import CryptoKit
import Foundation

private struct OnAir: NearRadio {
    let room: Room
    func ranging() async -> NearRanging? { nil }
    func hears(_ token: Data, within seconds: Double) async -> Bool { false }
    func advertise(_ token: Data, for seconds: Double) async -> Bool { room.say(token); return true }
}
private final class Toward: MessageLink, @unchecked Sendable {
    let maxMessage = 60_000; weak var to: WatchLink?
    func send(_ m: Data) async throws { guard let to else { throw ProtocolError.closed }; to.received(m) }
}
private func ms(_ f: () async throws -> Void) async rethrows -> Double { let a = DispatchTime.now().uptimeNanoseconds; try await f(); return Double(DispatchTime.now().uptimeNanoseconds - a) / 1e6 }

func speed(_ n: Int) async throws {
    let v = try BloodVault(), s = try Same(v, codes: 1), room = Room(), me = SoftwareIdentity(), owner = SoftwareIdentity(), store = CosignerStore(secrets: MemorySecrets()), pin = try ownIdentity(identity: me)
    // The released pair. The watch's share is made as it makes it.
    let part = P256.KeyAgreement.PrivateKey(), seed = newEnrollSeed(), key = part.publicKey.x963Representation
    let parts = try [s.stored, s.other].map { try sealEnrollPart(part: try enrollPart(share: $0.share, participants: Data([1, 2]), newId: 6, seed: seed), cosignerKey: key) }
    var m = CosignEnrollMessage(id: 6, publicShares: try s.stored.share.publicShares(), parts: parts, challenges: [try s.stored.vault.unlockChallenge()], owners: [1: try ownIdentity(identity: owner)], names: [1: "a"],
                                vaultKey: s.stored.share.vaultPublicKey(), pieces: try s.unlocked.cosignerPieces(entries: s.entries, id: 6))
    m.mark = "home"
    var state = try m.state(partKey: part.rawRepresentation, old: nil)
    for p in m.pieces { state.pieces[p.entryId] = p.piece }
    try store.save(state)
    let toWatch = Toward(), toPhone = Toward(), phoneLink = WatchLink(toWatch), watchLink = WatchLink(toPhone)
    toWatch.to = watchLink; toPhone.to = phoneLink
    let watch = CosignWatch(link: watchLink, identity: { me }, store: store, radio: Radio(room: room), hooks: .init(ask: { _ in nil }, joined: { _ in }, changed: {}, event: { _ in }, foreground: { true }))
    func open() async throws -> SecureChannel {
        let stream = OneShot<LinkStream>(); phoneLink.onStream { stream.resolve($0) }
        let i = try SessionInitiator(purpose: .sync, identity: owner)
        phoneLink.offer(i.qr(), from: "a")
        let conn = FramedConnection(stream: try await stream.wait()), hello = try await conn.receive()
        let r = try i.finish(response: try hello.bytes("response"), allowedPeers: [pin])
        try conn.send(["t": "finish", "finish": Wire.b64(r.finishMessage), Wire.rawKey: 1, Wire.packKey: 1])
        let ch = SecureChannel(conn: conn, session: r.session, peerName: "watch", raw: Wire.readsRaw(hello), packs: Wire.readsPacked(hello))
        Task.detached { await NearCheck.answer(ch, radio: OnAir(room: room)) }
        return ch
    }
    // Blood's pair.
    let p = try Pair(most: 60_000)
    defer { p.end(); watch.close() }
    guard let k = try await p.join(v, mark: "home") else { return }
    p.phone.home("home", [k])
    guard await p.open(k.id) else { print("speed: no session"); return }
    var ch = try await open()
    let mine = try s.unlocked.codePieces(entries: s.entries, me: 1)[0].totp!
    let blood = BloodPhone.Mine(v)
    var a: [String: [Double]] = [:], b: [String: [Double]] = [:]
    for i in 0..<n {
        a["an unlock", default: []].append(await ms { if await CosignAsk.unlock([(6, ch)], stored: s.stored, home: "home") == nil { check(false, "speed: released unlock") } })
        b["an unlock", default: []].append(await ms { p.phone.unlock(v, mark: "home"); if await p.soon({ if case .unlocked = $0 { true } else { false } }) == nil { check(false, "speed: unlock") } })
        a["a code", default: []].append(await ms { if await CosignAsk.code([(6, ch)], entry: "entry-0", mine: mine, mark: "home") == nil { check(false, "speed: released code") } })
        b["a code", default: []].append(await ms { p.phone.code(blood); if await p.soon({ if case .code = $0 { true } else { false } }) == nil { check(false, "speed: code") } })
        if i % 5 == 0 {
            ch.close(); a["a session", default: []].append(try await ms { ch = try await open(); while !watch.connected { try await Task.sleep(nanoseconds: 50_000) } })
            p.phone.active(false); while p.watch.connected { try await Task.sleep(nanoseconds: 50_000) }
            b["a session", default: []].append(try await ms { p.phone.active(true); while !(p.phone.connected == k.id && p.watch.connected) { try await Task.sleep(nanoseconds: 50_000) } })
        }
    }
    for what in ["an unlock", "a code", "a session"] {
        let x = a[what]!.sorted(), y = b[what]!.sorted(), mx = x[x.count / 2], my = y[y.count / 2]
        print(String(format: "%@: released %.2f ms, Blood %.2f ms: %.2f of it (medians of %d and %d)", what as NSString, mx, my, my / mx, x.count, y.count))
    }
    if bad > 0 { print("speed: \(bad) went wrong") }
}
extension Pair {
    /// `news` with a finer look, for a time.
    func soon(_ f: (News) -> Bool) async -> News? {
        let end = Date().addingTimeInterval(4)
        while Date() < end { if let n = phone.take(f) { return n }; try? await Task.sleep(nanoseconds: 50_000) }
        return nil
    }
}
