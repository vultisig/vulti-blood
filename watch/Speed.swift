// The watch's calls into its core, timed by the names the app uses, so that ONE file times both:
// compile it once with UniFFI's vulti_ffi.swift and the Rust library, once with the drop-in and
// Blood's (watch/speed.sh). Also a small test: what the watch answers must open the vault.
// Written without a Swift compiler. Test vaults only, made here; nothing secret is printed.
import CryptoKit
import Foundation

private final class Keys: IdentityKeyProvider, @unchecked Sendable {
    let key = P256.Signing.PrivateKey(), pq = newPqIdentitySeed()
    func publicKey() throws -> Data { key.publicKey.x963Representation }
    func sign(message: Data) throws -> Data { try key.signature(for: message).derRepresentation }
    func pqSeed() throws -> Data { pq }
}

private final class Part: DeviceKeyProvider, @unchecked Sendable {
    let key = P256.KeyAgreement.PrivateKey()
    var own: Data { key.publicKey.x963Representation }
    func ecdh(peerPublicKey: Data) throws -> Data {
        let peer = try P256.KeyAgreement.PublicKey(x963Representation: peerPublicKey)
        return try key.sharedSecretFromKeyAgreement(with: peer).withUnsafeBytes { Data($0) }
    }
}

private func shares() throws -> [KeyShare] {
    let all = try (1...3).map { try SetupSession(deviceId: UInt8($0), context: Data("watch speed".utf8)) }
    let dealings = try all.map { try $0.dealing() }
    return try (1...3).map { me in
        var mine: [UInt8: Data] = [:]
        for (i, s) in all.enumerated() { mine[UInt8(i + 1)] = try s.shareFor(recipient: UInt8(me)) }
        return try all[me - 1].finalize(dealings: dealings, sharesForMe: mine)
    }
}

private struct Failed: Error { let what: String }
private func need(_ ok: Bool, _ what: String) throws { if !ok { throw Failed(what: what) } }

/// The median of 21 runs, each of as many calls as take about 20 ms; microseconds a call.
private func time(_ name: String, _ body: () throws -> Void) throws {
    func run(_ n: Int) throws -> Double {
        let from = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<n { try autoreleasepool { try body() } }
        return Double(DispatchTime.now().uptimeNanoseconds - from) / Double(n) / 1000
    }
    _ = try run(1)
    let n = max(1, min(20_000, Int(20_000 / max(1, try run(3)))))
    let all = try (0..<21).map { _ in try run(n) }.sorted()
    print("\(name)\t\(String(format: "%.4f", all[10]))\t\(String(format: "%.4f", all[0]))\t\(n)")
}

/// Prints `call <tab> median <tab> fastest <tab> calls a run`, in microseconds; the last line is `done`.
func watchSpeed() throws {
    let phone = Keys(), me = Keys(), part = Part(), own = part.own
    let k = try shares(), vault = try createVaultUnlocked(share: k[0]).vault, other = try createVaultUnlocked(share: try shares()[0]).vault
    let ask = try vault.unlockChallenge(), allowed = [ask, try other.unlockChallenge()]
    let seed = newEnrollSeed(), id = cosignerFirstId(), both = Data([1, 2])
    let sealed = try k.prefix(2).map { try sealEnrollPart(part: try enrollPart(share: $0, participants: both, newId: id, seed: seed), cosignerKey: own) }
    let open = try sealed.map { try openEnrollPart(key: part, ownKey: own, sealed: $0) }
    let publicShares = try k[0].publicShares()
    let share = try enrollCosigner(newId: id, publicShares: publicShares, parts: open)
    let kept = try share.toBytes()

    // The answer opens the vault, and a challenge that is not the vault's gets none.
    let answer = try cosignUnlock(share: share, challenge: ask, allowed: allowed)
    _ = try vault.unlock(publicShares: try shareWithCosigner(share: k[0], id: id).publicShares(), partials: [try k[0].partialUnlock(challenge: ask), answer])
    try need((try? cosignUnlock(share: share, challenge: ask, allowed: [allowed[1]])) == nil, "a challenge not allowed was answered")
    try need(share.vaultPublicKey() == k[0].vaultPublicKey(), "the vault's key")

    func session(_ purpose: SessionPurpose) throws -> (phone: SecureSession, watch: SecureSession) {
        let i = try SessionInitiator(purpose: purpose, identity: phone)
        let r = try SessionResponder(qr: i.qr(), identity: me, allowedPeers: nil)
        let f = try i.finish(response: r.response(), allowedPeers: nil)
        return (f.session, try r.complete(finishMessage: f.finishMessage))
    }
    let qr = try SessionInitiator(purpose: .sync, identity: phone).qr(), pins = [try ownIdentity(identity: phone)]
    let named = try qrWithVault(qr: qr, vaultName: "a vault")
    let s = try session(.sync)
    try need(s.watch.peerIdentity() == pins[0], "the phone's identity")

    try time("cosignerFirstId and cosignerLastId") { _ = (cosignerFirstId(), cosignerLastId()) }
    try time("splitQr, with a vault's name") { _ = try splitQr(text: named) }
    try time("readOffer") { _ = try readOffer(qr: qr) }
    try time("SessionResponder.init, pinned, and response") { _ = try SessionResponder(qr: qr, identity: me, allowedPeers: pins).response() }
    try time("a whole session, both ends") { _ = try session(.sync) }
    try time("openEnrollPart") { _ = try openEnrollPart(key: part, ownKey: own, sealed: sealed[0]) }
    try time("enrollCosigner") { _ = try enrollCosigner(newId: id, publicShares: publicShares, parts: open) }
    try time("KeyShare.fromBytes") { _ = try KeyShare.fromBytes(bytes: kept) }
    try time("KeyShare.toBytes") { _ = try share.toBytes() }
    try time("KeyShare.deviceId, epoch, vaultPublicKey") { _ = (share.deviceId(), share.epoch(), share.vaultPublicKey()) }
    try time("cosignUnlock") { _ = try cosignUnlock(share: share, challenge: ask, allowed: allowed) }
    for n in [300, 60_000] {
        let m = Data(repeating: 7, count: n)
        try time("SecureSession.seal, \(n) bytes") { _ = try s.watch.seal(plaintext: m) }
        let t = try session(.sync)   // Each message opens once, in order: the phone's seal is in the time.
        try time("SecureSession.open, \(n) bytes, with the phone's seal") {
            try need(try t.watch.open(ciphertext: try t.phone.seal(plaintext: m)).count == n, "a message")
        }
    }
    try time("newPqIdentitySeed") { _ = newPqIdentitySeed() }
    print("done")
}

#if !WATCH_SPEED_IN_APP
@main
enum Speed { static func main() { do { try watchSpeed() } catch { print("FAILED \(error)"); exit(1) } } }
#endif
