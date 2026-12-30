// A phone and the vault's second device on UniFFI's own Swift and the Rust library. Only plain values go in and
// out: the watch's module has types of the same names from the drop-in.
import Crypto
import Foundation
import RustCore

private final class Keys: IdentityKeyProvider, @unchecked Sendable {
    let key = P256.Signing.PrivateKey(), pq = newPqIdentitySeed()
    func publicKey() throws -> Data { key.publicKey.x963Representation }
    func sign(message: Data) throws -> Data { try key.signature(for: message).derRepresentation }
    func pqSeed() throws -> Data { pq }
}

public final class RustOffer: @unchecked Sendable {
    fileprivate let i: SessionInitiator
    public var qr: String { i.qr() }
    fileprivate init(_ i: SessionInitiator) { self.i = i }
    public func finish(_ response: Data, allowed: [Data]?) throws -> (finish: Data, session: RustSession) {
        let r = try i.finish(response: response, allowedPeers: allowed)
        return (r.finishMessage, RustSession(r.session))
    }
}

public final class RustSession: @unchecked Sendable {
    private let s: SecureSession
    fileprivate init(_ s: SecureSession) { self.s = s }
    public func seal(_ d: Data) throws -> Data { try s.seal(plaintext: d) }
    public func open(_ d: Data) throws -> Data { try s.open(ciphertext: d) }
    public var peer: Data { s.peerIdentity() }
}

public final class RustVault: @unchecked Sendable {
    private var k: [KeyShare]
    private let vault: Vault
    public init() throws {
        let all = try (1...3).map { try SetupSession(deviceId: UInt8($0), context: Data("watch linux".utf8)) }
        let dealings = try all.map { try $0.dealing() }
        k = try (1...3).map { me in
            var mine: [UInt8: Data] = [:]
            for (i, s) in all.enumerated() { mine[UInt8(i + 1)] = try s.shareFor(recipient: UInt8(me)) }
            return try all[me - 1].finalize(dealings: dealings, sharesForMe: mine)
        }
        vault = try Vault.create(share: k[0])
    }
    public var challenge: Data { try! vault.unlockChallenge() }
    public var vaultKey: Data { k[0].vaultPublicKey() }
    public var epoch: UInt32 { k[0].epoch() }
    public var publicShares: Data { try! k[0].publicShares() }
    /// Both parts for co-signer `id`, sealed to its key.
    public func parts(_ id: UInt8, for key: Data) throws -> [Data] {
        let seed = newEnrollSeed()
        return try k.prefix(2).map { try sealEnrollPart(part: try enrollPart(share: $0, participants: Data([1, 2]), newId: id, seed: seed), cosignerKey: key) }
    }
    /// The co-signer's share as the released watch app makes and stores it: by the Rust core.
    public func shareMadeByRust(_ id: UInt8) throws -> Data {
        let seed = newEnrollSeed()
        return try enrollCosigner(newId: id, publicShares: publicShares, parts: try k.prefix(2).map { try enrollPart(share: $0, participants: Data([1, 2]), newId: id, seed: seed) }).toBytes()
    }
    /// What the Rust core answers with a stored share, as after going back to the released app.
    public func rustAnswers(_ stored: Data, allowed: [Data]) throws -> Data {
        let share = try KeyShare.fromBytes(bytes: stored)
        guard try share.toBytes() == stored, share.vaultPublicKey() == vaultKey else { throw CocoaError(.coderInvalidValue) }
        return try cosignUnlock(share: share, challenge: challenge, allowed: allowed)
    }
    /// The vault opens with this device's share and the watch's answer.
    public func opens(_ id: UInt8, with partial: Data) -> Bool {
        (try? vault.unlock(publicShares: try shareWithCosigner(share: k[0], id: id).publicShares(), partials: [try k[0].partialUnlock(challenge: challenge), partial])) != nil
    }
    public func newKeys() throws {
        let s = try k.prefix(2).map { try ReshareSession(current: $0, participants: Data([1, 2])) }
        let dealings = try s.map { try $0.dealing() }, old = publicShares
        k = try (1...3).map { me in
            var mine: [UInt8: Data] = [:]
            for (i, x) in s.enumerated() { mine[UInt8(i + 1)] = try x.shareFor(recipient: UInt8(me)) }
            return try reshareFinalize(deviceId: UInt8(me), oldPublicShares: old, participants: Data([1, 2]), dealings: dealings, sharesForMe: mine)
        }
    }
}

public final class RustPhone: @unchecked Sendable {
    private let keys = Keys()
    public init() {}
    public var identity: Data { try! ownIdentity(identity: keys) }
    public func offer(cosign: Bool) throws -> RustOffer { RustOffer(try SessionInitiator(purpose: cosign ? .cosign : .sync, identity: keys)) }
}
