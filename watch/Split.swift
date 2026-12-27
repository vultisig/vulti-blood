// Where the time of four of the watch's calls goes, on the Blood core only: the app's name (the wrapper's class),
// the wrapper's typed call without the object, and the C function alone with a buffer of its own. For the rows of
// watch/Speed.swift that are over 1.00 (reports/handoff/ios/watch-2.md). Compiled in ONE module with the wrapper
// (watch/split.sh), so it can reach `VBMac` and `BloodObject`. Test shares made here; nothing secret is printed.
import CryptoKit
import Foundation
#if canImport(vulti_ffiFFI)
import vulti_ffiFFI
#endif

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
    let all = try (1...3).map { try SetupSession(deviceId: UInt8($0), context: Data("watch split".utf8)) }
    let dealings = try all.map { try $0.dealing() }
    return try (1...3).map { me in
        var mine: [UInt8: Data] = [:]
        for (i, s) in all.enumerated() { mine[UInt8(i + 1)] = try s.shareFor(recipient: UInt8(me)) }
        return try all[me - 1].finalize(dealings: dealings, sharesForMe: mine)
    }
}

/// The least and the median of 21 runs, each of as many calls as take about 20 ms; microseconds a call.
private func time(_ name: String, _ body: () throws -> Void) rethrows {
    func run(_ n: Int) throws -> Double {
        let from = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<n { try autoreleasepool { try body() } }
        return Double(DispatchTime.now().uptimeNanoseconds - from) / Double(n) / 1000
    }
    _ = try run(1)
    let n = max(1, min(20_000, Int(20_000 / max(0.001, try run(3)))))
    let all = try (0..<21).map { _ in try run(n) }.sorted()
    print("\(name)\t\(String(format: "%.3f", all[0]))\t\(String(format: "%.3f", all[10]))\t\(n)")
}

@main enum Split {
    static func main() {
        do { try run() } catch { print("FAILED \(type(of: error))"); exit(1) }
    }

    static func run() throws {
        let phone = Keys(), me = Keys()
        // The watch's share, made as watch/Speed.swift makes it: a co-signer's, enrolled by two devices.
        let k = try shares(), part = Part(), own = part.own, seed = newEnrollSeed(), id = cosignerFirstId(), both = Data([1, 2])
        let sealed = try k.prefix(2).map { try sealEnrollPart(part: try enrollPart(share: $0, participants: both, newId: id, seed: seed), cosignerKey: own) }
        let open = try sealed.map { try openEnrollPart(key: part, ownKey: own, sealed: $0) }
        let share = try enrollCosigner(newId: id, publicShares: try k[0].publicShares(), parts: open), kept = try share.toBytes()
        let i = try SessionInitiator(purpose: .sync, identity: phone)
        let r = try SessionResponder(qr: i.qr(), identity: me, allowedPeers: nil)
        let f = try i.finish(response: r.response(), allowedPeers: nil)
        let watch = try r.complete(finishMessage: f.finishMessage), m = Data(repeating: 7, count: 300)
        let cap = 1 << 16, out = UnsafeMutablePointer<UInt8>.allocate(capacity: cap)
        defer { out.deallocate() }
        print("call\tleast\tmedian\tcalls a run")

        time("constants: the app's name") { _ = (cosignerFirstId(), cosignerLastId()) }
        try time("constants: VBMac") { _ = (try VBMac.cosignerFirstId(), try VBMac.cosignerLastId()) }
        time("constants: C alone") { _ = (vb_mac_cosigner_first_id(out, cap), vb_mac_cosigner_last_id(out, cap)) }

        try time("fromBytes: the app's name (with the object's end)") { _ = try KeyShare.fromBytes(bytes: kept) }
        try time("fromBytes: VBMac, and objectEnd") { _ = try VBMac.objectEnd(object: try VBMac.keyShareFromBytes(bytes: kept)) }
        kept.withUnsafeBytes { b in
            let p = b.bindMemory(to: UInt8.self).baseAddress
            time("fromBytes: C alone, and object_end") {
                let got = vb_mac_key_share_from_bytes(p, b.count, out, cap); guard got == 9 else { fatalError("from_bytes gave \(got), tag \(out[0])") }
                let n = UnsafeRawPointer(out + 1).loadUnaligned(as: UInt64.self)
                _ = vb_mac_object_end(n, out, cap)
            }
        }

        time("deviceId, epoch, vaultPublicKey: the app's names") { _ = (share.deviceId(), share.epoch(), share.vaultPublicKey()) }
        try BloodObject.held([share.object]) { n in
            try time("vaultPublicKey: VBMac") { _ = try VBMac.keyShareVaultPublicKey(share: n[0]) }
            time("vaultPublicKey: C alone") { _ = vb_mac_key_share_vault_public_key(n[0], out, cap) }
            time("deviceId: C alone") { _ = vb_mac_key_share_device_id(n[0], out, cap) }
        }

        try time("seal 300: the app's name") { _ = try watch.seal(plaintext: m) }
        try BloodObject.held([watch.object]) { n in
            try time("seal 300: VBMac") { _ = try VBMac.secureSessionSeal(session: n[0], plaintext: m) }
            m.withUnsafeBytes { b in
                let p = b.bindMemory(to: UInt8.self).baseAddress
                time("seal 300: C alone") { _ = vb_mac_secure_session_seal(n[0], p, b.count, out, cap) }
            }
        }
        time("newPqIdentitySeed: the app's name") { _ = newPqIdentitySeed() }
        time("newPqIdentitySeed: C alone") { _ = vb_mac_new_pq_identity_seed(out, cap) }
        print("done")
    }
}
