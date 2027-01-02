// The phone's engine in Blood (blood/watch_phone), and a vault of three devices on the Blood core, for a watch on another
// core. Only plain values go in and out: the watch's module has types of the same names.
import Crypto
import Foundation
import vulti_ffiFFI

private final class Keys: IdentityKeyProvider, @unchecked Sendable {
    let key = P256.Signing.PrivateKey(), pq = newPqIdentitySeed()
    func publicKey() throws -> Data { key.publicKey.x963Representation }
    func sign(message: Data) throws -> Data { try key.signature(for: message).derRepresentation }
    func pqSeed() throws -> Data { pq }
}

public final class BloodVault: @unchecked Sendable {
    fileprivate var k: [KeyShare], old: [KeyShare] = []
    fileprivate let vault: Vault, decoy: Vault, decoyShare: [KeyShare], entries: [Entry]
    fileprivate var unlocked: UnlockedVault
    public static let secret = "JBSWY3DPEHPK3PXP"
    private static func shares() throws -> [KeyShare] {
        let all = try (1...3).map { try SetupSession(deviceId: UInt8($0), context: Data("wrist".utf8)) }
        let dealings = try all.map { try $0.dealing() }
        return try (1...3).map { me in
            var mine: [UInt8: Data] = [:]
            for (i, s) in all.enumerated() { mine[UInt8(i + 1)] = try s.shareFor(recipient: UInt8(me)) }
            return try all[me - 1].finalize(dealings: dealings, sharesForMe: mine)
        }
    }
    public init(codes: Int = 1) throws {
        k = try Self.shares(); decoyShare = k
        let new = try createVaultUnlocked(share: k[0])
        vault = new.vault; unlocked = new.unlocked
        decoy = try new.unlocked.createDecoy(share: k[0])
        entries = try (0..<codes).map { n in
            Entry(id: "entry-\(n)", host: "bank\(n).example", username: "al", password: "pw", notes: "", quick: true, createdAt: 1, updatedAt: 1, deleted: false,
                  totp: try totpFromSecret(secret: Self.secret, issuer: "Bank é\"\\", account: "al"))
        }
    }
    public var vaultKey: Data { k[0].vaultPublicKey() }
    public var epoch: UInt32 { k[0].epoch() }
    /// The other device's part for the new co-signer, by the engine's own `sealed_part`: what helper.blood gives.
    public func otherPart(_ id: UInt8, seed: Data, key: Data) throws -> Data {
        try sealEnrollPart(part: try enrollPart(share: k[1], participants: Data([1, 2]), newId: id, seed: seed), cosignerKey: key)
    }
    /// For the watch's side of a test: the vault as files.
    public func shareBytes(_ n: Int) -> Data { try! k[n].toBytes() }
    public var vaultBytes: Data { try! vault.toBytes() }
    public func newKeys() throws {
        let s = try k.prefix(2).map { try ReshareSession(current: $0, participants: Data([1, 2])) }
        let dealings = try s.map { try $0.dealing() }, public_ = try k[0].publicShares()
        k = try (1...3).map { me in
            var mine: [UInt8: Data] = [:]
            for (i, x) in s.enumerated() { mine[UInt8(i + 1)] = try x.shareFor(recipient: UInt8(me)) }
            return try reshareFinalize(deviceId: UInt8(me), oldPublicShares: public_, participants: Data([1, 2]), dealings: dealings, sharesForMe: mine)
        }
    }
}

public enum News: Equatable, Sendable {
    case changed, advertise(Data), range(ask: String, theirs: Data), left(id: UInt8, pin: Data, marks: [String])
    /// `opens`: what the watch helped to open is the vault itself.
    case unlocked(id: UInt8, name: String, near: String, opens: Bool), noUnlock, held, saidNo, lock, shown, erased(id: UInt8, pin: Data), code(secret: String, whole: Bool, id: UInt8, name: String), noCode, declined
    case part(id: UInt8, seed: Data, key: Data, pin: Data, name: String), added(id: UInt8, pin: Data, key: Data, name: String, epoch: UInt32), notAdded(String)
}
public struct Known: Sendable {
    public var id: UInt8, pin: Data, name: String, epoch: UInt32
    public init(id: UInt8, pin: Data, name: String, epoch: UInt32) { self.id = id; self.pin = pin; self.name = name; self.epoch = epoch }
}

public final class BloodPhone: @unchecked Sendable {
    private let keys = Keys(), h: UInt64, lock = NSLock()
    private var skip: UInt64 = 0, news: [News] = [], pumping = false, last: BloodVault?
    /// Where its messages go: throws when the other app did not get one.
    public var send: (@Sendable (Data) async throws -> Void)?
    /// The radio: this token goes on the air.
    public var air: (@Sendable (Data) -> Void)?
    private var _sent = 0
    /// Messages that went.
    public var sent: Int { lock.withLock { _sent } }

    public init(name: String, most: Int) throws {
        let secret = keys.key.rawRepresentation, point = keys.key.publicKey.x963Representation, seed = keys.pq
        h = try Self.call { out, n in
            name.data(using: .utf8)!.withB { a, an in secret.withB { b, bn in point.withB { c, cn in seed.withB { d, dn in vb_mac_test_wrist_new(a, an, b, bn, c, cn, d, dn, UInt64(most), out, n) } } } }
        } read: { try $0.u64() }
    }
    deinit { var o: UInt8 = 0; _ = vb_mac_test_wrist_end(h, &o, 1) }
    public var pin: Data { try! ownIdentity(identity: keys) }

    private static func call<T>(_ f: (UnsafeMutablePointer<UInt8>, Int) -> Int32, read: (inout VBReader) throws -> T) throws -> T {
        try VBMac.library.require("vb_mac_test_wrist", room: 1 << 18, f) { r in
            guard try r.u8() == 0 else { throw CocoaError(.coderInvalidValue) }
            return try read(&r)
        }
    }
    /// Under freed.c: the same call on a stack of its own, which is searched after it, and the registers.
    private static let apart = dlsym(nil, "wrist_apart").map { unsafeBitCast($0, to: (@convention(c) (UInt64, UInt64, UnsafePointer<UInt8>?, Int, UInt64, UnsafeMutablePointer<UInt8>?, Int) -> Int32).self) }
    private var now: UInt64 { UInt64(Date().timeIntervalSince1970 * 1000) + skip }
    @discardableResult private func op(_ n: UInt64, _ a: (VBFrame) throws -> Void = { _ in }) -> Data {
        let f = VBFrame()
        do {
            try a(f)
            return try Self.call { out, room in
                if let apart = Self.apart { return apart(h, n, f.bytes, f.count, now, out, room) }
                return vb_mac_test_wrist(h, n, f.bytes, f.count, now, out, room)
            } read: { try $0.bytes() }
        } catch { fatalError("the engine's call \(n): \(error)") }
    }
    /// One thing done, then what came of it: its messages go, one at a time, and its news are kept.
    private func act(_ n: UInt64, _ a: (VBFrame) throws -> Void = { _ in }) -> Data {
        let (d, start) = lock.withLock { () -> (Data, Bool) in let d = op(n, a); drain(); defer { pumping = true }; return (d, !pumping) }
        if start { Task.detached { await self.pump() } }
        return d
    }
    private func pump() async {
        while true {
            let m = lock.withLock { () -> Data? in let m = op(14); if m.isEmpty { pumping = false }; return m.isEmpty ? nil : m }
            guard let m else { return }
            var ok = true
            do { try await send?(m) } catch { ok = false }
            lock.withLock { _sent += 1; op(3) { $0.u8(ok ? 1 : 0) }; drain() }
        }
    }
    private func drain() {
        while true {
            let d = op(15)
            if d.isEmpty { return }
            let n = try! d.withUnsafeBytes { var r = VBReader($0); return try read(&r) }
            if case .advertise(let t) = n { air?(t) } else { news.append(n) }
        }
    }
    private func read(_ r: inout VBReader) throws -> News {
        switch try r.u8() {
        case 1: return .changed
        case 2: return .advertise(try r.bytes())
        case 3: return .range(ask: try r.string(), theirs: try r.bytes())
        case 4: return .left(id: try r.u8(), pin: try r.bytes(), marks: try r.list { try $0.string() })
        case 5:
            let u = UnlockedVault(number: try r.u64()), id = try r.u8(), name = try r.string(), near = try r.string()
            // It opens what the vault sealed, if it is the vault's.
            let ask = Data("a question".utf8), opens = last.map { $0.unlocked.cosignProofOk(request: ask, proof: u.cosignProof(request: ask)) } ?? false
            return .unlocked(id: id, name: name, near: near, opens: opens)
        case 6: return .noUnlock
        case 7: let t = try VBMac.Totp(from: &r); return .code(secret: t.secret, whole: t.piece == 0, id: try r.u8(), name: try r.string())
        case 8: return .noCode
        case 9: return .declined
        case 10: return .part(id: try r.u8(), seed: try r.bytes(), key: try r.bytes(), pin: try r.bytes(), name: try r.string())
        case 11: return .added(id: try r.u8(), pin: try r.bytes(), key: try r.bytes(), name: try r.string(), epoch: try r.u32())
        case 12: return .notAdded(try r.string())
        case 13: return .held
        case 14: return .saidNo
        case 15: return .lock
        case 17: return .shown
        case 16: return .erased(id: try r.u8(), pin: try r.bytes())
        default: throw CocoaError(.coderInvalidValue)
        }
    }

    // What the app does with it.
    public func heard(_ m: Data) { _ = act(1) { $0.restBytes(m) } }
    public func active(_ on: Bool) { _ = act(2) { $0.u8(on ? 1 : 0) } }
    public func tick() { _ = act(4) }
    /// The time goes on by this much at once.
    public func wait(_ ms: UInt64) { lock.withLock { skip += ms }; tick() }
    public func home(_ mark: String, _ known: [Known]) {
        _ = act(5) { f in try f.string(mark); try f.list(known) { k in f.u8(k.id); try f.bytes(k.pin); try f.string(k.name); f.u32(k.epoch) } }
    }
    /// Removed ones that may still hold their part.
    public func listen(_ who: [Known]) { _ = act(28) { f in try f.list(who) { k in f.u8(k.id); try f.bytes(k.pin); try f.string(k.name); f.u32(k.epoch) } } }
    public func unlock(_ v: BloodVault, decoy: Bool = false, mark: String, share: Int = 0) {
        lock.withLock { last = v }
        let epoch = v.epoch
        try! BloodObject.held([v.k[share].object, (decoy ? v.decoy : v.vault).object]) { n in
            _ = act(6) { f in f.u64(n[0]); f.u64(n[1]); f.u32(epoch); try f.string(mark) }
        }
    }
    public func givePieces(_ v: BloodVault, mark: String) {
        let e = VBFrame(), vaultKey = v.vaultKey; try! e.list(v.entries) { try $0.write(to: e) }
        try! BloodObject.held([v.unlocked.object]) { n in _ = act(7) { f in f.u64(n[0]); try f.bytes(e.data); try f.string(mark); try f.bytes(vaultKey) } }
    }
    /// This device's piece of an entry's code.
    public final class Mine: @unchecked Sendable { fileprivate let e: Entry; public var text: String { e.totp!.secret }; public init(_ v: BloodVault, _ n: Int = 0, of me: UInt8 = 1) { e = try! v.unlocked.codePieces(entries: v.entries, me: me)[n] } }
    /// The code of an entry, from this device's piece of it.
    public func code(_ m: Mine) {
        let mine = m.e
        _ = act(8) { f in try f.string(mine.id); try mine.totp!.write(to: f) }
    }
    public func add(_ v: BloodVault, owners: [UInt8: Data], names: [UInt8: String], mark: String, taken: [UInt8] = [], decoy: Bool = true, again kept: String? = nil) -> (id: UInt8, seed: Data)? {
        let e = VBFrame(); try! e.list(v.entries) { try $0.write(to: e) }
        let epoch = v.epoch, vaultKey = v.vaultKey, challenge = decoy ? try! v.decoy.unlockChallenge() : Data()
        let d = try! BloodObject.held([v.k[0].object, v.vault.object, v.unlocked.object]) { n in
            act(kept == nil ? 9 : 27) { f in
                if let kept { try f.string(kept) }
                f.u64(n[0]); f.u64(n[1]); f.u64(n[2]); f.u8(1); f.u32(epoch)
                try f.list(owners.sorted { $0.key < $1.key }) { f.u8($0.key); try f.bytes($0.value) }
                try f.list(names.sorted { $0.key < $1.key }) { f.u8($0.key); try f.bytes(Data($0.value.utf8)) }
                try f.bytes(vaultKey); try f.bytes(challenge); try f.string(mark); try f.bytes(Data(taken)); try f.bytes(e.data)
            }
        }
        if d.isEmpty { return nil }
        return try! d.withUnsafeBytes { var r = VBReader($0); return (try r.u8(), try r.bytes()) }
    }
    public func offerWatch(other: UInt8) { _ = act(10) { $0.u8(other) } }
    public func part(_ sealed: Data) { _ = act(11) { $0.restBytes(sealed) } }
    public func cancel() { _ = act(12) }
    public func ranged(_ ask: String, token: Data) { _ = act(13) { f in try f.string(ask); try f.bytes(token) } }
    public var connected: UInt8? { let d = lock.withLock { op(16) }; return d[d.startIndex] == 0 ? nil : d[d.startIndex] }
    /// The part of `otherPart` as helper.blood gives it.
    public func enginePart(_ v: BloodVault, _ id: UInt8, seed: Data, key: Data) -> Data {
        try! BloodObject.held([v.k[1].object]) { n in lock.withLock { op(18) { f in f.u64(n[0]); f.u8(2); f.u8(1); f.u8(id); try f.bytes(seed); try f.bytes(key) } } }
    }
    public func pieceName(_ m: Mine) -> String { let d = lock.withLock { op(17) { try m.e.totp!.write(to: $0) } }; return try! d.withUnsafeBytes { var r = VBReader($0); return try r.string() } }
    // The other device's side and its asker (helper.blood), as messages.
    private func plain(_ n: UInt64, _ a: (VBFrame) throws -> Void = { _ in }) -> Data { lock.withLock { op(n, a) } }
    public func askRequest(_ v: BloodVault, linked: Bool, id: UInt8, host: UInt8, seed: Data) -> Data {
        try! BloodObject.held([v.vault.object]) { n in plain(19) { f in f.u8(linked ? 1 : 0); f.u8(id); f.u8(host); try f.bytes(seed); f.u64(n[0]) } }
    }
    /// 0 nothing, 1 ready, 2 its part, 3 no.
    public func askHeard(_ m: Data) -> (UInt8, Data) { let d = plain(20) { $0.restBytes(m) }; return (d[d.startIndex], Data(d.dropFirst())) }
    public func askKey(_ v: BloodVault, key: Data, pin: Data, name: String) -> Data {
        try! BloodObject.held([v.unlocked.object]) { n in plain(21) { f in f.u64(n[0]); try f.bytes(key); try f.bytes(pin); try f.string(name) } }
    }
    public func askDone(_ entry: Data) -> Data { plain(22) { $0.restBytes(entry) } }
    public func askEnd() -> Data { plain(23) }
    public func helper(_ v: BloodVault, linked: Bool, me: UInt8 = 2, host: UInt8 = 1, members: [UInt8] = [1, 2, 3], decoy: Bool = false) -> Bool {
        try! BloodObject.held([v.k[1].object, v.unlocked.object]) { n in
            plain(24) { f in f.u8(linked ? 1 : 0); f.u64(n[0]); f.u64(n[1]); f.u8(me); f.u8(host); try f.bytes(Data(members)); f.u8(decoy ? 1 : 0) }
        }.first == 1
    }
    public func helped(_ m: Data) -> (over: Bool, say: Data?, kept: Data?) {
        let d = plain(25) { $0.restBytes(m) }
        return try! d.withUnsafeBytes { var r = VBReader($0); let o = try r.bool(), a = try r.bytes(), b = try r.bytes(); return (o, a.isEmpty ? nil : a, b.isEmpty ? nil : b) }
    }
    public func added(_ new: String, to kept: [String]) -> Data { plain(26) { f in try f.string(new); try f.list(kept) { try f.string($0) } } }
    /// The news so far, taken away: only those that `f` names.
    public func take(_ f: (News) -> Bool) -> News? { lock.withLock { news.firstIndex(where: f).map { news.remove(at: $0) } } }
    public func forget() { lock.withLock { news = [] } }
}
private extension Data {
    func withB<T>(_ f: (UnsafePointer<UInt8>, Int) -> T) -> T { withUnsafeBytes { f($0.bindMemory(to: UInt8.self).baseAddress!, $0.count) } }
}
