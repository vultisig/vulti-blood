// Written by mac/swift/App/keys.py. Do not edit. NEVER COMPILED (../README.md).
//
// The core's classes that hold key shares, held by Blood: Swift has a number.
// VULTI_BLOOD_KEYS: only for a build in which every function that takes one of them
// is Blood's. There is none yet; keys.py says why.
#if VULTI_BLOOD && VULTI_BLOOD_KEYS
import Foundation

enum BloodKeys {
    /// A call that the core's version can refuse. There is no Rust to ask instead: the
    /// share is in Blood alone. After a trap the object is lost and was not wiped
    /// (BloodObject.use), so the app must lock, as for any error it does not know.
    static func call<T>(_ name: StaticString, _ body: () throws -> T) throws -> T {
        guard BloodCore.usable else { throw VultiError.Other(reason: "Vulti cannot open this vault's keys.") }
        do { return try body() } catch let e as VBMac.MacError {
            throw VultiError(e)
        } catch let trap as VBTrap {
            Log.net("blood: \(name) trapped, code \(trap.code)")
        } catch let e as VultiError {
            throw e
        } catch {
            Log.net("blood: \(name) failed")
        }
        throw VultiError.Other(reason: "Vulti stopped a step that went wrong. Lock and unlock again.")
    }

    /// A call that the core's version cannot refuse. No answer can be made up, so the
    /// app stops; what the library held goes with it.
    static func must<T>(_ name: StaticString, _ body: () throws -> T) -> T {
        guard BloodCore.usable else { fatalError("blood: a library of another version") }
        do { return try body() } catch { fatalError("blood: \(name) gave no answer") }
    }
}

private extension BloodObject {
    /// As `use`, for an object that must be there.
    func held<T>(_ body: (UInt64) throws -> T) throws -> T {
        guard let r = try use(body) else { throw VultiError.Other(reason: "Vulti no longer holds this key. Lock and unlock again.") }
        return r
    }
}

private func sshKey(_ k: VBMac.SshKey) -> SshKey { SshKey(keyId: k.keyId, publicKey: k.publicKey) }
private func markedPicture(_ m: VBMac.MarkedPicture) -> MarkedPicture { MarkedPicture(rgba: m.rgba, width: m.width, height: m.height) }

public final class KeyShare: @unchecked Sendable {
    fileprivate let object: BloodObject
    private let deviceIdKept: UInt8
    private let epochKept: UInt32
    private let membersKept: Data
    private let hasEmergencyKeyKept: Bool
    private let isOneDeviceKept: Bool
    private let sealedKeyKept: Data?
    private let hasSigningRootKept: Bool
    private let signingEpochKept: UInt32?
    private let vaultPublicKeyKept: Data

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "KeyShare")
        deviceIdKept = try BloodKeys.call("keyShareDeviceId") { try o.held { try VBMac.keyShareDeviceId(share: $0) } }
        epochKept = try BloodKeys.call("keyShareEpoch") { try o.held { try VBMac.keyShareEpoch(share: $0) } }
        membersKept = try BloodKeys.call("keyShareMembers") { try o.held { try VBMac.keyShareMembers(share: $0) } }
        hasEmergencyKeyKept = try BloodKeys.call("keyShareHasEmergencyKey") { try o.held { try VBMac.keyShareHasEmergencyKey(share: $0) } }
        isOneDeviceKept = try BloodKeys.call("keyShareIsOneDevice") { try o.held { try VBMac.keyShareIsOneDevice(share: $0) } }
        sealedKeyKept = try BloodKeys.call("keyShareSealedKey") { try o.held { try VBMac.keyShareSealedKey(share: $0) } }
        hasSigningRootKept = try BloodKeys.call("keyShareHasSigningRoot") { try o.held { try VBMac.keyShareHasSigningRoot(share: $0) } }
        signingEpochKept = try BloodKeys.call("keyShareSigningEpoch") { try o.held { try VBMac.keyShareSigningEpoch(share: $0) } }
        vaultPublicKeyKept = try BloodKeys.call("keyShareVaultPublicKey") { try o.held { try VBMac.keyShareVaultPublicKey(share: $0) } }
        object = o
    }

    public func deviceId() -> UInt8 { deviceIdKept }

    public func epoch() -> UInt32 { epochKept }

    public func hasEmergencyKey() -> Bool { hasEmergencyKeyKept }

    public func hasSigningRoot() -> Bool { hasSigningRootKept }

    public func isOneDevice() -> Bool { isOneDeviceKept }

    public func members() -> Data { membersKept }

    public func partialUnlock(challenge: Data) throws -> Data {
        try BloodKeys.call("keySharePartialUnlock") { try object.held { nSelf in try VBMac.keySharePartialUnlock(share: nSelf, challenge: challenge) } }
    }

    public func publicShares() throws -> Data {
        try BloodKeys.call("keySharePublicShares") { try object.held { nSelf in try VBMac.keySharePublicShares(share: nSelf) } }
    }

    public func sealedKey() -> Data? { sealedKeyKept }

    public func signingEpoch() -> UInt32? { signingEpochKept }

    public func sshCosign(keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        try BloodKeys.call("keyShareSshCosign") { try object.held { nSelf in try VBMac.keyShareSshCosign(share: nSelf, keyId: keyId, data: data, asker: asker, commitment: commitment) } }
    }

    public func sshNewKey() throws -> SshKey {
        try BloodKeys.call("keyShareSshNewKey") { try object.held { nSelf in try sshKey(VBMac.keyShareSshNewKey(share: nSelf)) } }
    }

    public func sshPublicKey(keyId: Data) throws -> Data {
        try BloodKeys.call("keyShareSshPublicKey") { try object.held { nSelf in try VBMac.keyShareSshPublicKey(share: nSelf, keyId: keyId) } }
    }

    public func sshSealedShare(deviceKey: Data) throws -> Data {
        try BloodKeys.call("keyShareSshSealedShare") { try object.held { nSelf in try VBMac.keyShareSshSealedShare(share: nSelf, deviceKey: deviceKey) } }
    }

    public func sshSign(keyId: Data) throws -> SshSignSession {
        try SshSignSession(number: try BloodKeys.call("keyShareSshSign") { try object.held { nSelf in try VBMac.keyShareSshSign(share: nSelf, keyId: keyId) } })
    }

    public func toBytes() throws -> Data {
        try BloodKeys.call("keyShareToBytes") { try object.held { nSelf in try VBMac.keyShareToBytes(share: nSelf) } }
    }

    public func vaultPublicKey() -> Data { vaultPublicKeyKept }

    public func withSealedKey(sealed: Data) -> KeyShare {
        try! KeyShare(number: BloodKeys.must("keyShareWithSealedKey") { try object.held { nSelf in try VBMac.keyShareWithSealedKey(share: nSelf, sealed: sealed) } })
    }

    public static func fromBytes(bytes: Data) throws -> KeyShare {
        try KeyShare(number: try BloodKeys.call("keyShareFromBytes") { try VBMac.keyShareFromBytes(bytes: bytes) })
    }
}

public final class SetupSession: @unchecked Sendable {
    fileprivate let object: BloodObject
    private let membersKept: Data

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "SetupSession")
        membersKept = try BloodKeys.call("setupSessionMembers") { try o.held { try VBMac.setupSessionMembers(session: $0) } }
        object = o
    }

    public convenience init(deviceId: UInt8, context: Data) throws {
        try self.init(number: try BloodKeys.call("setupSessionNew") { try VBMac.setupSessionNew(deviceId: deviceId, context: context) })
    }

    public func dealing() throws -> Data {
        try BloodKeys.call("setupSessionDealing") { try object.held { nSelf in try VBMac.setupSessionDealing(session: nSelf) } }
    }

    public func finalize(dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
        try KeyShare(number: try BloodKeys.call("setupSessionFinalize") { try object.held { nSelf in try VBMac.setupSessionFinalize(session: nSelf, dealings: dealings, sharesForMe: sharesForMe.map { .init(device: $0.key, share: $0.value) }) } })
    }

    public func members() -> Data { membersKept }

    public func shareFor(recipient: UInt8) throws -> Data {
        try BloodKeys.call("setupSessionShareFor") { try object.held { nSelf in try VBMac.setupSessionShareFor(session: nSelf, recipient: recipient) } }
    }

    public static func oneDevice(deviceId: UInt8, context: Data) throws -> SetupSession {
        try SetupSession(number: try BloodKeys.call("setupSessionOneDevice") { try VBMac.setupSessionOneDevice(deviceId: deviceId, context: context) })
    }

    public static func twoDevices(deviceId: UInt8, context: Data) throws -> SetupSession {
        try SetupSession(number: try BloodKeys.call("setupSessionTwoDevices") { try VBMac.setupSessionTwoDevices(deviceId: deviceId, context: context) })
    }
}

public final class ReshareSession: @unchecked Sendable {
    fileprivate let object: BloodObject

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "ReshareSession")
        object = o
    }

    public convenience init(current: KeyShare, participants: Data) throws {
        try self.init(number: try BloodKeys.call("reshareSessionNew") { try current.object.held { nCurrent in try VBMac.reshareSessionNew(current: nCurrent, participants: participants) } })
    }

    public func dealing() throws -> Data {
        try BloodKeys.call("reshareSessionDealing") { try object.held { nSelf in try VBMac.reshareSessionDealing(session: nSelf) } }
    }

    public func shareFor(recipient: UInt8) throws -> Data {
        try BloodKeys.call("reshareSessionShareFor") { try object.held { nSelf in try VBMac.reshareSessionShareFor(session: nSelf, recipient: recipient) } }
    }
}

public final class SshShare: @unchecked Sendable {
    fileprivate let object: BloodObject
    private let deviceIdKept: UInt8
    private let epochKept: UInt32

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "SshShare")
        deviceIdKept = try BloodKeys.call("sshShareDeviceId") { try o.held { try VBMac.sshShareDeviceId(share: $0) } }
        epochKept = try BloodKeys.call("sshShareEpoch") { try o.held { try VBMac.sshShareEpoch(share: $0) } }
        object = o
    }

    public func cosign(keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        try BloodKeys.call("sshShareCosign") { try object.held { nSelf in try VBMac.sshShareCosign(share: nSelf, keyId: keyId, data: data, asker: asker, commitment: commitment) } }
    }

    public func deviceId() -> UInt8 { deviceIdKept }

    public func epoch() -> UInt32 { epochKept }

    public func publicKey(keyId: Data) throws -> Data {
        try BloodKeys.call("sshSharePublicKey") { try object.held { nSelf in try VBMac.sshSharePublicKey(share: nSelf, keyId: keyId) } }
    }

    public func sign(keyId: Data) throws -> SshSignSession {
        try SshSignSession(number: try BloodKeys.call("sshShareSign") { try object.held { nSelf in try VBMac.sshShareSign(share: nSelf, keyId: keyId) } })
    }
}

public final class SshSignSession: @unchecked Sendable {
    fileprivate let object: BloodObject
    private let commitmentKept: Data

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "SshSignSession")
        commitmentKept = try BloodKeys.call("sshSignSessionCommitment") { try o.held { try VBMac.sshSignSessionCommitment(session: $0) } }
        object = o
    }

    public func commitment() -> Data { commitmentKept }

    public func finish(data: Data, cosigner: UInt8, cosigned: Data) throws -> Data {
        try BloodKeys.call("sshSignSessionFinish") { try object.held { nSelf in try VBMac.sshSignSessionFinish(session: nSelf, data: data, cosigner: cosigner, cosigned: cosigned) } }
    }
}

public final class HiddenPicture: @unchecked Sendable {
    fileprivate let object: BloodObject

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "HiddenPicture")
        object = o
    }

    public convenience init() {
        try! self.init(number: BloodKeys.must("hiddenPictureNew") { try VBMac.hiddenPictureNew() })
    }

    public func bytes() -> Data {
        BloodKeys.must("hiddenPictureBytes") { try object.held { nSelf in try VBMac.hiddenPictureBytes(picture: nSelf) } }
    }

    public func hide(rgba: Data, width: UInt32, height: UInt32) throws -> MarkedPicture {
        try BloodKeys.call("hiddenPictureHide") { try object.held { nSelf in try markedPicture(VBMac.hiddenPictureHide(picture: nSelf, rgba: rgba, width: width, height: height)) } }
    }

    public func seal(share: KeyShare) throws -> Data {
        try BloodKeys.call("hiddenPictureSeal") { try object.held { nSelf in try share.object.held { nShare in try VBMac.hiddenPictureSeal(picture: nSelf, share: nShare) } } }
    }

    public static func decoy() -> HiddenPicture {
        try! HiddenPicture(number: BloodKeys.must("hiddenPictureDecoy") { try VBMac.hiddenPictureDecoy() })
    }

    public static func fromBytes(bytes: Data) throws -> HiddenPicture {
        try HiddenPicture(number: try BloodKeys.call("hiddenPictureFromBytes") { try VBMac.hiddenPictureFromBytes(bytes: bytes) })
    }
}

public final class EmergencyKey: @unchecked Sendable {
    fileprivate let object: BloodObject
    private let epochKept: UInt32
    private let isHiddenKept: Bool

    /// Takes the object `number` over: it is ended when this goes.
    fileprivate init(number: UInt64) throws {
        let o = BloodObject(number, kind: "EmergencyKey")
        epochKept = try BloodKeys.call("emergencyKeyEpoch") { try o.held { try VBMac.emergencyKeyEpoch(key: $0) } }
        isHiddenKept = try BloodKeys.call("emergencyKeyIsHidden") { try o.held { try VBMac.emergencyKeyIsHidden(key: $0) } }
        object = o
    }

    public func epoch() -> UInt32 { epochKept }

    public func isHidden() -> Bool { isHiddenKept }

    public func isKeyOf(picture: HiddenPicture) -> Bool {
        BloodKeys.must("emergencyKeyIsKeyOf") { try object.held { nSelf in try picture.object.held { nPicture in try VBMac.emergencyKeyIsKeyOf(key: nSelf, picture: nPicture) } } }
    }

    public func shareFor(own: KeyShare) throws -> KeyShare {
        try KeyShare(number: try BloodKeys.call("emergencyKeyShareFor") { try object.held { nSelf in try own.object.held { nOwn in try VBMac.emergencyKeyShareFor(key: nSelf, own: nOwn) } } })
    }

    public static func fromPicture(rgba: Data, width: UInt32, height: UInt32) throws -> EmergencyKey {
        try EmergencyKey(number: try BloodKeys.call("emergencyKeyFromPicture") { try VBMac.emergencyKeyFromPicture(rgba: rgba, width: width, height: height) })
    }

    public static func `open`(text: String, passphrase: String) throws -> EmergencyKey {
        try EmergencyKey(number: try BloodKeys.call("emergencyKeyOpen") { try VBMac.emergencyKeyOpen(text: text, passphrase: passphrase) })
    }
}

// MARK: functions that take or give one

public func addDeviceFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("addDeviceFinalize") { try VBMac.addDeviceFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe.map { .init(device: $0.key, share: $0.value) }) })
}

public func emergencyFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("emergencyFinalize") { try VBMac.emergencyFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe.map { .init(device: $0.key, share: $0.value) }) })
}

public func newKeysFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("newKeysFinalize") { try VBMac.newKeysFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe.map { .init(device: $0.key, share: $0.value) }) })
}

public func reshareFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("reshareFinalize") { try VBMac.reshareFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe.map { .init(device: $0.key, share: $0.value) }) })
}

public func sealEmergencyCode(share: KeyShare, spare: Data, passphrase: String, vaultName: String) throws -> String {
    try BloodKeys.call("sealEmergencyCode") { try share.object.held { nShare in try VBMac.sealEmergencyCode(share: nShare, spare: spare, passphrase: passphrase, vaultName: vaultName) } }
}

public func sealEmergencyKey(share: KeyShare, passphrase: String, vaultName: String) throws -> String {
    try BloodKeys.call("sealEmergencyKey") { try share.object.held { nShare in try VBMac.sealEmergencyKey(share: nShare, passphrase: passphrase, vaultName: vaultName) } }
}

public func cosignUnlock(share: KeyShare, challenge: Data, allowed: [Data]) throws -> Data {
    try BloodKeys.call("cosignUnlock") { try share.object.held { nShare in try VBMac.cosignUnlock(share: nShare, challenge: challenge, allowed: allowed) } }
}

public func enrollCosigner(newId: UInt8, publicShares: Data, parts: [Data]) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("enrollCosigner") { try VBMac.enrollCosigner(newId: newId, publicShares: publicShares, parts: parts) })
}

public func enrollPart(share: KeyShare, participants: Data, newId: UInt8, seed: Data) throws -> Data {
    try BloodKeys.call("enrollPart") { try share.object.held { nShare in try VBMac.enrollPart(share: nShare, participants: participants, newId: newId, seed: seed) } }
}

public func nextCosignerId(share: KeyShare) throws -> UInt8 {
    try BloodKeys.call("nextCosignerId") { try share.object.held { nShare in try VBMac.nextCosignerId(share: nShare) } }
}

public func proveHoldsShare(share: KeyShare, context: Data) throws -> Data {
    try BloodKeys.call("proveHoldsShare") { try share.object.held { nShare in try VBMac.proveHoldsShare(share: nShare, context: context) } }
}

public func shareCosigners(share: KeyShare) -> Data {
    BloodKeys.must("shareCosigners") { try share.object.held { nShare in try VBMac.shareCosigners(share: nShare) } }
}

public func shareWithCosigner(share: KeyShare, id: UInt8) throws -> KeyShare {
    try KeyShare(number: try BloodKeys.call("shareWithCosigner") { try share.object.held { nShare in try VBMac.shareWithCosigner(share: nShare, id: id) } })
}

public func shareWithoutCosigner(share: KeyShare, id: UInt8) -> KeyShare {
    try! KeyShare(number: BloodKeys.must("shareWithoutCosigner") { try share.object.held { nShare in try VBMac.shareWithoutCosigner(share: nShare, id: id) } })
}

public func verifyHoldsShare(share: KeyShare, proof: Data, context: Data) throws -> UInt8 {
    try BloodKeys.call("verifyHoldsShare") { try share.object.held { nShare in try VBMac.verifyHoldsShare(share: nShare, proof: proof, context: context) } }
}

/// The device's key is asked between the two halves.
public func sshOpenShare(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> SshShare {
    let point = try BloodKeys.call("sshOpenShareBegin") { try VBMac.sshOpenShareBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try bloodDeviceKey(key, point)
    return try SshShare(number: BloodKeys.call("sshOpenShareFinish") { try VBMac.sshOpenShareFinish(ownKey: ownKey, sealed: sealed, shared: shared) })
}
#endif
