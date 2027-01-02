// The Mac app's core, answered by the Blood library. In the place of UniFFI's file of
// this name. Written by mac/swift/App/binding.py: do not edit. AN EXPERIMENT: no
// cryptographer has read it, nothing ships. Compiled on a Mac at 184 exports (reports/handoff/mac/first-build-attempt-1.md); what is newer is not, till that file says so.
//
// 309 of its 333 calls are Blood's. Not yet: a call of one stops the app with its name: QuickKeyMemo.copy, QuickStore.addDecoys, QuickStore.count, QuickStore.put, SecureSession.confirmationCode, SecureSession.purpose, UnlockedVault.openEntry, Vault.create, activityBoxCells, base64url, codeFromLink, defaultVaultName, editFields, passkeyAaguid, passkeyClientDataJson, passwordBits, quickFindInEntries, rosterFingerprint, openLoginGrant, unrecordedDevices, healthOldAfterDays, siteFromText, siteQuery, siteTypedHost.
// swiftlint:disable all
import Foundation
import os
#if canImport(vulti_ffiFFI)
import vulti_ffiFFI
#endif

// ---- Core.swift

// What is by hand of the file that takes UniFFI's place (binding.py): errors, the
// objects the library holds, and the calls whose parameters are not Blood's one to one.
// Written without a Swift compiler; what a Mac has compiled of it: reports/handoff/mac/.

// MARK: errors

/// The app's errors, as UniFFI has them.
public enum VultiError: Swift.Error, Equatable, Hashable, Foundation.LocalizedError, Sendable {
    case Malformed(reason: String)
    case NotEnoughDevices
    case BadPeer(device: UInt8, reason: String)
    case DeviceKey(reason: String)
    case UnknownDevice
    case HandshakeFailed
    case StaleShare
    case NotFound
    case NeedsSecondDevice
    case Other(reason: String)

    public var errorDescription: String? { String(reflecting: self) }

    fileprivate init(_ e: VBMac.MacError) {
        switch e {
        case .malformed(let reason): self = .Malformed(reason: reason)
        case .notEnoughDevices: self = .NotEnoughDevices
        case .badPeer(let device, let reason): self = .BadPeer(device: device, reason: reason)
        case .deviceKey(let reason): self = .DeviceKey(reason: reason)
        case .unknownDevice: self = .UnknownDevice
        case .handshakeFailed: self = .HandshakeFailed
        case .staleShare: self = .StaleShare
        case .notFound: self = .NotFound
        case .needsSecondDevice: self = .NeedsSecondDevice
        case .other(let reason): self = .Other(reason: reason)
        }
    }

    /// As vulti-ffi writes it out (lib.rs 50 to 81).
    fileprivate var coreText: String {
        switch self {
        case .Malformed(let reason): return "malformed data: \(reason)"
        case .NotEnoughDevices: return "not enough devices"
        case .BadPeer(let device, let reason): return "device \(device) sent invalid data: \(reason)"
        case .DeviceKey(let reason): return "device key: \(reason)"
        case .UnknownDevice: return "unknown device"
        case .HandshakeFailed: return "handshake failed"
        case .StaleShare: return "share is from an old epoch"
        case .NotFound: return "not found"
        case .NeedsSecondDevice: return "this code needs a second device"
        case .Other(let reason): return reason
        }
    }
}

public enum LoginImportError: Swift.Error, Equatable, Hashable, Foundation.LocalizedError, Sendable {
    case NotText
    case NoColumns
    case Empty
    case TooLarge

    public var errorDescription: String? { String(reflecting: self) }
}

// MARK: calls

/// How every call is made. There is no other core to ask when one fails.
enum Blood {
    /// The schema's number that this file is written for.
    private static let interface: UInt32 = 2
    static let log = Logger(subsystem: "vulti.blood", category: "core")
    private static let checked: Void = {
        let there = try? VBMac.interfaceVersion()
        guard there == interface else { fatalError("blood: the library has interface \(there.map(String.init) ?? "none"), not \(interface)") }
    }()

    /// A call that the core's version can refuse. A trap or a frame that does not read
    /// is thrown as an error the app has no case for; only the call's name is logged.
    static func call<T>(_ name: StaticString, _ body: () throws -> T) throws -> T {
        _ = checked
        do { return try body() } catch let e as VBMac.MacError {
            throw VultiError(e)
        } catch let e as VBMac.LoginImportError {
            switch e {
            case .notText: throw LoginImportError.NotText
            case .noColumns: throw LoginImportError.NoColumns
            case .empty: throw LoginImportError.Empty
            case .tooLarge: throw LoginImportError.TooLarge
            }
        } catch let e as VultiError {
            throw e
        } catch {
            log.error("\(String(describing: name), privacy: .public) failed: \(kind(error), privacy: .public)")
            throw VultiError.Other(reason: "Vulti stopped a step that went wrong. Lock and unlock again.")
        }
    }

    /// A call that the core's version cannot refuse: the Rust panics there, which UniFFI
    /// makes the end of the app. So does this.
    static func must<T>(_ name: StaticString, _ body: () throws -> T) -> T {
        _ = checked
        do { return try body() } catch { fatalError("blood: \(name): \(kind(error))") }
    }

    /// Never what a call was given.
    private static func kind(_ e: Error) -> String {
        switch e {
        case let t as VBTrap: return "trap \(t.code)"
        case let v as VBError: return "\(v)"
        case is VBMac.MacError: return "refused"
        default: return "\(type(of: e))"
        }
    }

    /// What the core makes of a device key that refuses: `DeviceKey`, with the text of the key's own error.
    static func asked<T>(_ body: () throws -> T) throws -> T {
        do { return try body() } catch let e as VultiError {
            throw VultiError.DeviceKey(reason: e.coreText)
        } catch { throw VultiError.DeviceKey(reason: "device key: \(error)") }
    }
}

/// What the device's key says to the points a `…Begin` gives, one after the other, till it refuses.
/// The `…Finish` is called also then: it does with the store or the memo what the core does.
private struct Asked {
    private(set) var answers = VBMac.KeyAnswers(answers: [], refused: nil)
    private var reason: String?

    init(_ key: DeviceKeyProvider, _ points: [Data]) {
        for p in points {
            do { answers.answers.append(try key.ecdh(peerPublicKey: p)) } catch {
                let text = (error as? VultiError)?.coreText ?? "device key: \(error)"
                reason = text
                answers.refused = text.hasPrefix("device key: ") ? String(text.dropFirst(12)) : text
                return
            }
        }
    }

    /// The key's own words, for an error that is about it.
    func finish<T>(_ name: StaticString, _ body: (VBMac.KeyAnswers) throws -> T) throws -> T {
        do { return try Blood.call(name) { try body(answers) } } catch VultiError.DeviceKey(let was) {
            throw VultiError.DeviceKey(reason: reason ?? was)
        }
    }
}

/// A call that Blood does not have yet.
func missing(_ name: StaticString) -> Never {
    Blood.log.fault("not here yet: \(String(describing: name), privacy: .public)")
    fatalError("blood: not here yet: \(name)")
}

// MARK: objects

/// One object the library holds: its number, and a lock, as the library refuses a second
/// caller instead of making it wait. Ended once: by `close`, or when nothing refers to it
/// any more. What it held is wiped then.
final class BloodObject: @unchecked Sendable {
    private let lock = NSLock()
    private var number: UInt64?
    private let first: UInt64
    private let kind: StaticString

    init(_ number: UInt64, kind: StaticString) { self.number = number; first = number; self.kind = kind }

    /// Lends all of `objects` to `body`, which gets their numbers in the same order. They are
    /// locked in one order, so that no two calls wait for each other, and one that is there
    /// twice once. After a trap the library has lost them, NOT wiped: they answer nothing more.
    static func held<T>(_ objects: [BloodObject], _ body: ([UInt64]) throws -> T) throws -> T {
        var locked: [BloodObject] = []
        for o in objects.sorted(by: { $0.first < $1.first }) where locked.last !== o { o.lock.lock(); locked.append(o) }
        defer { for o in locked { o.lock.unlock() } }
        let numbers = objects.compactMap(\.number)
        guard numbers.count == objects.count else { throw VultiError.Other(reason: "Vulti no longer holds this. Lock and unlock again.") }
        do { return try body(numbers) } catch let trap as VBTrap {
            for o in locked { o.number = nil; Blood.log.error("\(String(describing: o.kind), privacy: .public) is lost") }
            throw trap
        }
    }

    func close() {
        lock.lock(); defer { lock.unlock() }
        guard let n = number else { return }
        number = nil
        if (try? VBMac.objectEnd(object: n)) != true { Blood.log.error("\(String(describing: self.kind), privacy: .public) could not be ended") }
    }

    deinit { close() }
}

// MARK: calls whose parameters differ

private extension VBMac.HealthEntry {
    /// Notes, keys, files and earlier passwords are not sent, only whether there is one.
    init(of e: VBMac.Entry) {
        self.init(id: e.id, host: e.host, username: e.username, password: e.password, createdAt: e.createdAt, updatedAt: e.updatedAt,
                  deleted: e.deleted, retiredAt: e.retiredAt, file: e.file != nil, totp: e.totp != nil || e.ownerCode,
                  secondFactor: e.secondFactor != nil, replacedAt: e.passwordHistory.first?.replacedAt)
    }
}

public func passwordHealth(entries: [Entry], now: UInt64, ranges: [String: String], usage: [UsageRecord] = []) -> PasswordHealth {
    Blood.must("passwordHealth") {
        try VBMac.passwordHealth(entries: entries.map { .init(of: $0) }, now: now, ranges: ranges,
                                 usage: usage.map(\.notes))
    }
}

public func breachPrefixes(entries: [Entry]) -> [String] {
    Blood.must("breachPrefixes") { try VBMac.breachPrefixes(entries: entries.map { .init(of: $0) }) }
}

/// Blood has no clock here: the time goes over, whole seconds since 1970 as the core reads them.
public func idFromText(lines: [String]) -> Item? {
    Blood.must("idFromText") { try VBMac.idFromText(lines: lines, now: UInt64(max(0, Date().timeIntervalSince1970))) }
}

extension ActivityBox {
    /// Of what was found only what is looked at goes over.
    public func record(vault: Vault, kind: String, site: String, name: String, found: [FoundLogin], now: UInt64) throws {
        _ = try Blood.call("ActivityBox.record") {
            try BloodObject.held([object, vault.object]) { n in
                try VBMac.activityBoxRecord(box: n[0], vault: n[1], kind: kind, site: site, name: name,
                                            found: found.map { .init(site: $0.site, username: $0.username, password: $0.password) }, now: now)
            }
        }
    }
}

extension EntryIndex {
    public func factors(only: IndexPick?) -> [IndexFactorChoice] {
        Blood.must("EntryIndex.factors") {
            try BloodObject.held([object] + (only.map { [$0.object] } ?? [])) { n in try VBMac.entryIndexFactors(index: n[0], only: n.count > 1 ? n[1] : 0) }
        }
    }

    public func view(ask: IndexAsk, only: IndexPick?) -> IndexView {
        Blood.must("EntryIndex.view") {
            try BloodObject.held([object] + (only.map { [$0.object] } ?? [])) { n in try VBMac.entryIndexView(index: n[0], ask: ask, only: n.count > 1 ? n[1] : 0) }
        }
    }
}

/// Only what decides goes over: no notes, no name.
public func pendingPassword(save: PendingSave, current: Entry) -> PendingPassword {
    Blood.must("pendingPassword") {
        try VBMac.pendingPassword(saved: save.password, keepsPassword: save.keepsPassword, savedAt: save.savedAt, current: current.password,
                                  history: current.passwordHistory)
    }
}

public func usageLine(usage: EntryUsage, devices: [DeviceSeen]) -> String? {
    Blood.must("usageLine") {
        try VBMac.usageLine(total: usage.total, byDevice: usage.devices, names: devices.map { .init(id: $0.id, name: $0.name) })
    }
}

// MARK: the device's key between two halves

public func openEnrollPart(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> Data {
    let point = try Blood.call("openEnrollPart") { try VBMac.openEnrollPartBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try Blood.asked { try key.ecdh(peerPublicKey: point) }
    return try Blood.call("openEnrollPart") { try VBMac.openEnrollPartFinish(ownKey: ownKey, sealed: sealed, sharedSecret: shared) }
}

public func sshOpenShare(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> SshShare {
    let point = try Blood.call("sshOpenShare") { try VBMac.sshOpenShareBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try Blood.asked { try key.ecdh(peerPublicKey: point) }
    return try SshShare(number: Blood.call("sshOpenShare") { try VBMac.sshOpenShareFinish(ownKey: ownKey, sealed: sealed, shared: shared) })
}

public func openSharePackage(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> SharePackage {
    let point = try Blood.call("openSharePackage") { try VBMac.openSharePackageBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try Blood.asked { try key.ecdh(peerPublicKey: point) }
    return try Blood.call("openSharePackage") { try VBMac.openSharePackageFinish(ownKey: ownKey, sealed: sealed, sharedSecret: shared) }
}

public func openDevicePackage(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> DevicePackage {
    let point = try Blood.call("openDevicePackage") { try VBMac.openDevicePackageBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try Blood.asked { try key.ecdh(peerPublicKey: point) }
    return try Blood.call("openDevicePackage") { try VBMac.openDevicePackageFinish(ownKey: ownKey, sealed: sealed, sharedSecret: shared) }
}

public func openUnsyncedNote(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> UnsyncedNote {
    let point = try Blood.call("openUnsyncedNote") { try VBMac.openUnsyncedNoteBegin(ownKey: ownKey, sealed: sealed) }
    let shared = try Blood.asked { try key.ecdh(peerPublicKey: point) }
    return try Blood.call("openUnsyncedNote") { try VBMac.openUnsyncedNoteFinish(ownKey: ownKey, sealed: sealed, sharedSecret: shared) }
}

extension VaultSlot {
    public static func decoy(key: DeviceKeyProvider) throws -> VaultSlot {
        let asked = Asked(key, try Blood.call("VaultSlot.decoy") { try VBMac.vaultSlotDecoyBegin() })
        return try VaultSlot(number: asked.finish("VaultSlot.decoy") { try VBMac.vaultSlotDecoyFinish(key: $0) })
    }

    public static func derive(key: DeviceKeyProvider, name: String) throws -> VaultSlot {
        let asked = Asked(key, try Blood.call("VaultSlot.derive") { try VBMac.vaultSlotDeriveBegin(name: name) })
        return try VaultSlot(number: asked.finish("VaultSlot.derive") { try VBMac.vaultSlotDeriveFinish(name: name, key: $0) })
    }
}

extension QuickStore {
    public func get(key: DeviceKeyProvider, host: String) throws -> [Credential] {
        let asked = Asked(key, try Blood.call("QuickStore.get") { try VBMac.quickStoreGetBegin(host: host) })
        return try asked.finish("QuickStore.get") { a in try BloodObject.held([object]) { n in try VBMac.quickStoreGetFinish(store: n[0], host: host, key: a) } }
    }

    public func find(key: DeviceKeyProvider, query: String) throws -> [FoundLogin] {
        let asked = Asked(key, try Blood.call("QuickStore.find") { try VBMac.quickStoreFindBegin(query: query) })
        return try asked.finish("QuickStore.find") { a in try BloodObject.held([object]) { n in try VBMac.quickStoreFindFinish(store: n[0], query: query, key: a) } }
    }

    public func findWithFiles(key: DeviceKeyProvider, query: String) throws -> [FoundLogin] {
        let asked = Asked(key, try Blood.call("QuickStore.findWithFiles") { try VBMac.quickStoreFindWithFilesBegin(query: query) })
        return try asked.finish("QuickStore.findWithFiles") { a in
            try BloodObject.held([object]) { n in try VBMac.quickStoreFindWithFilesFinish(store: n[0], query: query, key: a) }
        }
    }

    public func passkeys(key: DeviceKeyProvider, rpId: String, allow: [Data]) throws -> [Passkey] {
        let asked = Asked(key, try Blood.call("QuickStore.passkeys") { try VBMac.quickStorePasskeysBegin(rpId: rpId) })
        return try asked.finish("QuickStore.passkeys") { a in
            try BloodObject.held([object]) { n in try VBMac.quickStorePasskeysFinish(store: n[0], rpId: rpId, allow: allow, key: a) }
        }
    }

    public func upsert(key: DeviceKeyProvider, host: String, credential: Credential) throws {
        try save(key, "QuickStore.upsert") { try VBMac.quickStoreUpsertBegin(store: $0, host: host, credential: credential) }
    }

    public func upsertEdit(key: DeviceKeyProvider, host: String, wasUsername: String, credential: Credential) throws {
        try save(key, "QuickStore.upsertEdit") { try VBMac.quickStoreUpsertEditBegin(store: $0, host: host, wasUsername: wasUsername, credential: credential) }
    }

    /// The key is asked while nothing is lent: a person may take their time.
    private func save(_ key: DeviceKeyProvider, _ name: StaticString, _ begin: (UInt64) throws -> UInt64) throws {
        let save = BloodObject(try Blood.call(name) { try BloodObject.held([object]) { n in try begin(n[0]) } }, kind: "save")
        defer { save.close() }
        let asked = Asked(key, try Blood.call(name) { try BloodObject.held([save]) { n in try VBMac.quickSavePoints(save: n[0]) } })
        _ = try asked.finish(name) { a in try BloodObject.held([save, object]) { n in try VBMac.quickSaveFinish(save: n[0], key: a) } }
    }

    public static func rebuild(key: DeviceKeyProvider, entries: [Entry], decoys: UInt32) throws -> QuickStore {
        try rebuilt(key, "QuickStore.rebuild", []) { _ in try VBMac.quickStoreRebuildBegin(entries: entries, decoys: decoys) }
    }

    public static func rebuildWith(key: DeviceKeyProvider, memo: QuickKeyMemo, entries: [Entry], decoys: UInt32) throws -> QuickStore {
        try rebuilt(key, "QuickStore.rebuildWith", [memo.object]) { n in try VBMac.quickStoreRebuildWithBegin(memo: n[0], entries: entries, decoys: decoys) }
    }

    public static func rebuildRanked(key: DeviceKeyProvider, memo: QuickKeyMemo, entries: [Entry], recent: [String], decoys: UInt32) throws -> QuickStore {
        try rebuilt(key, "QuickStore.rebuildRanked", [memo.object]) { n in
            try VBMac.quickStoreRebuildRankedBegin(memo: n[0], entries: entries, recent: recent, decoys: decoys)
        }
    }

    private static func rebuilt(_ key: DeviceKeyProvider, _ name: StaticString, _ memo: [BloodObject], _ begin: ([UInt64]) throws -> UInt64) throws -> QuickStore {
        let rebuild = BloodObject(try Blood.call(name) { try BloodObject.held(memo, begin) }, kind: "rebuild")
        defer { rebuild.close() }
        let asked = Asked(key, try Blood.call(name) { try BloodObject.held([rebuild]) { n in try VBMac.quickRebuildPoints(rebuild: n[0]) } })
        return try QuickStore(number: asked.finish(name) { a in try BloodObject.held([rebuild] + memo) { n in try VBMac.quickRebuildFinish(rebuild: n[0], key: a) } })
    }
}

// MARK: pairing: the identity's keys between the steps

public func ownIdentity(identity: IdentityKeyProvider) throws -> Data {
    let point = try identity.publicKey(), seed = try identity.pqSeed()
    return try Blood.call("ownIdentity") { try VBMac.ownIdentity(publicKey: point, pqSeed: seed) }
}

public final class SessionInitiator: @unchecked Sendable {
    let object: BloodObject
    private let identity: IdentityKeyProvider

    public init(purpose: SessionPurpose, identity: IdentityKeyProvider) throws {
        let point = try identity.publicKey()
        object = BloodObject(try Blood.call("SessionInitiator.init") { try VBMac.sessionInitiatorNew(purpose: purpose, publicKey: point) }, kind: "SessionInitiator")
        self.identity = identity
    }

    public func qr() -> String {
        Blood.must("SessionInitiator.qr") { try BloodObject.held([object]) { n in try VBMac.sessionInitiatorQr(initiator: n[0]) } }
    }

    public func finish(response: Data, allowedPeers: [Data]?) throws -> InitiatorResult {
        let step = BloodObject(try Blood.call("SessionInitiator.finish") {
            try BloodObject.held([object]) { n in try VBMac.sessionInitiatorFinishBegin(initiator: n[0], response: response, allowedPeers: allowedPeers) }
        }, kind: "finishing")
        defer { step.close() }
        let seed = try identity.pqSeed()
        let message = try Blood.call("SessionInitiator.finish") { try BloodObject.held([step]) { n in try VBMac.sessionInitiatorFinishSign(finishing: n[0], pqSeed: seed) } }
        let signature = try identity.sign(message: message)
        return made(try Blood.call("SessionInitiator.finish") { try BloodObject.held([step]) { n in try VBMac.sessionInitiatorFinishEnd(finishing: n[0], signature: signature) } })
    }
}

extension SessionResponder {
    public convenience init(qr: String, identity: IdentityKeyProvider, allowedPeers: [Data]?) throws {
        let step = BloodObject(try Blood.call("SessionResponder.init") { try VBMac.sessionResponderNewBegin(qr: qr, allowedPeers: allowedPeers) }, kind: "answering")
        defer { step.close() }
        let point = try identity.publicKey(), seed = try identity.pqSeed()
        let message = try Blood.call("SessionResponder.init") {
            try BloodObject.held([step]) { n in try VBMac.sessionResponderNewSign(answering: n[0], publicKey: point, pqSeed: seed) }
        }
        let signature = try identity.sign(message: message)
        try self.init(number: Blood.call("SessionResponder.init") { try BloodObject.held([step]) { n in try VBMac.sessionResponderNewEnd(answering: n[0], signature: signature) } })
    }
}

// ---- what the app calls

public protocol DeviceKeyProvider: AnyObject, Sendable {
    
    /**
     * ECDH with `peer_public_key` (X9.63 uncompressed, 65 bytes). Return the
     * raw 32-byte shared secret (the x-coordinate), with no KDF applied.
     */
    func ecdh(peerPublicKey: Data) throws  -> Data
    
}

public protocol IdentityKeyProvider: AnyObject, Sendable {
    
    /**
     * X9.63 uncompressed public key, 65 bytes.
     */
    func publicKey() throws  -> Data
    
    /**
     * ECDSA P-256 over SHA-256 of `message`, DER-encoded.
     */
    func sign(message: Data) throws  -> Data
    
    /**
     * The ML-DSA seed, 32 bytes. An error when the device has none: it
     * cannot pair or link without it.
     */
    func pqSeed() throws  -> Data
    
}

public typealias ActivityEvent = VBMac.ActivityEvent
public typealias AskFirstLogin = VBMac.AskFirstLogin
public typealias AskHealth = VBMac.AskHealth
public typealias BackupBlob = VBMac.BackupBlob
public typealias CosignerPiece = VBMac.CosignerPiece
public typealias Credential = VBMac.Credential
public typealias DecoyActivity = VBMac.DecoyActivity
public typealias DecoySlot = VBMac.DecoySlot
public typealias DecoyState = VBMac.DecoyState
public typealias DeviceBehind = VBMac.DeviceBehind
public typealias DevicePackage = VBMac.DevicePackage
public typealias DeviceSeen = VBMac.DeviceSeen
public typealias DeviceUses = VBMac.DeviceUses
public typealias Entry = VBMac.Entry
public typealias EntryUsage = VBMac.EntryUsage
public typealias FileRef = VBMac.FileRef
public typealias FoundCard = VBMac.FoundCard
public typealias FoundItem = VBMac.FoundItem
public typealias FoundLogin = VBMac.FoundLogin
public typealias GrantLogin = VBMac.GrantLogin
public typealias ImportedCodes = VBMac.ImportedCodes
public typealias IndexAsk = VBMac.IndexAsk
public typealias IndexFactorChoice = VBMac.IndexFactorChoice
public typealias IndexGroup = VBMac.IndexGroup
public typealias IndexMove = VBMac.IndexMove
public typealias IndexPasskey = VBMac.IndexPasskey
public typealias IndexSite = VBMac.IndexSite
public typealias IndexView = VBMac.IndexView
public typealias Item = VBMac.Item
public typealias ItemField = VBMac.ItemField
public typealias ItemKind = VBMac.ItemKind
public typealias ListedLogin = VBMac.ListedLogin
public typealias LoginGrant = VBMac.LoginGrant
public typealias LoginHealth = VBMac.LoginHealth
public typealias LoginImportCounts = VBMac.LoginImportCounts
public typealias LoginImportRow = VBMac.LoginImportRow
public typealias MarkedPicture = VBMac.MarkedPicture
public typealias MemberGrant = VBMac.MemberGrant
public typealias MemberLogins = VBMac.MemberLogins
public typealias MemberStatus = VBMac.MemberStatus
public typealias OfferInfo = VBMac.OfferInfo
public typealias Passkey = VBMac.Passkey
public typealias PasskeyAssertion = VBMac.PasskeyAssertion
public typealias PasskeyFold = VBMac.PasskeyFold
public typealias PasskeyIdentity = VBMac.PasskeyIdentity
public typealias PasskeyRegistration = VBMac.PasskeyRegistration
public typealias PasswordHealth = VBMac.PasswordHealth
public typealias PasswordStyle = VBMac.PasswordStyle
public typealias PastPassword = VBMac.PastPassword
public typealias PendingSave = VBMac.PendingSave
public typealias RecentUse = VBMac.RecentUse
public typealias ScannedQr = VBMac.ScannedQr
public typealias SealedFile = VBMac.SealedFile
public typealias SecondFactor = VBMac.SecondFactor
public typealias ShareKind = VBMac.ShareKind
public typealias SharePackage = VBMac.SharePackage
public typealias ShareStatus = VBMac.ShareStatus
public typealias SharedMember = VBMac.SharedMember
public typealias SharedState = VBMac.SharedState
public typealias SiteLabels = VBMac.SiteLabels
public typealias SkippedCode = VBMac.SkippedCode
public typealias SshIdentity = VBMac.SshIdentity
public typealias SshKey = VBMac.SshKey
public typealias SyncResult = VBMac.SyncResult
public typealias Totp = VBMac.Totp
public typealias TotpCode = VBMac.TotpCode
public typealias UnsyncedNote = VBMac.UnsyncedNote
public typealias UsageRecord = VBMac.UsageRecord
public typealias VaultContents = VBMac.VaultContents
public typealias CodePlacement = VBMac.CodePlacement
public typealias CodeSkipReason = VBMac.CodeSkipReason
public typealias IndexFactor = VBMac.IndexFactor
public typealias IndexKind = VBMac.IndexKind
public typealias IndexPill = VBMac.IndexPill
public typealias IndexSort = VBMac.IndexSort
public typealias PendingPassword = VBMac.PendingPassword
public typealias SaveResolution = VBMac.SaveResolution
public typealias SessionPurpose = VBMac.SessionPurpose
public typealias SshAgentRequest = VBMac.SshAgentRequest
public typealias SshRequest = VBMac.SshRequest
public typealias TotpAlgorithm = VBMac.TotpAlgorithm

public struct InitiatorResult {
    public var finishMessage: Data
    public var session: SecureSession
    public init(finishMessage: Data, session: SecureSession) {
        self.finishMessage = finishMessage
        self.session = session
    }
}

private func made(_ v: VBMac.InitiatorResult) -> InitiatorResult { InitiatorResult(finishMessage: v.finishMessage, session: SecureSession(number: v.session)) }

public struct NewVault {
    public var vault: Vault
    public var unlocked: UnlockedVault
    public init(vault: Vault, unlocked: UnlockedVault) {
        self.vault = vault
        self.unlocked = unlocked
    }
}

private func made(_ v: VBMac.NewVault) -> NewVault { NewVault(vault: Vault(number: v.vault), unlocked: UnlockedVault(number: v.unlocked)) }

public struct OpenedBackup {
    public var createdAt: UInt64
    public var withFiles: Bool
    public var blobs: [BackupBlob]
    public var log: VaultLog
    public init(createdAt: UInt64, withFiles: Bool, blobs: [BackupBlob], log: VaultLog) {
        self.createdAt = createdAt
        self.withFiles = withFiles
        self.blobs = blobs
        self.log = log
    }
}

private func made(_ v: VBMac.OpenedBackup) -> OpenedBackup { OpenedBackup(createdAt: v.createdAt, withFiles: v.withFiles, blobs: v.blobs, log: VaultLog(number: v.log)) }

public struct RestoredPair {
    public var key: KeyShare
    public var spare: KeyShare
    public var vault: Vault
    public var unlocked: UnlockedVault
    public init(key: KeyShare, spare: KeyShare, vault: Vault, unlocked: UnlockedVault) {
        self.key = key
        self.spare = spare
        self.vault = vault
        self.unlocked = unlocked
    }
}

private func made(_ v: VBMac.RestoredPair) -> RestoredPair { RestoredPair(key: KeyShare(number: v.key), spare: KeyShare(number: v.spare), vault: Vault(number: v.vault), unlocked: UnlockedVault(number: v.unlocked)) }

public final class ActivityBox: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "ActivityBox") }

    public convenience init() {
        self.init(number: Blood.must("ActivityBox.init") { try VBMac.activityBoxNew() })
    }

    public func toBytes() -> Data {
        Blood.must("ActivityBox.toBytes") { try BloodObject.held([object]) { n in try VBMac.activityBoxToBytes(box: n[0]) } }
    }

    public static func fromBytes(bytes: Data) throws -> ActivityBox {
        try ActivityBox(number: Blood.call("ActivityBox.fromBytes") { try VBMac.activityBoxFromBytes(bytes: bytes) })
    }
}

public final class EmergencyKey: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "EmergencyKey") }

    public func epoch() -> UInt32 {
        Blood.must("EmergencyKey.epoch") { try BloodObject.held([object]) { n in try VBMac.emergencyKeyEpoch(key: n[0]) } }
    }

    public func isHidden() -> Bool {
        Blood.must("EmergencyKey.isHidden") { try BloodObject.held([object]) { n in try VBMac.emergencyKeyIsHidden(key: n[0]) } }
    }

    public func isKeyOf(picture: HiddenPicture) -> Bool {
        Blood.must("EmergencyKey.isKeyOf") { try BloodObject.held([object, picture.object]) { n in try VBMac.emergencyKeyIsKeyOf(key: n[0], picture: n[1]) } }
    }

    public func shareFor(own: KeyShare) throws -> KeyShare {
        try KeyShare(number: Blood.call("EmergencyKey.shareFor") { try BloodObject.held([object, own.object]) { n in try VBMac.emergencyKeyShareFor(key: n[0], own: n[1]) } })
    }

    public static func fromPicture(rgba: Data, width: UInt32, height: UInt32) throws -> EmergencyKey {
        try EmergencyKey(number: Blood.call("EmergencyKey.fromPicture") { try VBMac.emergencyKeyFromPicture(rgba: rgba, width: width, height: height) })
    }

    public static func `open`(text: String, passphrase: String) throws -> EmergencyKey {
        try EmergencyKey(number: Blood.call("EmergencyKey.open") { try VBMac.emergencyKeyOpen(text: text, passphrase: passphrase) })
    }
}

public final class EntryIndex: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "EntryIndex") }

    public convenience init(entries: [Entry], words: [String: String]) {
        self.init(number: Blood.must("EntryIndex.init") { try VBMac.entryIndexNew(entries: entries, words: words) })
    }

    public func count() -> UInt32 {
        Blood.must("EntryIndex.count") { try BloodObject.held([object]) { n in try VBMac.entryIndexCount(index: n[0]) } }
    }

    public func countIn(folder: String) -> UInt32 {
        Blood.must("EntryIndex.countIn") { try BloodObject.held([object]) { n in try VBMac.entryIndexCountIn(index: n[0], folder: folder) } }
    }

    public func filesFound(query: String) -> Data {
        Blood.must("EntryIndex.filesFound") { try BloodObject.held([object]) { n in try VBMac.entryIndexFilesFound(index: n[0], query: query) } }
    }

    public func filesIn(folder: String) -> Data {
        Blood.must("EntryIndex.filesIn") { try BloodObject.held([object]) { n in try VBMac.entryIndexFilesIn(index: n[0], folder: folder) } }
    }

    public func folders(extra: [String]) -> [String] {
        Blood.must("EntryIndex.folders") { try BloodObject.held([object]) { n in try VBMac.entryIndexFolders(index: n[0], extra: extra) } }
    }

    public func moved(from: String, to: String) -> [IndexMove] {
        Blood.must("EntryIndex.moved") { try BloodObject.held([object]) { n in try VBMac.entryIndexMoved(index: n[0], from: from, to: to) } }
    }

    public func passkeys() -> [IndexPasskey] {
        Blood.must("EntryIndex.passkeys") { try BloodObject.held([object]) { n in try VBMac.entryIndexPasskeys(index: n[0]) } }
    }

    public func pick(ids: [String]) -> IndexPick {
        IndexPick(number: Blood.must("EntryIndex.pick") { try BloodObject.held([object]) { n in try VBMac.entryIndexPick(index: n[0], ids: ids) } })
    }

    public func site(host: String, used: [String: UInt64]) -> Data {
        Blood.must("EntryIndex.site") { try BloodObject.held([object]) { n in try VBMac.entryIndexSite(index: n[0], host: host, used: used) } }
    }
}

public final class HiddenPicture: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "HiddenPicture") }

    public convenience init() {
        self.init(number: Blood.must("HiddenPicture.init") { try VBMac.hiddenPictureNew() })
    }

    public func bytes() -> Data {
        Blood.must("HiddenPicture.bytes") { try BloodObject.held([object]) { n in try VBMac.hiddenPictureBytes(picture: n[0]) } }
    }

    public func hide(rgba: Data, width: UInt32, height: UInt32) throws -> MarkedPicture {
        try Blood.call("HiddenPicture.hide") { try BloodObject.held([object]) { n in try VBMac.hiddenPictureHide(picture: n[0], rgba: rgba, width: width, height: height) } }
    }

    public func seal(share: KeyShare) throws -> Data {
        try Blood.call("HiddenPicture.seal") { try BloodObject.held([object, share.object]) { n in try VBMac.hiddenPictureSeal(picture: n[0], share: n[1]) } }
    }

    public static func decoy() -> HiddenPicture {
        HiddenPicture(number: Blood.must("HiddenPicture.decoy") { try VBMac.hiddenPictureDecoy() })
    }

    public static func fromBytes(bytes: Data) throws -> HiddenPicture {
        try HiddenPicture(number: Blood.call("HiddenPicture.fromBytes") { try VBMac.hiddenPictureFromBytes(bytes: bytes) })
    }
}

public final class IndexPick: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "IndexPick") }
}

public final class KeyShare: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "KeyShare") }

    public func deviceId() -> UInt8 {
        Blood.must("KeyShare.deviceId") { try BloodObject.held([object]) { n in try VBMac.keyShareDeviceId(share: n[0]) } }
    }

    public func epoch() -> UInt32 {
        Blood.must("KeyShare.epoch") { try BloodObject.held([object]) { n in try VBMac.keyShareEpoch(share: n[0]) } }
    }

    public func hasEmergencyKey() -> Bool {
        Blood.must("KeyShare.hasEmergencyKey") { try BloodObject.held([object]) { n in try VBMac.keyShareHasEmergencyKey(share: n[0]) } }
    }

    public func hasSigningRoot() -> Bool {
        Blood.must("KeyShare.hasSigningRoot") { try BloodObject.held([object]) { n in try VBMac.keyShareHasSigningRoot(share: n[0]) } }
    }

    public func isOneDevice() -> Bool {
        Blood.must("KeyShare.isOneDevice") { try BloodObject.held([object]) { n in try VBMac.keyShareIsOneDevice(share: n[0]) } }
    }

    public func members() -> Data {
        Blood.must("KeyShare.members") { try BloodObject.held([object]) { n in try VBMac.keyShareMembers(share: n[0]) } }
    }

    public func partialUnlock(challenge: Data) throws -> Data {
        try Blood.call("KeyShare.partialUnlock") { try BloodObject.held([object]) { n in try VBMac.keySharePartialUnlock(share: n[0], challenge: challenge) } }
    }

    public func publicShares() throws -> Data {
        try Blood.call("KeyShare.publicShares") { try BloodObject.held([object]) { n in try VBMac.keySharePublicShares(share: n[0]) } }
    }

    public func sealedKey() -> Data? {
        Blood.must("KeyShare.sealedKey") { try BloodObject.held([object]) { n in try VBMac.keyShareSealedKey(share: n[0]) } }
    }

    public func signingEpoch() -> UInt32? {
        Blood.must("KeyShare.signingEpoch") { try BloodObject.held([object]) { n in try VBMac.keyShareSigningEpoch(share: n[0]) } }
    }

    public func sshCosign(keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        try Blood.call("KeyShare.sshCosign") { try BloodObject.held([object]) { n in try VBMac.keyShareSshCosign(share: n[0], keyId: keyId, data: data, asker: asker, commitment: commitment) } }
    }

    public func sshNewKey() throws -> SshKey {
        try Blood.call("KeyShare.sshNewKey") { try BloodObject.held([object]) { n in try VBMac.keyShareSshNewKey(share: n[0]) } }
    }

    public func sshPublicKey(keyId: Data) throws -> Data {
        try Blood.call("KeyShare.sshPublicKey") { try BloodObject.held([object]) { n in try VBMac.keyShareSshPublicKey(share: n[0], keyId: keyId) } }
    }

    public func sshSealedShare(deviceKey: Data) throws -> Data {
        try Blood.call("KeyShare.sshSealedShare") { try BloodObject.held([object]) { n in try VBMac.keyShareSshSealedShare(share: n[0], deviceKey: deviceKey) } }
    }

    public func sshSign(keyId: Data) throws -> SshSignSession {
        try SshSignSession(number: Blood.call("KeyShare.sshSign") { try BloodObject.held([object]) { n in try VBMac.keyShareSshSign(share: n[0], keyId: keyId) } })
    }

    public func toBytes() throws -> Data {
        try Blood.call("KeyShare.toBytes") { try BloodObject.held([object]) { n in try VBMac.keyShareToBytes(share: n[0]) } }
    }

    public func vaultPublicKey() -> Data {
        Blood.must("KeyShare.vaultPublicKey") { try BloodObject.held([object]) { n in try VBMac.keyShareVaultPublicKey(share: n[0]) } }
    }

    public func withSealedKey(sealed: Data) -> KeyShare {
        KeyShare(number: Blood.must("KeyShare.withSealedKey") { try BloodObject.held([object]) { n in try VBMac.keyShareWithSealedKey(share: n[0], sealed: sealed) } })
    }

    public static func fromBytes(bytes: Data) throws -> KeyShare {
        try KeyShare(number: Blood.call("KeyShare.fromBytes") { try VBMac.keyShareFromBytes(bytes: bytes) })
    }
}

public final class LoginImport: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "LoginImport") }

    public func counts() -> LoginImportCounts {
        Blood.must("LoginImport.counts") { try BloodObject.held([object]) { n in try VBMac.loginImportCounts(import: n[0]) } }
    }

    public func listed(most: UInt32) -> [ListedLogin] {
        Blood.must("LoginImport.listed") { try BloodObject.held([object]) { n in try VBMac.loginImportListed(import: n[0], most: most) } }
    }

    public func toSave(existing: [Entry]) throws -> [Entry] {
        try Blood.call("LoginImport.toSave") { try BloodObject.held([object]) { n in try VBMac.loginImportToSave(import: n[0], existing: existing) } }
    }

    public func wipe() {
        _ = Blood.must("LoginImport.wipe") { try BloodObject.held([object]) { n in try VBMac.loginImportWipe(import: n[0]) } }
    }
}

public final class QuickKeyMemo: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "QuickKeyMemo") }

    public convenience init() {
        self.init(number: Blood.must("QuickKeyMemo.init") { try VBMac.quickKeyMemoNew() })
    }

    public func clear() {
        _ = Blood.must("QuickKeyMemo.clear") { try BloodObject.held([object]) { n in try VBMac.quickKeyMemoClear(memo: n[0]) } }
    }

    public func copy() -> QuickKeyMemo {
        missing("QuickKeyMemo.copy")
    }

    public func count() -> UInt64 {
        Blood.must("QuickKeyMemo.count") { try BloodObject.held([object]) { n in try VBMac.quickKeyMemoCount(memo: n[0]) } }
    }

    public func seal(unlocked: UnlockedVault, devicePublic: Data) -> Data {
        Blood.must("QuickKeyMemo.seal") { try BloodObject.held([object, unlocked.object]) { n in try VBMac.quickKeyMemoSeal(memo: n[0], unlocked: n[1], devicePublic: devicePublic) } }
    }

    public static func `open`(unlocked: UnlockedVault, devicePublic: Data, sealed: Data) -> QuickKeyMemo {
        QuickKeyMemo(number: Blood.must("QuickKeyMemo.open") { try BloodObject.held([unlocked.object]) { n in try VBMac.quickKeyMemoOpen(unlocked: n[0], devicePublic: devicePublic, sealed: sealed) } })
    }
}

public final class QuickStore: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "QuickStore") }

    public convenience init() {
        self.init(number: Blood.must("QuickStore.init") { try VBMac.quickStoreNew() })
    }

    public func addDecoys(count: UInt32) {
        missing("QuickStore.addDecoys")
    }

    public func count() -> UInt64 {
        missing("QuickStore.count")
    }

    public func put(key: DeviceKeyProvider, host: String, credentials: [Credential]) throws {
        missing("QuickStore.put")
    }

    public func toBytes() throws -> Data {
        try Blood.call("QuickStore.toBytes") { try BloodObject.held([object]) { n in try VBMac.quickStoreToBytes(store: n[0]) } }
    }

    public static func fromBytes(bytes: Data) throws -> QuickStore {
        try QuickStore(number: Blood.call("QuickStore.fromBytes") { try VBMac.quickStoreFromBytes(bytes: bytes) })
    }
}

public final class ReshareSession: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "ReshareSession") }

    public convenience init(current: KeyShare, participants: Data) throws {
        try self.init(number: Blood.call("ReshareSession.init") { try BloodObject.held([current.object]) { n in try VBMac.reshareSessionNew(current: n[0], participants: participants) } })
    }

    public func dealing() throws -> Data {
        try Blood.call("ReshareSession.dealing") { try BloodObject.held([object]) { n in try VBMac.reshareSessionDealing(session: n[0]) } }
    }

    public func shareFor(recipient: UInt8) throws -> Data {
        try Blood.call("ReshareSession.shareFor") { try BloodObject.held([object]) { n in try VBMac.reshareSessionShareFor(session: n[0], recipient: recipient) } }
    }
}

public final class SecureSession: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "SecureSession") }

    public func confirmationCode() -> String {
        missing("SecureSession.confirmationCode")
    }

    public func open(ciphertext: Data) throws -> Data {
        try Blood.call("SecureSession.open") { try BloodObject.held([object]) { n in try VBMac.secureSessionOpen(session: n[0], ciphertext: ciphertext) } }
    }

    public func peerIdentity() -> Data {
        Blood.must("SecureSession.peerIdentity") { try BloodObject.held([object]) { n in try VBMac.secureSessionPeerIdentity(session: n[0]) } }
    }

    public func purpose() -> SessionPurpose {
        missing("SecureSession.purpose")
    }

    public func seal(plaintext: Data) throws -> Data {
        try Blood.call("SecureSession.seal") { try BloodObject.held([object]) { n in try VBMac.secureSessionSeal(session: n[0], plaintext: plaintext) } }
    }
}

public final class SessionResponder: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "SessionResponder") }

    public func complete(finishMessage: Data) throws -> SecureSession {
        try SecureSession(number: Blood.call("SessionResponder.complete") { try BloodObject.held([object]) { n in try VBMac.sessionResponderComplete(responder: n[0], finishMessage: finishMessage) } })
    }

    public func response() -> Data {
        Blood.must("SessionResponder.response") { try BloodObject.held([object]) { n in try VBMac.sessionResponderResponse(responder: n[0]) } }
    }
}

public final class SetupSession: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "SetupSession") }

    public convenience init(deviceId: UInt8, context: Data) throws {
        try self.init(number: Blood.call("SetupSession.init") { try VBMac.setupSessionNew(deviceId: deviceId, context: context) })
    }

    public func dealing() throws -> Data {
        try Blood.call("SetupSession.dealing") { try BloodObject.held([object]) { n in try VBMac.setupSessionDealing(session: n[0]) } }
    }

    public func finalize(dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
        try KeyShare(number: Blood.call("SetupSession.finalize") { try BloodObject.held([object]) { n in try VBMac.setupSessionFinalize(session: n[0], dealings: dealings, sharesForMe: sharesForMe) } })
    }

    public func members() -> Data {
        Blood.must("SetupSession.members") { try BloodObject.held([object]) { n in try VBMac.setupSessionMembers(session: n[0]) } }
    }

    public func shareFor(recipient: UInt8) throws -> Data {
        try Blood.call("SetupSession.shareFor") { try BloodObject.held([object]) { n in try VBMac.setupSessionShareFor(session: n[0], recipient: recipient) } }
    }

    public static func oneDevice(deviceId: UInt8, context: Data) throws -> SetupSession {
        try SetupSession(number: Blood.call("SetupSession.oneDevice") { try VBMac.setupSessionOneDevice(deviceId: deviceId, context: context) })
    }

    public static func twoDevices(deviceId: UInt8, context: Data) throws -> SetupSession {
        try SetupSession(number: Blood.call("SetupSession.twoDevices") { try VBMac.setupSessionTwoDevices(deviceId: deviceId, context: context) })
    }
}

public final class SshShare: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "SshShare") }

    public func cosign(keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        try Blood.call("SshShare.cosign") { try BloodObject.held([object]) { n in try VBMac.sshShareCosign(share: n[0], keyId: keyId, data: data, asker: asker, commitment: commitment) } }
    }

    public func deviceId() -> UInt8 {
        Blood.must("SshShare.deviceId") { try BloodObject.held([object]) { n in try VBMac.sshShareDeviceId(share: n[0]) } }
    }

    public func epoch() -> UInt32 {
        Blood.must("SshShare.epoch") { try BloodObject.held([object]) { n in try VBMac.sshShareEpoch(share: n[0]) } }
    }

    public func publicKey(keyId: Data) throws -> Data {
        try Blood.call("SshShare.publicKey") { try BloodObject.held([object]) { n in try VBMac.sshSharePublicKey(share: n[0], keyId: keyId) } }
    }

    public func sign(keyId: Data) throws -> SshSignSession {
        try SshSignSession(number: Blood.call("SshShare.sign") { try BloodObject.held([object]) { n in try VBMac.sshShareSign(share: n[0], keyId: keyId) } })
    }
}

public final class SshSignSession: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "SshSignSession") }

    public func commitment() -> Data {
        Blood.must("SshSignSession.commitment") { try BloodObject.held([object]) { n in try VBMac.sshSignSessionCommitment(session: n[0]) } }
    }

    public func finish(data: Data, cosigner: UInt8, cosigned: Data) throws -> Data {
        try Blood.call("SshSignSession.finish") { try BloodObject.held([object]) { n in try VBMac.sshSignSessionFinish(session: n[0], data: data, cosigner: cosigner, cosigned: cosigned) } }
    }
}

public final class UnlockedVault: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "UnlockedVault") }

    public func acceptedIdOf(sealed: Data) -> String {
        Blood.must("UnlockedVault.acceptedIdOf") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultAcceptedIdOf(unlocked: n[0], sealed: sealed) } }
    }

    public func addActivity(vault: Vault, log: VaultLog, device: UInt8, events: [ActivityEvent], now: UInt64) throws -> Bool {
        try Blood.call("UnlockedVault.addActivity") { try BloodObject.held([object, vault.object, log.object]) { n in try VBMac.unlockedVaultAddActivity(unlocked: n[0], vault: n[1], log: n[2], device: device, events: events, now: now) } }
    }

    public func backupHeader(vault: Vault, share: KeyShare, log: VaultLog, blobs: [BackupBlob], withFiles: Bool, now: UInt64) throws -> Data {
        try Blood.call("UnlockedVault.backupHeader") { try BloodObject.held([object, vault.object, share.object, log.object]) { n in try VBMac.unlockedVaultBackupHeader(unlocked: n[0], vault: n[1], share: n[2], log: n[3], blobs: blobs, withFiles: withFiles, now: now) } }
    }

    public func codePieces(entries: [Entry], me: UInt8) throws -> [Entry] {
        try Blood.call("UnlockedVault.codePieces") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultCodePieces(unlocked: n[0], entries: entries, me: me) } }
    }

    public func createDecoy(share: KeyShare) throws -> Vault {
        try Vault(number: Blood.call("UnlockedVault.createDecoy") { try BloodObject.held([object, share.object]) { n in try VBMac.unlockedVaultCreateDecoy(unlocked: n[0], share: n[1]) } })
    }

    public func keepDecoyActivity(vault: Vault, log: VaultLog, decoy: Vault, decoyLog: VaultLog, device: UInt8, wanted: [Entry], now: UInt64) throws -> DecoyActivity {
        try Blood.call("UnlockedVault.keepDecoyActivity") { try BloodObject.held([object, vault.object, log.object, decoy.object, decoyLog.object]) { n in try VBMac.unlockedVaultKeepDecoyActivity(unlocked: n[0], vault: n[1], log: n[2], decoy: n[3], decoyLog: n[4], device: device, wanted: wanted, now: now) } }
    }

    public func memberSaveAllowed(sealed: Data, entries: [Entry], shared: SharedState) -> Bool {
        Blood.must("UnlockedVault.memberSaveAllowed") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultMemberSaveAllowed(unlocked: n[0], sealed: sealed, entries: entries, shared: shared) } }
    }

    public func mirror(vault: Vault, log: VaultLog, wanted: [Entry], now: UInt64) throws -> Bool {
        try Blood.call("UnlockedVault.mirror") { try BloodObject.held([object, vault.object, log.object]) { n in try VBMac.unlockedVaultMirror(unlocked: n[0], vault: n[1], log: n[2], wanted: wanted, now: now) } }
    }

    public func openActivityBox(activityBox: ActivityBox, device: UInt8) -> [ActivityEvent] {
        Blood.must("UnlockedVault.openActivityBox") { try BloodObject.held([object, activityBox.object]) { n in try VBMac.unlockedVaultOpenActivityBox(unlocked: n[0], activityBox: n[1], device: device) } }
    }

    public func openBackup(vault: Vault, head: Data) throws -> OpenedBackup {
        try made(Blood.call("UnlockedVault.openBackup") { try BloodObject.held([object, vault.object]) { n in try VBMac.unlockedVaultOpenBackup(unlocked: n[0], vault: n[1], head: head) } })
    }

    public func openDecoy(decoy: Vault) throws -> UnlockedVault {
        try UnlockedVault(number: Blood.call("UnlockedVault.openDecoy") { try BloodObject.held([object, decoy.object]) { n in try VBMac.unlockedVaultOpenDecoy(unlocked: n[0], decoy: n[1]) } })
    }

    public func openEntry(sealed: Data) throws -> Entry {
        missing("UnlockedVault.openEntry")
    }

    public func reconcile(vault: Vault, log: VaultLog, now: UInt64) throws -> VaultContents {
        try Blood.call("UnlockedVault.reconcile") { try BloodObject.held([object, vault.object, log.object]) { n in try VBMac.unlockedVaultReconcile(unlocked: n[0], vault: n[1], log: n[2], now: now) } }
    }

    public func resolve(vault: Vault, log: VaultLog, record: String, resolution: SaveResolution, now: UInt64) throws {
        _ = try Blood.call("UnlockedVault.resolve") { try BloodObject.held([object, vault.object, log.object]) { n in try VBMac.unlockedVaultResolve(unlocked: n[0], vault: n[1], log: n[2], record: record, resolution: resolution, now: now) } }
    }

    public func sealEntry(vault: Vault, entry: Entry) throws -> Data {
        try Blood.call("UnlockedVault.sealEntry") { try BloodObject.held([object, vault.object]) { n in try VBMac.unlockedVaultSealEntry(unlocked: n[0], vault: n[1], entry: entry) } }
    }

    public func setActivityDecoy(activityBox: ActivityBox, decoy: Vault, wanted: [Entry]) throws -> Bool {
        try Blood.call("UnlockedVault.setActivityDecoy") { try BloodObject.held([object, activityBox.object, decoy.object]) { n in try VBMac.unlockedVaultSetActivityDecoy(unlocked: n[0], activityBox: n[1], decoy: n[2], wanted: wanted) } }
    }

    public func cosignProof(request: Data) -> Data {
        Blood.must("UnlockedVault.cosignProof") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultCosignProof(unlocked: n[0], request: request) } }
    }

    public func cosignProofOk(request: Data, proof: Data) -> Bool {
        Blood.must("UnlockedVault.cosignProofOk") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultCosignProofOk(unlocked: n[0], request: request, proof: proof) } }
    }

    public func cosignerPieces(entries: [Entry], id: UInt8) throws -> [CosignerPiece] {
        try Blood.call("UnlockedVault.cosignerPieces") { try BloodObject.held([object]) { n in try VBMac.unlockedVaultCosignerPieces(unlocked: n[0], entries: entries, id: id) } }
    }
}

public final class Vault: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "Vault") }

    public func sealEntry(entry: Entry) throws -> Data {
        try Blood.call("Vault.sealEntry") { try BloodObject.held([object]) { n in try VBMac.vaultSealEntry(vault: n[0], entry: entry) } }
    }

    public func toBytes() throws -> Data {
        try Blood.call("Vault.toBytes") { try BloodObject.held([object]) { n in try VBMac.vaultToBytes(vault: n[0]) } }
    }

    public func unlock(publicShares: Data, partials: [Data]) throws -> UnlockedVault {
        try UnlockedVault(number: Blood.call("Vault.unlock") { try BloodObject.held([object]) { n in try VBMac.vaultUnlock(vault: n[0], publicShares: publicShares, partials: partials) } })
    }

    public func unlockChallenge() throws -> Data {
        try Blood.call("Vault.unlockChallenge") { try BloodObject.held([object]) { n in try VBMac.vaultUnlockChallenge(vault: n[0]) } }
    }

    public static func create(share: KeyShare) throws -> Vault {
        missing("Vault.create")
    }

    public static func fromBytes(bytes: Data) throws -> Vault {
        try Vault(number: Blood.call("Vault.fromBytes") { try VBMac.vaultFromBytes(bytes: bytes) })
    }
}

public final class VaultLog: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "VaultLog") }

    public convenience init() {
        self.init(number: Blood.must("VaultLog.init") { try VBMac.vaultLogNew() })
    }

    public func add(sealed: Data) {
        _ = Blood.must("VaultLog.add") { try BloodObject.held([object]) { n in try VBMac.vaultLogAdd(log: n[0], sealed: sealed) } }
    }

    public func apply(vault: Vault, delta: Data) throws -> SyncResult {
        try Blood.call("VaultLog.apply") { try BloodObject.held([object, vault.object]) { n in try VBMac.vaultLogApply(log: n[0], vault: n[1], delta: delta) } }
    }

    public func count() -> UInt64 {
        Blood.must("VaultLog.count") { try BloodObject.held([object]) { n in try VBMac.vaultLogCount(log: n[0]) } }
    }

    public func deltaFor(theirSummary: Data) throws -> Data {
        try Blood.call("VaultLog.deltaFor") { try BloodObject.held([object]) { n in try VBMac.vaultLogDeltaFor(log: n[0], theirSummary: theirSummary) } }
    }

    public func deltaPartsFor(theirSummary: Data, maxBytes: UInt64) throws -> [Data] {
        try Blood.call("VaultLog.deltaPartsFor") { try BloodObject.held([object]) { n in try VBMac.vaultLogDeltaPartsFor(log: n[0], theirSummary: theirSummary, maxBytes: maxBytes) } }
    }

    public func deltaPartsForSketch(sketch: Data, maxBytes: UInt64) throws -> [Data] {
        try Blood.call("VaultLog.deltaPartsForSketch") { try BloodObject.held([object]) { n in try VBMac.vaultLogDeltaPartsForSketch(log: n[0], sketch: sketch, maxBytes: maxBytes) } }
    }

    public func fingerprint() -> Data {
        Blood.must("VaultLog.fingerprint") { try BloodObject.held([object]) { n in try VBMac.vaultLogFingerprint(log: n[0]) } }
    }

    public func sketch() -> Data {
        Blood.must("VaultLog.sketch") { try BloodObject.held([object]) { n in try VBMac.vaultLogSketch(log: n[0]) } }
    }

    public func summary() throws -> Data {
        try Blood.call("VaultLog.summary") { try BloodObject.held([object]) { n in try VBMac.vaultLogSummary(log: n[0]) } }
    }

    public func toBytes() throws -> Data {
        try Blood.call("VaultLog.toBytes") { try BloodObject.held([object]) { n in try VBMac.vaultLogToBytes(log: n[0]) } }
    }

    public func version() -> UInt64 {
        Blood.must("VaultLog.version") { try BloodObject.held([object]) { n in try VBMac.vaultLogVersion(log: n[0]) } }
    }

    public static func fromBytes(bytes: Data) throws -> VaultLog {
        try VaultLog(number: Blood.call("VaultLog.fromBytes") { try VBMac.vaultLogFromBytes(bytes: bytes) })
    }
}

public final class VaultSlot: @unchecked Sendable {
    let object: BloodObject

    /// Takes the object `number` over: it is ended when nothing refers to this any more.
    init(number: UInt64) { object = BloodObject(number, kind: "VaultSlot") }

    public func open(blob: Data) throws -> Data {
        try Blood.call("VaultSlot.open") { try BloodObject.held([object]) { n in try VBMac.vaultSlotOpen(slot: n[0], blob: blob) } }
    }

    public func seal(plaintext: Data) throws -> Data {
        try Blood.call("VaultSlot.seal") { try BloodObject.held([object]) { n in try VBMac.vaultSlotSeal(slot: n[0], plaintext: plaintext) } }
    }

    public func tag() -> String {
        Blood.must("VaultSlot.tag") { try BloodObject.held([object]) { n in try VBMac.vaultSlotTag(slot: n[0]) } }
    }
}

public func acceptedEntryId(sealed: Data) -> String {
    Blood.must("acceptedEntryId") { try VBMac.acceptedEntryId(sealed: sealed) }
}

public func acceptedSaveId(entry: Entry, sealed: Data) -> String {
    Blood.must("acceptedSaveId") { try VBMac.acceptedSaveId(entry: entry, sealed: sealed) }
}

public func activityBoxCells() -> UInt32 {
    missing("activityBoxCells")
}

public func activityBoxSize() -> UInt64 {
    Blood.must("activityBoxSize") { try VBMac.activityBoxSize() }
}

public func activityEvent(kind: String, site: String, name: String, count: UInt32, at: UInt64) -> ActivityEvent {
    Blood.must("activityEvent") { try VBMac.activityEvent(kind: kind, site: site, name: name, count: count, at: at) }
}

public func activityLine(event: ActivityEvent) -> String {
    Blood.must("activityLine") { try VBMac.activityLine(event: event) }
}

public func activityMaxShown() -> UInt32 {
    Blood.must("activityMaxShown") { try VBMac.activityMaxShown() }
}

public func addDeviceFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: Blood.call("addDeviceFinalize") { try VBMac.addDeviceFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe) })
}

public func backupHeaderLength(preamble: Data) throws -> UInt64 {
    try Blood.call("backupHeaderLength") { try VBMac.backupHeaderLength(preamble: preamble) }
}

public func backupPreambleLength() -> UInt64 {
    Blood.must("backupPreambleLength") { try VBMac.backupPreambleLength() }
}

public func base64url(data: Data) -> String {
    missing("base64url")
}

public func changedSince(entries: [Entry], seen: UInt64, mine: [String]) -> UInt32 {
    Blood.must("changedSince") { try VBMac.changedSince(entries: entries, seen: seen, mine: mine) }
}

public func cleanAltHosts(host: String, alt: [String]) -> [String] {
    Blood.must("cleanAltHosts") { try VBMac.cleanAltHosts(host: host, alt: alt) }
}

public func cleanLabel(text: String) -> String? {
    Blood.must("cleanLabel") { try VBMac.cleanLabel(text: text) }
}

public func codeFromLink(url: String) -> String? {
    missing("codeFromLink")
}

public func createVaultUnlocked(share: KeyShare) throws -> NewVault {
    try made(Blood.call("createVaultUnlocked") { try BloodObject.held([share.object]) { n in try VBMac.createVaultUnlocked(share: n[0]) } })
}

public func decoyEmergencyCode(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
    try Blood.call("decoyEmergencyCode") { try VBMac.decoyEmergencyCode(epoch: epoch, passphrase: passphrase, vaultName: vaultName) }
}

public func decoyEmergencyKey(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
    try Blood.call("decoyEmergencyKey") { try VBMac.decoyEmergencyKey(epoch: epoch, passphrase: passphrase, vaultName: vaultName) }
}

public func decoyEntry(state: DecoyState) throws -> Entry {
    try Blood.call("decoyEntry") { try VBMac.decoyEntry(state: state) }
}

public func decoyVaultSlot() -> DecoySlot {
    Blood.must("decoyVaultSlot") { try VBMac.decoyVaultSlot() }
}

public func defaultPasswordStyle() -> PasswordStyle {
    Blood.must("defaultPasswordStyle") { try VBMac.defaultPasswordStyle() }
}

public func defaultVaultName() -> String {
    missing("defaultVaultName")
}

public func deltaChanges(delta: Data) -> UInt32 {
    Blood.must("deltaChanges") { try VBMac.deltaChanges(delta: delta) }
}

public func deviceEntry(seen: DeviceSeen) -> Entry {
    Blood.must("deviceEntry") { try VBMac.deviceEntry(seen: seen) }
}

public func editFields() -> [String] {
    missing("editFields")
}

public func emergencyDecoySealed() -> Data {
    Blood.must("emergencyDecoySealed") { try VBMac.emergencyDecoySealed() }
}

public func emergencyDeviceId() -> UInt8 {
    Blood.must("emergencyDeviceId") { try VBMac.emergencyDeviceId() }
}

public func emergencyFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: Blood.call("emergencyFinalize") { try VBMac.emergencyFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe) })
}

public func emergencyGalleryCount() -> UInt32 {
    Blood.must("emergencyGalleryCount") { try VBMac.emergencyGalleryCount() }
}

public func emergencyGalleryPicture(index: UInt32, width: UInt32, height: UInt32) -> Data {
    Blood.must("emergencyGalleryPicture") { try VBMac.emergencyGalleryPicture(index: index, width: width, height: height) }
}

public func emergencyGalleryStyle(index: UInt32) -> String {
    Blood.must("emergencyGalleryStyle") { try VBMac.emergencyGalleryStyle(index: index) }
}

public func emergencyMembers(participants: Data) -> Data {
    Blood.must("emergencyMembers") { try VBMac.emergencyMembers(participants: participants) }
}

public func entryUsage(usage: [UsageRecord], id: String, now: UInt64) -> EntryUsage {
    Blood.must("entryUsage") { try VBMac.entryUsage(usage: usage, id: id, now: now) }
}

public func fileBlobId(blob: Data) -> String {
    Blood.must("fileBlobId") { try VBMac.fileBlobId(blob: blob) }
}

public func folderPath(folder: String) -> String {
    Blood.must("folderPath") { try VBMac.folderPath(folder: folder) }
}

public func generatePassword(style: PasswordStyle) throws -> String {
    try Blood.call("generatePassword") { try VBMac.generatePassword(style: style) }
}

public func idFromBarcode(text: String) -> Item? {
    Blood.must("idFromBarcode") { try VBMac.idFromBarcode(text: text) }
}

public func idFromPrintedText(front: [String], back: [String]) -> Item? {
    Blood.must("idFromPrintedText") { try VBMac.idFromPrintedText(front: front, back: back) }
}

public func isCodeTransfer(text: String) -> Bool {
    Blood.must("isCodeTransfer") { try VBMac.isCodeTransfer(text: text) }
}

public func isEmergencyKey(text: String) -> Bool {
    Blood.must("isEmergencyKey") { try VBMac.isEmergencyKey(text: text) }
}

public func isFileBlobId(id: String) -> Bool {
    Blood.must("isFileBlobId") { try VBMac.isFileBlobId(id: id) }
}

public func itemKinds() -> [ItemKind] {
    Blood.must("itemKinds") { try VBMac.itemKinds() }
}

public func itemPhotoLabel(item: Item) -> String {
    Blood.must("itemPhotoLabel") { try VBMac.itemPhotoLabel(item: item) }
}

public func itemPhotos(item: Item) -> [String] {
    Blood.must("itemPhotos") { try VBMac.itemPhotos(item: item) }
}

public func itemSearchText(item: Item) -> String {
    Blood.must("itemSearchText") { try VBMac.itemSearchText(item: item) }
}

public func itemTitle(item: Item) -> String {
    Blood.must("itemTitle") { try VBMac.itemTitle(item: item) }
}

public func itemWithPhotos(item: Item, ids: [String]) -> Item {
    Blood.must("itemWithPhotos") { try VBMac.itemWithPhotos(item: item, ids: ids) }
}

public func labelMenu(inUse: [String]) -> [String] {
    Blood.must("labelMenu") { try VBMac.labelMenu(inUse: inUse) }
}

public func loginLabelName(label: String) -> String {
    Blood.must("loginLabelName") { try VBMac.loginLabelName(label: label) }
}

public func loginLabels() -> [String] {
    Blood.must("loginLabels") { try VBMac.loginLabels() }
}

public func loginsCsv(entries: [Entry]) -> String {
    Blood.must("loginsCsv") { try VBMac.loginsCsv(entries: entries) }
}

public func maxBlobSize() -> UInt64 {
    Blood.must("maxBlobSize") { try VBMac.maxBlobSize() }
}

public func maxFileSize() -> UInt64 {
    Blood.must("maxFileSize") { try VBMac.maxFileSize() }
}

public func memberShare(state: SharedState, memberId: String) -> SharedState {
    Blood.must("memberShare") { try VBMac.memberShare(state: state, memberId: memberId) }
}

public func minPassphraseLength() -> UInt32 {
    Blood.must("minPassphraseLength") { try VBMac.minPassphraseLength() }
}

public func newKeysFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: Blood.call("newKeysFinalize") { try VBMac.newKeysFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe) })
}

public func newPqIdentitySeed() -> Data {
    Blood.must("newPqIdentitySeed") { try VBMac.newPqIdentitySeed() }
}

public func normalizeHost(host: String) throws -> String {
    try Blood.call("normalizeHost") { try VBMac.normalizeHost(host: host) }
}

public func normalizeLoginUrl(address: String, site: String) -> String? {
    Blood.must("normalizeLoginUrl") { try VBMac.normalizeLoginUrl(address: address, site: site) }
}

public func normalizeVaultName(name: String) throws -> String {
    try Blood.call("normalizeVaultName") { try VBMac.normalizeVaultName(name: name) }
}

public func openFile(file: FileRef, blob: Data) throws -> Data {
    try Blood.call("openFile") { try VBMac.openFile(file: file, blob: blob) }
}

public func openSiteUrl(host: String, loginUrl: String?) -> String? {
    Blood.must("openSiteUrl") { try VBMac.openSiteUrl(host: host, loginUrl: loginUrl) }
}

public func packDelta(delta: Data) -> Data {
    Blood.must("packDelta") { try VBMac.packDelta(delta: delta) }
}

public func packSummary(summary: Data) -> Data {
    Blood.must("packSummary") { try VBMac.packSummary(summary: summary) }
}

public func parseCodeExport(data: Data) throws -> ImportedCodes {
    try Blood.call("parseCodeExport") { try VBMac.parseCodeExport(data: data) }
}

public func parseCodeTransfer(uri: String) throws -> ImportedCodes {
    try Blood.call("parseCodeTransfer") { try VBMac.parseCodeTransfer(uri: uri) }
}

public func parseOtpauth(uri: String) throws -> Totp {
    try Blood.call("parseOtpauth") { try VBMac.parseOtpauth(uri: uri) }
}

public func passkeyAaguid() -> Data {
    missing("passkeyAaguid")
}

public func passkeyAssert(passkey: Passkey, clientDataHash: Data) throws -> PasskeyAssertion {
    try Blood.call("passkeyAssert") { try VBMac.passkeyAssert(passkey: passkey, clientDataHash: clientDataHash) }
}

public func passkeyClientDataJson(kind: String, challenge: Data, origin: String) -> String {
    missing("passkeyClientDataJson")
}

public func passkeyCreate(rpId: String, userHandle: Data, userName: String, userDisplayName: String, now: UInt64) throws -> Passkey {
    try Blood.call("passkeyCreate") { try VBMac.passkeyCreate(rpId: rpId, userHandle: userHandle, userName: userName, userDisplayName: userDisplayName, now: now) }
}

public func passkeyFolds(entries: [Entry]) -> [PasskeyFold] {
    Blood.must("passkeyFolds") { try VBMac.passkeyFolds(entries: entries) }
}

public func passkeyIdentities(entries: [Entry]) -> [PasskeyIdentity] {
    Blood.must("passkeyIdentities") { try VBMac.passkeyIdentities(entries: entries) }
}

public func passkeyRegister(passkey: Passkey, clientDataHash: Data) throws -> PasskeyRegistration {
    try Blood.call("passkeyRegister") { try VBMac.passkeyRegister(passkey: passkey, clientDataHash: clientDataHash) }
}

public func passwordBits(style: PasswordStyle) -> UInt32 {
    missing("passwordBits")
}

public func passwordStrength(style: PasswordStyle) -> String {
    Blood.must("passwordStrength") { try VBMac.passwordStrength(style: style) }
}

public func planCodeImport(entries: [Entry], codes: [Totp]) -> [CodePlacement] {
    Blood.must("planCodeImport") { try VBMac.planCodeImport(entries: entries, codes: codes) }
}

public func qrLink(text: String) -> String {
    Blood.must("qrLink") { try VBMac.qrLink(text: text) }
}

public func qrWithTailcat(qr: String, vaultName: String, tailcat: String) throws -> String {
    try Blood.call("qrWithTailcat") { try VBMac.qrWithTailcat(qr: qr, vaultName: vaultName, tailcat: tailcat) }
}

public func qrWithVault(qr: String, vaultName: String) throws -> String {
    try Blood.call("qrWithVault") { try VBMac.qrWithVault(qr: qr, vaultName: vaultName) }
}

public func quickFindInEntries(entries: [Entry], query: String) throws -> [FoundLogin] {
    missing("quickFindInEntries")
}

public func quickFindInEntriesRanked(entries: [Entry], recent: [String], query: String) throws -> [FoundLogin] {
    try Blood.call("quickFindInEntriesRanked") { try VBMac.quickFindInEntriesRanked(entries: entries, recent: recent, query: query) }
}

public func quickKeyOperations(entries: [Entry]) -> UInt32 {
    Blood.must("quickKeyOperations") { try VBMac.quickKeyOperations(entries: entries) }
}

public func readOffer(qr: String) throws -> OfferInfo {
    try Blood.call("readOffer") { try VBMac.readOffer(qr: qr) }
}

public func recentEntry(device: UInt8, uses: [RecentUse], at: UInt64) throws -> Entry {
    try Blood.call("recentEntry") { try VBMac.recentEntry(device: device, uses: uses, at: at) }
}

public func reshareFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> KeyShare {
    try KeyShare(number: Blood.call("reshareFinalize") { try VBMac.reshareFinalize(deviceId: deviceId, oldPublicShares: oldPublicShares, participants: participants, dealings: dealings, sharesForMe: sharesForMe) })
}

public func restoreUnlock(head: Data, a: EmergencyKey, b: EmergencyKey) throws -> RestoredPair {
    try made(Blood.call("restoreUnlock") { try BloodObject.held([a.object, b.object]) { n in try VBMac.restoreUnlock(head: head, a: n[0], b: n[1]) } })
}

public func rosterFingerprint(devices: [UInt8: Data], vaultPublicKey: Data) throws -> String {
    missing("rosterFingerprint")
}

public func sealDevicePackage(deviceKey: Data, package: DevicePackage) throws -> Data {
    try Blood.call("sealDevicePackage") { try VBMac.sealDevicePackage(deviceKey: deviceKey, package: package) }
}

public func sealEmergencyCode(share: KeyShare, spare: Data, passphrase: String, vaultName: String) throws -> String {
    try Blood.call("sealEmergencyCode") { try BloodObject.held([share.object]) { n in try VBMac.sealEmergencyCode(share: n[0], spare: spare, passphrase: passphrase, vaultName: vaultName) } }
}

public func sealEmergencyKey(share: KeyShare, passphrase: String, vaultName: String) throws -> String {
    try Blood.call("sealEmergencyKey") { try BloodObject.held([share.object]) { n in try VBMac.sealEmergencyKey(share: n[0], passphrase: passphrase, vaultName: vaultName) } }
}

public func sealFile(plaintext: Data) throws -> SealedFile {
    try Blood.call("sealFile") { try VBMac.sealFile(plaintext: plaintext) }
}

public func sealSharePackage(memberKey: Data, package: SharePackage) throws -> Data {
    try Blood.call("sealSharePackage") { try VBMac.sealSharePackage(memberKey: memberKey, package: package) }
}

public func sealUnsyncedNote(deviceKey: Data, note: UnsyncedNote) throws -> Data {
    try Blood.call("sealUnsyncedNote") { try VBMac.sealUnsyncedNote(deviceKey: deviceKey, note: note) }
}

public func secondFactorLabel(method: String) -> String {
    Blood.must("secondFactorLabel") { try VBMac.secondFactorLabel(method: method) }
}

public func secondFactorMethods() -> [String] {
    Blood.must("secondFactorMethods") { try VBMac.secondFactorMethods() }
}

public func setMemberShare(state: SharedState, memberId: String, share: SharedState) -> SharedState {
    Blood.must("setMemberShare") { try VBMac.setMemberShare(state: state, memberId: memberId, share: share) }
}

public func shareKinds() -> [ShareKind] {
    Blood.must("shareKinds") { try VBMac.shareKinds() }
}

public func shareMemberSaves(state: SharedState, memberId: String, accepted: [String]) -> SharedState {
    Blood.must("shareMemberSaves") { try VBMac.shareMemberSaves(state: state, memberId: memberId, accepted: accepted) }
}

public func shareOwnChoice(state: SharedState, memberId: String, on: Bool) -> SharedState {
    Blood.must("shareOwnChoice") { try VBMac.shareOwnChoice(state: state, memberId: memberId, on: on) }
}

public func shareStatusEntry(status: ShareStatus) throws -> Entry {
    try Blood.call("shareStatusEntry") { try VBMac.shareStatusEntry(status: status) }
}

public func shareableKinds(entries: [Entry]) -> [String: String] {
    Blood.must("shareableKinds") { try VBMac.shareableKinds(entries: entries) }
}

public func sharedBlobs(state: SharedState, entries: [Entry]) -> [String] {
    Blood.must("sharedBlobs") { try VBMac.sharedBlobs(state: state, entries: entries) }
}

public func sharedDigest(state: SharedState, entries: [Entry]) -> String {
    Blood.must("sharedDigest") { try VBMac.sharedDigest(state: state, entries: entries) }
}

public func sharedEntry(state: SharedState) throws -> Entry {
    try Blood.call("sharedEntry") { try VBMac.sharedEntry(state: state) }
}

public func sharedLogins(state: SharedState, entries: [Entry]) -> [Entry] {
    Blood.must("sharedLogins") { try VBMac.sharedLogins(state: state, entries: entries) }
}

public func sketchFingerprint(sketch: Data) throws -> Data {
    try Blood.call("sketchFingerprint") { try VBMac.sketchFingerprint(sketch: sketch) }
}

public func spareKeyId() -> UInt8 {
    Blood.must("spareKeyId") { try VBMac.spareKeyId() }
}

public func splitQr(text: String) throws -> ScannedQr {
    try Blood.call("splitQr") { try VBMac.splitQr(text: text) }
}

public func sshAgentBodyLength(header: Data) -> UInt32? {
    Blood.must("sshAgentBodyLength") { try VBMac.sshAgentBodyLength(header: header) }
}

public func sshAgentFailure() -> Data {
    Blood.must("sshAgentFailure") { try VBMac.sshAgentFailure() }
}

public func sshAgentIdentities(keys: [SshIdentity]) -> Data {
    Blood.must("sshAgentIdentities") { try VBMac.sshAgentIdentities(keys: keys) }
}

public func sshAgentRequest(body: Data) -> SshAgentRequest {
    Blood.must("sshAgentRequest") { try VBMac.sshAgentRequest(body: body) }
}

public func sshAgentSignature(signature: Data) -> Data {
    Blood.must("sshAgentSignature") { try VBMac.sshAgentSignature(signature: signature) }
}

public func sshAuthorizedKey(blob: Data, comment: String) throws -> String {
    try Blood.call("sshAuthorizedKey") { try VBMac.sshAuthorizedKey(blob: blob, comment: comment) }
}

public func sshDescribe(data: Data, key: Data) throws -> SshRequest {
    try Blood.call("sshDescribe") { try VBMac.sshDescribe(data: data, key: key) }
}

public func sshDeviceKey(x963: Data) throws -> Data {
    try Blood.call("sshDeviceKey") { try VBMac.sshDeviceKey(x963: x963) }
}

public func sshDeviceSignature(der: Data) throws -> Data {
    try Blood.call("sshDeviceSignature") { try VBMac.sshDeviceSignature(der: der) }
}

public func sshFingerprint(blob: Data) -> String {
    Blood.must("sshFingerprint") { try VBMac.sshFingerprint(blob: blob) }
}

public func sshKeyBlob(line: String) throws -> Data {
    try Blood.call("sshKeyBlob") { try VBMac.sshKeyBlob(line: line) }
}

public func sshKeyIdField() -> String {
    Blood.must("sshKeyIdField") { try VBMac.sshKeyIdField() }
}

public func sshSignerField() -> String {
    Blood.must("sshSignerField") { try VBMac.sshSignerField() }
}

public func sshSignerTwo() -> String {
    Blood.must("sshSignerTwo") { try VBMac.sshSignerTwo() }
}

public func totpCode(totp: Totp, unixSeconds: UInt64) throws -> TotpCode {
    try Blood.call("totpCode") { try VBMac.totpCode(totp: totp, unixSeconds: unixSeconds) }
}

public func totpFixedValue(value: String) -> Totp? {
    Blood.must("totpFixedValue") { try VBMac.totpFixedValue(value: value) }
}

public func totpFromSecret(secret: String, issuer: String, account: String) throws -> Totp {
    try Blood.call("totpFromSecret") { try VBMac.totpFromSecret(secret: secret, issuer: issuer, account: account) }
}

public func totpJoin(mine: Totp, theirs: Totp) throws -> Totp {
    try Blood.call("totpJoin") { try VBMac.totpJoin(mine: mine, theirs: theirs) }
}

public func unpackSync(bytes: Data) throws -> Data {
    try Blood.call("unpackSync") { try VBMac.unpackSync(bytes: bytes) }
}

public func usesEntry(device: UInt8, usage: [UsageRecord], own: [RecentUse], at: UInt64) -> Entry? {
    Blood.must("usesEntry") { try VBMac.usesEntry(device: device, usage: usage, own: own, at: at) }
}

public func wifiFromQr(text: String) -> Item? {
    Blood.must("wifiFromQr") { try VBMac.wifiFromQr(text: text) }
}

public func wifiQr(item: Item) -> String? {
    Blood.must("wifiQr") { try VBMac.wifiQr(item: item) }
}

public func withNoteLine(notes: String, line: String) -> String {
    Blood.must("withNoteLine") { try VBMac.withNoteLine(notes: notes, line: line) }
}

public func withPasswordHistory(previous: Entry, edited: Entry, now: UInt64) -> Entry {
    Blood.must("withPasswordHistory") { try VBMac.withPasswordHistory(previous: previous, edited: edited, now: now) }
}

public func grantItem(entry: Entry) -> GrantLogin? {
    Blood.must("grantItem") { try VBMac.grantItem(entry: entry) }
}

public func memberLogins(state: SharedState, entries: [Entry], memberId: String, now: UInt64, ranges: [String: String]) -> MemberLogins {
    Blood.must("memberLogins") { try VBMac.memberLogins(state: state, entries: entries, memberId: memberId, now: now, ranges: ranges) }
}

public func openLoginGrant(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> LoginGrant {
    missing("openLoginGrant")
}

public func runningGrants(state: SharedState, entries: [Entry], memberId: String, now: UInt64) -> [LoginGrant] {
    Blood.must("runningGrants") { try VBMac.runningGrants(state: state, entries: entries, memberId: memberId, now: now) }
}

public func sealLoginGrant(memberKey: Data, grant: LoginGrant) throws -> Data {
    try Blood.call("sealLoginGrant") { try VBMac.sealLoginGrant(memberKey: memberKey, grant: grant) }
}

public func sharedIds(state: SharedState, entries: [Entry]) -> [String] {
    Blood.must("sharedIds") { try VBMac.sharedIds(state: state, entries: entries) }
}

public func unrecordedDevices(devices: [DeviceSeen], roster: Data) -> Data {
    missing("unrecordedDevices")
}

public func unseenDevices(behind: [DeviceBehind], me: UInt8, roster: Data, now: UInt64) -> [DeviceBehind] {
    Blood.must("unseenDevices") { try VBMac.unseenDevices(behind: behind, me: me, roster: roster, now: now) }
}

public func cosignUnlock(share: KeyShare, challenge: Data, allowed: [Data]) throws -> Data {
    try Blood.call("cosignUnlock") { try BloodObject.held([share.object]) { n in try VBMac.cosignUnlock(share: n[0], challenge: challenge, allowed: allowed) } }
}

public func cosignerFirstId() -> UInt8 {
    Blood.must("cosignerFirstId") { try VBMac.cosignerFirstId() }
}

public func cosignerLastId() -> UInt8 {
    Blood.must("cosignerLastId") { try VBMac.cosignerLastId() }
}

public func enrollCosigner(newId: UInt8, publicShares: Data, parts: [Data]) throws -> KeyShare {
    try KeyShare(number: Blood.call("enrollCosigner") { try VBMac.enrollCosigner(newId: newId, publicShares: publicShares, parts: parts) })
}

public func enrollPart(share: KeyShare, participants: Data, newId: UInt8, seed: Data) throws -> Data {
    try Blood.call("enrollPart") { try BloodObject.held([share.object]) { n in try VBMac.enrollPart(share: n[0], participants: participants, newId: newId, seed: seed) } }
}

public func isCosignerId(id: UInt8) -> Bool {
    Blood.must("isCosignerId") { try VBMac.isCosignerId(id: id) }
}

public func newEnrollSeed() -> Data {
    Blood.must("newEnrollSeed") { try VBMac.newEnrollSeed() }
}

public func nextCosignerId(share: KeyShare) throws -> UInt8 {
    try Blood.call("nextCosignerId") { try BloodObject.held([share.object]) { n in try VBMac.nextCosignerId(share: n[0]) } }
}

public func proveHoldsShare(share: KeyShare, context: Data) throws -> Data {
    try Blood.call("proveHoldsShare") { try BloodObject.held([share.object]) { n in try VBMac.proveHoldsShare(share: n[0], context: context) } }
}

public func sealEnrollPart(part: Data, cosignerKey: Data) throws -> Data {
    try Blood.call("sealEnrollPart") { try VBMac.sealEnrollPart(part: part, cosignerKey: cosignerKey) }
}

public func shareCosigners(share: KeyShare) -> Data {
    Blood.must("shareCosigners") { try BloodObject.held([share.object]) { n in try VBMac.shareCosigners(share: n[0]) } }
}

public func shareWithCosigner(share: KeyShare, id: UInt8) throws -> KeyShare {
    try KeyShare(number: Blood.call("shareWithCosigner") { try BloodObject.held([share.object]) { n in try VBMac.shareWithCosigner(share: n[0], id: id) } })
}

public func shareWithoutCosigner(share: KeyShare, id: UInt8) -> KeyShare {
    KeyShare(number: Blood.must("shareWithoutCosigner") { try BloodObject.held([share.object]) { n in try VBMac.shareWithoutCosigner(share: n[0], id: id) } })
}

public func verifyHoldsShare(share: KeyShare, proof: Data, context: Data) throws -> UInt8 {
    try Blood.call("verifyHoldsShare") { try BloodObject.held([share.object]) { n in try VBMac.verifyHoldsShare(share: n[0], proof: proof, context: context) } }
}

public func changePasswordUrl(host: String) -> String? {
    Blood.must("changePasswordUrl") { try VBMac.changePasswordUrl(host: host) }
}

public func healthOldAfterDays() -> UInt32 {
    missing("healthOldAfterDays")
}

public func entryIndex(list: UInt64, words: [String: String]) -> EntryIndex? {
    Blood.must("entryIndex") { try VBMac.entryIndex(list: list, words: words) }.map { EntryIndex(number: $0) }
}

public func fileSize(bytes: UInt64, point: String) -> String {
    Blood.must("fileSize") { try VBMac.fileSize(bytes: bytes, point: point) }
}

public func fileType(name: String) -> String {
    Blood.must("fileType") { try VBMac.fileType(name: name) }
}

public func folderMoved(path: String, from: String, to: String) -> String {
    Blood.must("folderMoved") { try VBMac.folderMoved(path: path, from: from, to: to) }
}

public func folderNamed(parent: String, name: String, taken: [String], same: String?) -> String? {
    Blood.must("folderNamed") { try VBMac.folderNamed(parent: parent, name: name, taken: taken, same: same) }
}

public func foldersInOrder(paths: [String]) -> [String] {
    Blood.must("foldersInOrder") { try VBMac.foldersInOrder(paths: paths) }
}

public func foldersInside(folder: String, paths: [String]) -> [String] {
    Blood.must("foldersInside") { try VBMac.foldersInside(folder: folder, paths: paths) }
}

public func titleLetter(title: String) -> String {
    Blood.must("titleLetter") { try VBMac.titleLetter(title: title) }
}

public func importNotIn(existing: [Entry], entries: [Entry]) -> [UInt32] {
    Blood.must("importNotIn") { try VBMac.importNotIn(existing: existing, entries: entries) }
}

public func maxPasswordImport() -> UInt64 {
    Blood.must("maxPasswordImport") { try VBMac.maxPasswordImport() }
}

public func newLogin(site: String, username: String, password: String, notes: String, quick: Bool, totp: Totp?, loginPage: String, now: UInt64) -> Entry {
    Blood.must("newLogin") { try VBMac.newLogin(site: site, username: username, password: password, notes: notes, quick: quick, totp: totp, loginPage: loginPage, now: now) }
}

public func planImportRows(rows: [LoginImportRow], existing: [Entry], now: UInt64) -> LoginImport {
    LoginImport(number: Blood.must("planImportRows") { try VBMac.planImportRows(rows: rows, existing: existing, now: now) })
}

public func planPasswordImport(data: Data, existing: [Entry], now: UInt64) throws -> LoginImport {
    try LoginImport(number: Blood.call("planPasswordImport") { try VBMac.planPasswordImport(data: data, existing: existing, now: now) })
}

public func siteClean(address: String) -> String {
    Blood.must("siteClean") { try VBMac.siteClean(address: address) }
}

public func siteFromText(text: String) -> String? {
    missing("siteFromText")
}

public func siteLabels(host: String) -> SiteLabels {
    Blood.must("siteLabels") { try VBMac.siteLabels(host: host) }
}

public func siteLookup(address: String) -> String? {
    Blood.must("siteLookup") { try VBMac.siteLookup(address: address) }
}

public func siteOfLogin(host: String) -> String? {
    Blood.must("siteOfLogin") { try VBMac.siteOfLogin(host: host) }
}

public func siteQuery(typed: String) -> String? {
    missing("siteQuery")
}

public func siteToStore(address: String) -> String {
    Blood.must("siteToStore") { try VBMac.siteToStore(address: address) }
}

public func siteTypedHost(address: String) -> String? {
    missing("siteTypedHost")
}

public func siteWithoutWww(host: String) -> String {
    Blood.must("siteWithoutWww") { try VBMac.siteWithoutWww(host: host) }
}

// ---- VbMac.swift

// Generated by bindgen/vbgen from schema/mac.toml. Do not edit.


/// Vulti's Mac app over Blood: an experiment. Nothing ships.
public enum VBMac {
    static let library = VBLibrary.shared(
        module: "vulti_blood", threadEnter: vulti_blood_thread_enter, threadLeave: vulti_blood_thread_leave,
        trapCode: vulti_blood_last_trap_code, trapMessage: vulti_blood_last_trap_msg
    )

    /// VultiError's cases that these calls give.
    public enum MacError: Error, Equatable, Hashable, Sendable {
        case malformed(reason: String)
        case needsSecondDevice
        case other(reason: String)
        case notFound
        case notEnoughDevices
        case badPeer(device: UInt8, reason: String)
        case deviceKey(reason: String)
        case unknownDevice
        case handshakeFailed
        case staleShare
    }

    public struct PasswordStyle: Equatable, Hashable, Sendable {
        public var words: UInt8
        public var digits: Bool
        public var special: Bool

        public init(words: UInt8, digits: Bool, special: Bool) {
            self.words = words
            self.digits = digits
            self.special = special
        }
    }

    public enum TotpAlgorithm: UInt8, CaseIterable, Sendable {
        case sha1 = 0
        case sha256 = 1
        case sha512 = 2
    }

    /// A code's secret and its settings. Holds a secret.
    public struct Totp: Equatable, Hashable, Sendable {
        public var secret: String
        public var issuer: String
        public var account: String
        public var digits: UInt8
        public var period: UInt32
        public var algorithm: TotpAlgorithm
        public var piece: UInt8
        public var alone: Bool
        public var fixed: Bool

        public init(secret: String, issuer: String, account: String, digits: UInt8, period: UInt32, algorithm: TotpAlgorithm, piece: UInt8 = UInt8(0), alone: Bool = false, fixed: Bool = false) {
            self.secret = secret
            self.issuer = issuer
            self.account = account
            self.digits = digits
            self.period = period
            self.algorithm = algorithm
            self.piece = piece
            self.alone = alone
            self.fixed = fixed
        }
    }

    public struct TotpCode: Equatable, Hashable, Sendable {
        public var code: String
        public var period: UInt32
        public var secondsRemaining: UInt32

        public init(code: String, period: UInt32, secondsRemaining: UInt32) {
            self.code = code
            self.period = period
            self.secondsRemaining = secondsRemaining
        }
    }

    /// What health reads of an entry, and no more. Holds a password.
    public struct HealthEntry: Equatable, Hashable, Sendable {
        public var id: String
        public var host: String
        public var username: String
        public var password: String
        public var createdAt: UInt64
        public var updatedAt: UInt64
        public var deleted: Bool
        public var retiredAt: UInt64
        /// Whether it has one.
        public var file: Bool
        /// Whether it has one, or `ownerCode` is set.
        public var totp: Bool
        /// Whether it has one.
        public var secondFactor: Bool
        /// `passwordHistory.first?.replacedAt`.
        public var replacedAt: UInt64?

        public init(id: String, host: String, username: String, password: String, createdAt: UInt64, updatedAt: UInt64, deleted: Bool, retiredAt: UInt64, file: Bool, totp: Bool, secondFactor: Bool, replacedAt: UInt64?) {
            self.id = id
            self.host = host
            self.username = username
            self.password = password
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.deleted = deleted
            self.retiredAt = retiredAt
            self.file = file
            self.totp = totp
            self.secondFactor = secondFactor
            self.replacedAt = replacedAt
        }
    }

    public struct LoginHealth: Equatable, Hashable, Sendable {
        public var id: String
        public var reused: UInt32
        public var weak: String?
        public var noTotp: Bool
        public var old: Bool
        public var breaches: UInt64
        public var uses: UInt32
        public var unusedSince: UInt64

        public init(id: String, reused: UInt32, weak: String?, noTotp: Bool, old: Bool, breaches: UInt64, uses: UInt32, unusedSince: UInt64) {
            self.id = id
            self.reused = reused
            self.weak = weak
            self.noTotp = noTotp
            self.old = old
            self.breaches = breaches
            self.uses = uses
            self.unusedSince = unusedSince
        }
    }

    public struct PasswordHealth: Equatable, Hashable, Sendable {
        public var logins: [LoginHealth]
        public var reused: UInt32
        public var weak: UInt32
        public var noTotp: UInt32
        public var old: UInt32
        public var breached: UInt32
        public var unused: UInt32
        public var checked: UInt32
        public var atRisk: UInt32

        public init(logins: [LoginHealth], reused: UInt32, weak: UInt32, noTotp: UInt32, old: UInt32, breached: UInt32, unused: UInt32, checked: UInt32, atRisk: UInt32) {
            self.logins = logins
            self.reused = reused
            self.weak = weak
            self.noTotp = noTotp
            self.old = old
            self.breached = breached
            self.unused = unused
            self.checked = checked
            self.atRisk = atRisk
        }
    }

    public struct SshKey: Equatable, Hashable, Sendable {
        public var keyId: Data
        public var publicKey: Data

        public init(keyId: Data, publicKey: Data) {
            self.keyId = keyId
            self.publicKey = publicKey
        }
    }

    public enum SshRequest: Equatable, Hashable, Sendable {
        case login(user: String, hostKey: Data?)
        case signature(namespace: String)
    }

    public enum SshAgentRequest: Equatable, Hashable, Sendable {
        case identities
        case sign(key: Data, data: Data)
        case other
    }

    public struct SshIdentity: Equatable, Hashable, Sendable {
        public var blob: Data
        public var comment: String

        public init(blob: Data, comment: String) {
            self.blob = blob
            self.comment = comment
        }
    }

    public struct MarkedPicture: Equatable, Hashable, Sendable {
        public var rgba: Data
        public var width: UInt32
        public var height: UInt32

        public init(rgba: Data, width: UInt32, height: UInt32) {
            self.rgba = rgba
            self.width = width
            self.height = height
        }
    }

    public enum CodeSkipReason: UInt8, CaseIterable, Sendable {
        case counter = 0
        case otherKind = 1
        case unreadable = 2
    }

    public struct SkippedCode: Equatable, Hashable, Sendable {
        public var issuer: String
        public var account: String
        public var reason: CodeSkipReason

        public init(issuer: String, account: String, reason: CodeSkipReason) {
            self.issuer = issuer
            self.account = account
            self.reason = reason
        }
    }

    /// Holds the codes' secrets.
    public struct ImportedCodes: Equatable, Hashable, Sendable {
        public var codes: [Totp]
        public var skipped: [SkippedCode]
        public var batchIndex: UInt32
        public var batchSize: UInt32
        public var batchId: UInt32

        public init(codes: [Totp], skipped: [SkippedCode], batchIndex: UInt32, batchSize: UInt32, batchId: UInt32) {
            self.codes = codes
            self.skipped = skipped
            self.batchIndex = batchIndex
            self.batchSize = batchSize
            self.batchId = batchId
        }
    }

    public enum CodePlacement: Equatable, Hashable, Sendable {
        case attach(entryId: String)
        case alreadyThere(entryId: String)
        case newLogin(site: String)
        case place(candidates: [String])
    }

    /// Numbers of two new objects: end each with `objectEnd`.
    public struct NewVault: Equatable, Hashable, Sendable {
        public var vault: UInt64
        public var unlocked: UInt64

        public init(vault: UInt64, unlocked: UInt64) {
            self.vault = vault
            self.unlocked = unlocked
        }
    }

    /// Numbers of four new objects: end each with `objectEnd`.
    public struct RestoredPair: Equatable, Hashable, Sendable {
        public var key: UInt64
        public var spare: UInt64
        public var vault: UInt64
        public var unlocked: UInt64

        public init(key: UInt64, spare: UInt64, vault: UInt64, unlocked: UInt64) {
            self.key = key
            self.spare = spare
            self.vault = vault
            self.unlocked = unlocked
        }
    }

    public struct CosignerPiece: Equatable, Hashable, Sendable {
        public var entryId: String
        public var piece: Totp

        public init(entryId: String, piece: Totp) {
            self.entryId = entryId
            self.piece = piece
        }
    }

    public struct DeviceSeen: Equatable, Hashable, Sendable {
        public var id: UInt8
        public var name: String
        public var syncedAt: UInt64
        public var watermark: UInt64

        public init(id: UInt8, name: String, syncedAt: UInt64, watermark: UInt64 = UInt64(0)) {
            self.id = id
            self.name = name
            self.syncedAt = syncedAt
            self.watermark = watermark
        }
    }

    public struct DeviceBehind: Equatable, Hashable, Sendable {
        public var id: UInt8
        public var name: String
        public var lastSeen: UInt64
        public var missing: UInt32
        public var oldestMissing: UInt64
        public var unknown: Bool

        public init(id: UInt8, name: String, lastSeen: UInt64, missing: UInt32, oldestMissing: UInt64, unknown: Bool = false) {
            self.id = id
            self.name = name
            self.lastSeen = lastSeen
            self.missing = missing
            self.oldestMissing = oldestMissing
            self.unknown = unknown
        }
    }

    public struct SyncResult: Equatable, Hashable, Sendable {
        public var recordsAdded: UInt32
        public var recordsRetired: UInt32

        public init(recordsAdded: UInt32, recordsRetired: UInt32) {
            self.recordsAdded = recordsAdded
            self.recordsRetired = recordsRetired
        }
    }

    /// A locked save that waits for the user. Holds a password.
    public struct PendingSave: Equatable, Hashable, Sendable {
        /// For `unlockedVaultResolve`.
        public var record: String
        public var host: String
        public var username: String
        public var password: String
        public var notes: String
        public var editOf: String?
        public var secondFactor: SecondFactor?
        public var keepsPassword: Bool
        public var savedAt: UInt64
        public var matches: [String]
        public var retire: Bool
        public var changes: [String]
        public var noteLine: String
        public var item: Item?
        public var agentChange: Bool

        public init(record: String, host: String, username: String, password: String, notes: String, editOf: String?, secondFactor: SecondFactor?, keepsPassword: Bool, savedAt: UInt64, matches: [String], retire: Bool = false, changes: [String] = [], noteLine: String = "", item: Item? = nil, agentChange: Bool = false) {
            self.record = record
            self.host = host
            self.username = username
            self.password = password
            self.notes = notes
            self.editOf = editOf
            self.secondFactor = secondFactor
            self.keepsPassword = keepsPassword
            self.savedAt = savedAt
            self.matches = matches
            self.retire = retire
            self.changes = changes
            self.noteLine = noteLine
            self.item = item
            self.agentChange = agentChange
        }
    }

    public enum SaveResolution: Equatable, Hashable, Sendable {
        case update(entryId: String)
        case addAsNew
        case reject
    }

    /// Holds the vault's entries.
    public struct VaultContents: Equatable, Hashable, Sendable {
        public var entries: [Entry]
        public var pending: [PendingSave]
        public var accepted: UInt32
        public var dropped: UInt32
        public var decoy: DecoyState?
        public var devices: [DeviceSeen]
        public var watermark: UInt64
        public var behind: [DeviceBehind]
        public var recent: [RecentUse]
        public var lastUsed: [RecentUse]
        public var usage: [UsageRecord]
        public var shared: SharedState?
        public var shareStatus: [ShareStatus]
        public var activity: [ActivityEvent]
        public var blobs: [String]
        public var goneBlobs: [String]
        public var list: UInt64

        public init(entries: [Entry], pending: [PendingSave], accepted: UInt32, dropped: UInt32, decoy: DecoyState? = nil, devices: [DeviceSeen] = [], watermark: UInt64 = UInt64(0), behind: [DeviceBehind] = [], recent: [RecentUse] = [], lastUsed: [RecentUse] = [], usage: [UsageRecord] = [], shared: SharedState? = nil, shareStatus: [ShareStatus] = [], activity: [ActivityEvent] = [], blobs: [String] = [], goneBlobs: [String] = [], list: UInt64 = UInt64(0)) {
            self.entries = entries
            self.pending = pending
            self.accepted = accepted
            self.dropped = dropped
            self.decoy = decoy
            self.devices = devices
            self.watermark = watermark
            self.behind = behind
            self.recent = recent
            self.lastUsed = lastUsed
            self.usage = usage
            self.shared = shared
            self.shareStatus = shareStatus
            self.activity = activity
            self.blobs = blobs
            self.goneBlobs = goneBlobs
            self.list = list
        }
    }

    public struct ActivityEvent: Equatable, Hashable, Sendable {
        public var id: String
        public var at: UInt64
        public var device: UInt8
        public var kind: String
        public var site: String
        public var name: String
        public var count: UInt32
        public var inDecoy: Bool

        public init(id: String, at: UInt64, device: UInt8, kind: String, site: String, name: String, count: UInt32, inDecoy: Bool) {
            self.id = id
            self.at = at
            self.device = device
            self.kind = kind
            self.site = site
            self.name = name
            self.count = count
            self.inDecoy = inDecoy
        }
    }

    /// Of a `FoundLogin` what `activityBoxRecord` looks at. Holds a password.
    public struct ActivityLogin: Equatable, Hashable, Sendable {
        public var site: String
        public var username: String
        public var password: String

        public init(site: String, username: String, password: String) {
            self.site = site
            self.username = username
            self.password = password
        }
    }

    public struct DecoyState: Equatable, Hashable, Sendable {
        public var vault: Data
        public var ids: [String]
        public var createdAt: UInt64
        public var updatedAt: UInt64
        public var retired: Bool
        public var shown: [String]

        public init(vault: Data, ids: [String], createdAt: UInt64, updatedAt: UInt64, retired: Bool = true, shown: [String] = []) {
            self.vault = vault
            self.ids = ids
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.retired = retired
            self.shown = shown
        }
    }

    public struct DecoyActivity: Equatable, Hashable, Sendable {
        public var decoyChanged: Bool
        public var realChanged: Bool

        public init(decoyChanged: Bool, realChanged: Bool) {
            self.decoyChanged = decoyChanged
            self.realChanged = realChanged
        }
    }

    public struct BackupBlob: Equatable, Hashable, Sendable {
        public var id: String
        public var size: UInt64

        public init(id: String, size: UInt64) {
            self.id = id
            self.size = size
        }
    }

    /// `log` is the number of a new `VaultLog`: end it with `objectEnd`.
    public struct OpenedBackup: Equatable, Hashable, Sendable {
        public var createdAt: UInt64
        public var withFiles: Bool
        public var blobs: [BackupBlob]
        public var log: UInt64

        public init(createdAt: UInt64, withFiles: Bool, blobs: [BackupBlob], log: UInt64) {
            self.createdAt = createdAt
            self.withFiles = withFiles
            self.blobs = blobs
            self.log = log
        }
    }

    public enum SessionPurpose: UInt8, CaseIterable, Sendable {
        case pair = 1
        case unlock = 2
        case reshare = 3
        case share = 4
        case sync = 5
        case cosign = 6
    }

    public struct OfferInfo: Equatable, Hashable, Sendable {
        public var purpose: SessionPurpose
        public var identity: Data
        public var sessionId: Data

        public init(purpose: SessionPurpose, identity: Data, sessionId: Data) {
            self.purpose = purpose
            self.identity = identity
            self.sessionId = sessionId
        }
    }

    /// The QR's text has a secret in it.
    public struct ScannedQr: Equatable, Hashable, Sendable {
        public var qr: String
        public var vaultName: String
        public var tailcat: String

        public init(qr: String, vaultName: String, tailcat: String = "") {
            self.qr = qr
            self.vaultName = vaultName
            self.tailcat = tailcat
        }
    }

    /// Holds secrets.
    public struct DevicePackage: Equatable, Hashable, Sendable {
        public var mark: String
        public var seq: UInt64
        public var entries: [Entry]
        public var recent: [String]

        public init(mark: String, seq: UInt64, entries: [Entry], recent: [String] = []) {
            self.mark = mark
            self.seq = seq
            self.entries = entries
            self.recent = recent
        }
    }

    public struct UnsyncedNote: Equatable, Hashable, Sendable {
        public var site: String
        public var username: String
        public var kind: String
        public var at: UInt64
        public var by: String

        public init(site: String, username: String, kind: String, at: UInt64, by: String = "") {
            self.site = site
            self.username = username
            self.kind = kind
            self.at = at
            self.by = by
        }
    }

    /// `session` is the number of a new `SecureSession`: end it with `objectEnd`.
    public struct InitiatorResult: Equatable, Hashable, Sendable {
        public var session: UInt64
        public var finishMessage: Data

        public init(session: UInt64, finishMessage: Data) {
            self.session = session
            self.finishMessage = finishMessage
        }
    }

    public struct MemberGrant: Equatable, Hashable, Sendable {
        public var id: String
        public var ids: [String]
        public var keys: UInt32
        public var purpose: String
        public var at: UInt64
        public var until: UInt64
        public var ended: Bool

        public init(id: String, ids: [String], keys: UInt32, purpose: String, at: UInt64, until: UInt64, ended: Bool = false) {
            self.id = id
            self.ids = ids
            self.keys = keys
            self.purpose = purpose
            self.at = at
            self.until = until
            self.ended = ended
        }
    }

    public struct SharedMember: Equatable, Hashable, Sendable {
        public var id: String
        public var name: String
        public var kind: String
        public var key: Data
        public var identity: Data
        public var uid: UInt32
        public var addedAt: UInt64
        public var lastSeen: UInt64
        public var synced: String
        public var sent: String
        public var sentSeq: UInt64
        public var syncedVersion: UInt64
        public var own: Bool
        public var ownAll: Bool
        public var ownIds: [String]
        public var ownKinds: [String]
        public var agent: Bool
        public var ask: Bool
        public var openIds: [String]
        public var grants: [MemberGrant]

        public init(id: String, name: String, kind: String, key: Data, identity: Data, uid: UInt32, addedAt: UInt64, lastSeen: UInt64 = UInt64(0), synced: String = "", sent: String = "", sentSeq: UInt64 = UInt64(0), syncedVersion: UInt64 = UInt64(0), own: Bool = false, ownAll: Bool = false, ownIds: [String] = [], ownKinds: [String] = [], agent: Bool = false, ask: Bool = false, openIds: [String] = [], grants: [MemberGrant] = []) {
            self.id = id
            self.name = name
            self.kind = kind
            self.key = key
            self.identity = identity
            self.uid = uid
            self.addedAt = addedAt
            self.lastSeen = lastSeen
            self.synced = synced
            self.sent = sent
            self.sentSeq = sentSeq
            self.syncedVersion = syncedVersion
            self.own = own
            self.ownAll = ownAll
            self.ownIds = ownIds
            self.ownKinds = ownKinds
            self.agent = agent
            self.ask = ask
            self.openIds = openIds
            self.grants = grants
        }
    }

    public struct SharedState: Equatable, Hashable, Sendable {
        public var all: Bool
        public var ids: [String]
        public var members: [SharedMember]
        public var createdAt: UInt64
        public var updatedAt: UInt64
        public var base: String
        public var codes: Bool
        public var kinds: [String]

        public init(all: Bool, ids: [String], members: [SharedMember], createdAt: UInt64, updatedAt: UInt64, base: String = "", codes: Bool = true, kinds: [String] = []) {
            self.all = all
            self.ids = ids
            self.members = members
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.base = base
            self.codes = codes
            self.kinds = kinds
        }
    }

    public struct MemberStatus: Equatable, Hashable, Sendable {
        public var member: String
        public var lastSeen: UInt64
        public var synced: String
        public var sent: String
        public var sentSeq: UInt64
        public var syncedVersion: UInt64

        public init(member: String, lastSeen: UInt64, synced: String, sent: String, sentSeq: UInt64, syncedVersion: UInt64) {
            self.member = member
            self.lastSeen = lastSeen
            self.synced = synced
            self.sent = sent
            self.sentSeq = sentSeq
            self.syncedVersion = syncedVersion
        }
    }

    public struct ShareStatus: Equatable, Hashable, Sendable {
        public var device: UInt8
        public var members: [MemberStatus]
        public var createdAt: UInt64
        public var updatedAt: UInt64

        public init(device: UInt8, members: [MemberStatus], createdAt: UInt64, updatedAt: UInt64) {
            self.device = device
            self.members = members
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }

    public struct ShareKind: Equatable, Hashable, Sendable {
        public var kind: String
        public var name: String
        public var plural: String

        public init(kind: String, name: String, plural: String) {
            self.kind = kind
            self.name = name
            self.plural = plural
        }
    }

    public struct AskHealth: Equatable, Hashable, Sendable {
        public var why: [String]
        public var reused: UInt32
        public var group: UInt32
        public var weak: String
        public var changed: UInt64

        public init(why: [String], reused: UInt32, group: UInt32, weak: String, changed: UInt64) {
            self.why = why
            self.reused = reused
            self.group = group
            self.weak = weak
            self.changed = changed
        }
    }

    public struct AskFirstLogin: Equatable, Hashable, Sendable {
        public var id: String
        public var host: String
        public var username: String
        public var ownerCode: Bool
        public var health: AskHealth?
        public var kind: String
        public var title: String
        public var keyType: String

        public init(id: String, host: String, username: String, ownerCode: Bool, health: AskHealth?, kind: String = "", title: String = "", keyType: String = "") {
            self.id = id
            self.host = host
            self.username = username
            self.ownerCode = ownerCode
            self.health = health
            self.kind = kind
            self.title = title
            self.keyType = keyType
        }
    }

    /// Holds secrets.
    public struct MemberLogins: Equatable, Hashable, Sendable {
        public var logins: [Entry]
        public var askFirst: [AskFirstLogin]

        public init(logins: [Entry], askFirst: [AskFirstLogin]) {
            self.logins = logins
            self.askFirst = askFirst
        }
    }

    /// Holds secrets.
    public struct GrantLogin: Equatable, Hashable, Sendable {
        public var id: String
        public var host: String
        public var username: String
        public var password: String
        public var notes: String
        public var kind: String
        public var title: String
        public var keyType: String
        public var passphrase: String
        public var `public`: String

        public init(id: String, host: String, username: String, password: String, notes: String, kind: String = "", title: String = "", keyType: String = "", passphrase: String = "", `public`: String = "") {
            self.id = id
            self.host = host
            self.username = username
            self.password = password
            self.notes = notes
            self.kind = kind
            self.title = title
            self.keyType = keyType
            self.passphrase = passphrase
            self.public = `public`
        }
    }

    /// Holds secrets.
    public struct LoginGrant: Equatable, Hashable, Sendable {
        public var id: String
        public var member: String
        public var until: UInt64
        public var purpose: String
        public var logins: [GrantLogin]

        public init(id: String, member: String, until: UInt64, purpose: String, logins: [GrantLogin]) {
            self.id = id
            self.member = member
            self.until = until
            self.purpose = purpose
            self.logins = logins
        }
    }

    /// Holds secrets.
    public struct SharePackage: Equatable, Hashable, Sendable {
        public var vault: Data
        public var roster: [UInt8: Data]
        public var from: String
        public var member: String
        public var seq: UInt64
        public var logins: [Entry]
        public var version: UInt64
        public var noteKeys: [Data]
        public var askFirst: [AskFirstLogin]

        public init(vault: Data, roster: [UInt8: Data], from: String, member: String, seq: UInt64, logins: [Entry], version: UInt64 = UInt64(0), noteKeys: [Data] = [], askFirst: [AskFirstLogin] = []) {
            self.vault = vault
            self.roster = roster
            self.from = from
            self.member = member
            self.seq = seq
            self.logins = logins
            self.version = version
            self.noteKeys = noteKeys
            self.askFirst = askFirst
        }
    }

    /// Holds a password, a code's secret and a passkey's private key.
    public struct Credential: Equatable, Hashable, Sendable {
        public var username: String
        public var password: String
        public var totp: Totp?
        public var notes: String
        public var passkey: Passkey?
        public var recent: Bool
        public var home: String

        public init(username: String, password: String, totp: Totp? = nil, notes: String = "", passkey: Passkey? = nil, recent: Bool = false, home: String = "") {
            self.username = username
            self.password = password
            self.totp = totp
            self.notes = notes
            self.passkey = passkey
            self.recent = recent
            self.home = home
        }
    }

    public struct FoundCard: Equatable, Hashable, Sendable {
        public var holder: String
        public var number: String
        public var expiry: String

        public init(holder: String, number: String, expiry: String) {
            self.holder = holder
            self.number = number
            self.expiry = expiry
        }
    }

    public struct FoundItem: Equatable, Hashable, Sendable {
        public var kind: String
        public var fields: [String: String]

        public init(kind: String, fields: [String: String]) {
            self.kind = kind
            self.fields = fields
        }
    }

    /// Holds secrets. `shared` is always false: the app sets it.
    public struct FoundLogin: Equatable, Hashable, Sendable {
        public var site: String
        public var username: String
        public var password: String
        public var totp: Totp?
        public var file: String?
        public var notes: String
        public var shared: Bool
        public var recent: Bool
        public var ownerCode: Bool
        public var card: FoundCard?
        public var item: FoundItem?
        public var id: String
        public var fileRef: FileRef?

        public init(site: String, username: String, password: String, totp: Totp? = nil, file: String? = nil, notes: String = "", shared: Bool = false, recent: Bool = false, ownerCode: Bool = false, card: FoundCard? = nil, item: FoundItem? = nil, id: String = "", fileRef: FileRef? = nil) {
            self.site = site
            self.username = username
            self.password = password
            self.totp = totp
            self.file = file
            self.notes = notes
            self.shared = shared
            self.recent = recent
            self.ownerCode = ownerCode
            self.card = card
            self.item = item
            self.id = id
            self.fileRef = fileRef
        }
    }

    /// Holds the file's key.
    public struct FileRef: Equatable, Hashable, Sendable {
        public var label: String
        public var name: String
        public var mime: String
        public var size: UInt64
        public var blob: String
        public var key: String
        public var folder: String

        public init(label: String, name: String, mime: String, size: UInt64, blob: String, key: String, folder: String = "") {
            self.label = label
            self.name = name
            self.mime = mime
            self.size = size
            self.blob = blob
            self.key = key
            self.folder = folder
        }
    }

    /// Holds a private key.
    public struct Passkey: Equatable, Hashable, Sendable {
        public var rpId: String
        public var credentialId: Data
        public var userHandle: Data
        public var userName: String
        public var userDisplayName: String
        public var privateKey: Data
        public var createdAt: UInt64

        public init(rpId: String, credentialId: Data, userHandle: Data, userName: String, userDisplayName: String = "", privateKey: Data, createdAt: UInt64 = UInt64(0)) {
            self.rpId = rpId
            self.credentialId = credentialId
            self.userHandle = userHandle
            self.userName = userName
            self.userDisplayName = userDisplayName
            self.privateKey = privateKey
            self.createdAt = createdAt
        }
    }

    public struct PastPassword: Equatable, Hashable, Sendable {
        public var password: String
        public var replacedAt: UInt64

        public init(password: String, replacedAt: UInt64) {
            self.password = password
            self.replacedAt = replacedAt
        }
    }

    /// Holds what the user put in it.
    public struct Item: Equatable, Hashable, Sendable {
        public var kind: String
        public var title: String
        public var fields: [String: String]
        public var folder: String

        public init(kind: String, title: String, fields: [String: String], folder: String = "") {
            self.kind = kind
            self.title = title
            self.fields = fields
            self.folder = folder
        }
    }

    public struct SecondFactor: Equatable, Hashable, Sendable {
        public var method: String
        public var detail: String

        public init(method: String, detail: String) {
            self.method = method
            self.detail = detail
        }
    }

    /// A vault entry, whole. Holds secrets.
    public struct Entry: Equatable, Hashable, Sendable {
        public var id: String
        public var host: String
        public var username: String
        public var password: String
        public var notes: String
        public var quick: Bool
        public var createdAt: UInt64
        public var updatedAt: UInt64
        public var deleted: Bool
        public var file: FileRef?
        public var totp: Totp?
        public var passkey: Passkey?
        public var editOf: String?
        public var passwordHistory: [PastPassword]
        public var item: Item?
        public var loginUrl: String?
        public var ownerCode: Bool
        public var retiredAt: UInt64
        public var secondFactor: SecondFactor?
        public var keepsPassword: Bool
        public var changes: [String]
        public var noteLine: String
        public var label: String
        public var altHosts: [String]
        public var agentChange: Bool

        public init(id: String, host: String, username: String, password: String, notes: String, quick: Bool, createdAt: UInt64, updatedAt: UInt64, deleted: Bool, file: FileRef? = nil, totp: Totp? = nil, passkey: Passkey? = nil, editOf: String? = nil, passwordHistory: [PastPassword] = [], item: Item? = nil, loginUrl: String? = nil, ownerCode: Bool = false, retiredAt: UInt64 = UInt64(0), secondFactor: SecondFactor? = nil, keepsPassword: Bool = false, changes: [String] = [], noteLine: String = "", label: String = "", altHosts: [String] = [], agentChange: Bool = false) {
            self.id = id
            self.host = host
            self.username = username
            self.password = password
            self.notes = notes
            self.quick = quick
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.deleted = deleted
            self.file = file
            self.totp = totp
            self.passkey = passkey
            self.editOf = editOf
            self.passwordHistory = passwordHistory
            self.item = item
            self.loginUrl = loginUrl
            self.ownerCode = ownerCode
            self.retiredAt = retiredAt
            self.secondFactor = secondFactor
            self.keepsPassword = keepsPassword
            self.changes = changes
            self.noteLine = noteLine
            self.label = label
            self.altHosts = altHosts
            self.agentChange = agentChange
        }
    }

    public struct PasskeyRegistration: Equatable, Hashable, Sendable {
        public var credentialId: Data
        public var attestationObject: Data
        public var authenticatorData: Data
        public var publicKeyCose: Data
        public var publicKeySpki: Data

        public init(credentialId: Data, attestationObject: Data, authenticatorData: Data, publicKeyCose: Data, publicKeySpki: Data) {
            self.credentialId = credentialId
            self.attestationObject = attestationObject
            self.authenticatorData = authenticatorData
            self.publicKeyCose = publicKeyCose
            self.publicKeySpki = publicKeySpki
        }
    }

    public struct PasskeyAssertion: Equatable, Hashable, Sendable {
        public var credentialId: Data
        public var userHandle: Data
        public var authenticatorData: Data
        public var signature: Data

        public init(credentialId: Data, userHandle: Data, authenticatorData: Data, signature: Data) {
            self.credentialId = credentialId
            self.userHandle = userHandle
            self.authenticatorData = authenticatorData
            self.signature = signature
        }
    }

    public struct PasskeyFold: Equatable, Hashable, Sendable {
        public var passkey: String
        public var login: String

        public init(passkey: String, login: String) {
            self.passkey = passkey
            self.login = login
        }
    }

    public struct PasskeyIdentity: Equatable, Hashable, Sendable {
        public var rpId: String
        public var credentialId: Data
        public var userHandle: Data
        public var userName: String

        public init(rpId: String, credentialId: Data, userHandle: Data, userName: String) {
            self.rpId = rpId
            self.credentialId = credentialId
            self.userHandle = userHandle
            self.userName = userName
        }
    }

    /// SECRET. What the device's key said to the points of a `_begin`, in their order: ask it for
    /// one after the other and stop at the first it refuses. Give this to the `_finish` also when
    /// it refused, or none was asked for.
    public struct KeyAnswers: Equatable, Hashable, Sendable {
        public var answers: [Data]
        /// The `reason` of the `VultiError.DeviceKey` that the key threw, if it did.
        public var refused: String?

        public init(answers: [Data], refused: String?) {
            self.answers = answers
            self.refused = refused
        }
    }

    public struct DecoySlot: Equatable, Hashable, Sendable {
        public var tag: String
        public var blob: Data

        public init(tag: String, blob: Data) {
            self.tag = tag
            self.blob = blob
        }
    }

    public enum IndexSort: UInt8, CaseIterable, Sendable {
        case name = 0
        case newest = 1
        case changed = 2
        case label = 3
        case username = 4
        case retired = 5
    }

    /// The filter. `IndexView.counts` and `held` are in this order.
    public enum IndexKind: UInt8, CaseIterable, Sendable {
        case passwords = 0
        case files = 1
        case codes = 2
        case cards = 3
        case ids = 4
        case wifi = 5
        case notes = 6
        case secrets = 7
        case all = 8
    }

    public enum IndexPill: UInt8, CaseIterable, Sendable {
        case all = 0
        case shared = 1
        case decoy = 2
    }

    public enum IndexFactor: Equatable, Hashable, Sendable {
        case vulti
        case email(address: String)
        case number(digits: String)
        case other
        case none
    }

    public struct IndexFactorChoice: Equatable, Hashable, Sendable {
        public var factor: IndexFactor
        public var shown: String
        public var count: UInt32

        public init(factor: IndexFactor, shown: String, count: UInt32) {
            self.factor = factor
            self.shown = shown
            self.count = count
        }
    }

    public struct IndexAsk: Equatable, Hashable, Sendable {
        public var query: String
        public var sort: IndexSort
        public var kind: IndexKind
        public var factor: IndexFactor?
        public var pill: IndexPill?
        public var used: [String: UInt64]

        public init(query: String, sort: IndexSort, kind: IndexKind, factor: IndexFactor?, pill: IndexPill?, used: [String: UInt64]) {
            self.query = query
            self.sort = sort
            self.kind = kind
            self.factor = factor
            self.pill = pill
            self.used = used
        }
    }

    public struct IndexSite: Equatable, Hashable, Sendable {
        public var line: UInt32
        public var shown: String
        public var logins: Data

        public init(line: UInt32, shown: String, logins: Data) {
            self.line = line
            self.shown = shown
            self.logins = logins
        }
    }

    public struct IndexGroup: Equatable, Hashable, Sendable {
        public var key: String
        public var name: String
        public var count: UInt32

        public init(key: String, name: String, count: UInt32) {
            self.key = key
            self.name = name
            self.count = count
        }
    }

    public struct IndexView: Equatable, Hashable, Sendable {
        public var rows: Data
        public var recent: Data
        public var long: Bool
        public var letters: String
        public var letterLines: [UInt32]
        public var lines: Data
        public var sites: [IndexSite]
        public var groups: [IndexGroup]
        public var counts: [UInt32]
        public var held: [Bool]
        public var filter: Bool
        public var kind: IndexKind
        public var retired: Bool

        public init(rows: Data, recent: Data, long: Bool, letters: String, letterLines: [UInt32], lines: Data, sites: [IndexSite], groups: [IndexGroup], counts: [UInt32], held: [Bool], filter: Bool, kind: IndexKind, retired: Bool) {
            self.rows = rows
            self.recent = recent
            self.long = long
            self.letters = letters
            self.letterLines = letterLines
            self.lines = lines
            self.sites = sites
            self.groups = groups
            self.counts = counts
            self.held = held
            self.filter = filter
            self.kind = kind
            self.retired = retired
        }
    }

    public struct IndexPasskey: Equatable, Hashable, Sendable {
        public var passkey: UInt32
        public var login: UInt32

        public init(passkey: UInt32, login: UInt32) {
            self.passkey = passkey
            self.login = login
        }
    }

    public struct IndexMove: Equatable, Hashable, Sendable {
        public var row: UInt32
        public var folder: String

        public init(row: UInt32, folder: String) {
            self.row = row
            self.folder = folder
        }
    }

    public struct UsageRecord: Equatable, Hashable, Sendable {
        public var device: UInt8
        public var notes: String

        public init(device: UInt8, notes: String) {
            self.device = device
            self.notes = notes
        }
    }

    public struct RecentUse: Equatable, Hashable, Sendable {
        public var id: String
        public var usedAt: UInt64

        public init(id: String, usedAt: UInt64) {
            self.id = id
            self.usedAt = usedAt
        }
    }

    public struct DeviceUses: Equatable, Hashable, Sendable {
        public var device: UInt8
        public var count: UInt32

        public init(device: UInt8, count: UInt32) {
            self.device = device
            self.count = count
        }
    }

    public struct DeviceName: Equatable, Hashable, Sendable {
        public var id: UInt8
        public var name: String

        public init(id: UInt8, name: String) {
            self.id = id
            self.name = name
        }
    }

    public struct EntryUsage: Equatable, Hashable, Sendable {
        public var total: UInt32
        public var recent: UInt32
        public var lastUsed: UInt64
        public var months: [UInt32]
        public var devices: [DeviceUses]

        public init(total: UInt32, recent: UInt32, lastUsed: UInt64, months: [UInt32], devices: [DeviceUses]) {
            self.total = total
            self.recent = recent
            self.lastUsed = lastUsed
            self.months = months
            self.devices = devices
        }
    }

    public enum PendingPassword: Equatable, Hashable, Sendable {
        case same
        case earlier(until: UInt64)
        case older(changed: UInt64)
        case new
    }

    public struct ItemField: Equatable, Hashable, Sendable {
        public var key: String
        public var label: String
        public var secret: Bool
        public var multiline: Bool
        public var hint: String
        public var choices: [String]
        public var date: Bool

        public init(key: String, label: String, secret: Bool, multiline: Bool, hint: String, choices: [String], date: Bool) {
            self.key = key
            self.label = label
            self.secret = secret
            self.multiline = multiline
            self.hint = hint
            self.choices = choices
            self.date = date
        }
    }

    public struct ItemKind: Equatable, Hashable, Sendable {
        public var kind: String
        public var name: String
        public var plural: String
        public var fields: [ItemField]
        public var group: String
        public var titled: Bool
        public var types: [String]

        public init(kind: String, name: String, plural: String, fields: [ItemField], group: String, titled: Bool, types: [String]) {
            self.kind = kind
            self.name = name
            self.plural = plural
            self.fields = fields
            self.group = group
            self.titled = titled
            self.types = types
        }
    }

    /// Holds the file's key.
    public struct SealedFile: Equatable, Hashable, Sendable {
        public var blob: Data
        public var blobId: String
        public var key: String

        public init(blob: Data, blobId: String, key: String) {
            self.blob = blob
            self.blobId = blobId
            self.key = key
        }
    }

    public struct SiteLabels: Equatable, Hashable, Sendable {
        public var shown: String
        public var name: String
        public var key: String

        public init(shown: String, name: String, key: String) {
            self.shown = shown
            self.name = name
            self.key = key
        }
    }

    public enum LoginImportError: Error, Equatable, Hashable, Sendable {
        case notText
        case noColumns
        case empty
        case tooLarge
    }

    public struct LoginImportRow: Equatable, Hashable, Sendable {
        public var title: String
        public var url: String
        public var username: String
        public var password: String
        public var notes: String
        public var otp: String

        public init(title: String, url: String, username: String, password: String, notes: String, otp: String) {
            self.title = title
            self.url = url
            self.username = username
            self.password = password
            self.notes = notes
            self.otp = otp
        }
    }

    public struct LoginImportCounts: Equatable, Hashable, Sendable {
        public var new: UInt32
        public var duplicates: UInt32
        public var repeated: UInt32
        public var unusable: UInt32
        public var noPasswords: Bool

        public init(new: UInt32, duplicates: UInt32, repeated: UInt32, unusable: UInt32, noPasswords: Bool) {
            self.new = new
            self.duplicates = duplicates
            self.repeated = repeated
            self.unusable = unusable
            self.noPasswords = noPasswords
        }
    }

    public struct ListedLogin: Equatable, Hashable, Sendable {
        public var host: String
        public var username: String

        public init(host: String, username: String) {
            self.host = host
            self.username = username
        }
    }

    /// This file's number. It goes up with every change of a function, a type or a meaning; the
    /// app refuses another.
    public static func interfaceVersion() throws -> UInt32 {
        return try library.require("vb_mac_interface_version") {
            vb_mac_interface_version($0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func defaultPasswordStyle() throws -> PasswordStyle {
        return try library.require("vb_mac_default_password_style") {
            vb_mac_default_password_style($0, $1)
        } read: { r in
            try PasswordStyle(from: &r)
        }
    }

    /// A new password from the system's random source. The result is a secret.
    public static func generatePassword(style: PasswordStyle) throws -> String {
        return try library.require("vb_mac_generate_password") {
            vb_mac_generate_password(UInt64(style.words), style.digits ? 1 : 0, style.special ? 1 : 0, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.string()
        }
    }

    public static func passwordStrength(style: PasswordStyle) throws -> String {
        return try library.require("vb_mac_password_strength") {
            vb_mac_password_strength(UInt64(style.words), style.digits ? 1 : 0, style.special ? 1 : 0, $0, $1)
        } read: { r in
            try r.string()
        }
    }

    public static func parseOtpauth(uri: String) throws -> Totp {
        return try vbSlice(uri) { vbP0, vbN0 in
            try library.require("vb_mac_parse_otpauth") {
                vb_mac_parse_otpauth(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try Totp(from: &r)
            }
        }
    }

    public static func totpFromSecret(secret: String, issuer: String, account: String) throws -> Totp {
        return try vbSlice(secret) { vbP0, vbN0 in
            try vbSlice(issuer) { vbP1, vbN1 in
                try vbSlice(account) { vbP2, vbN2 in
                    try library.require("vb_mac_totp_from_secret") {
                        vb_mac_totp_from_secret(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try Totp(from: &r)
                    }
                }
            }
        }
    }

    public static func totpFixedValue(value: String) throws -> Totp? {
        return try vbSlice(value) { vbP0, vbN0 in
            try library.call("vb_mac_totp_fixed_value") {
                vb_mac_totp_fixed_value(vbP0, vbN0, $0, $1)
            } read: { r in
                try Totp(from: &r)
            }
        }
    }

    public static func totpJoin(mine: Totp, theirs: Totp) throws -> Totp {
        let vbIn0 = VBFrame()
        try mine.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try theirs.write(to: vbIn1)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_totp_join") {
                    vb_mac_totp_join(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try Totp(from: &r)
                }
            }
        }
    }

    public static func totpCode(totp: Totp, unixSeconds: UInt64) throws -> TotpCode {
        let vbIn0 = VBFrame()
        try totp.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_totp_code") {
                vb_mac_totp_code(vbP0, vbN0, unixSeconds, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try TotpCode(from: &r)
            }
        }
    }

    /// - Parameter usage: Each `UsageRecord.notes`.
    public static func passwordHealth(entries: [HealthEntry], now: UInt64, ranges: [String: String], usage: [String]) throws -> PasswordHealth {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.map(ranges) { vbK0, vbX0 in try vbIn1.string(vbK0); try vbIn1.string(vbX0) }
        let vbIn2 = VBFrame()
        try vbIn2.list(usage) { vbX0 in try vbIn2.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_password_health", room: vbN0) {
                        vb_mac_password_health(vbP0, vbN0, now, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try PasswordHealth(from: &r)
                    }
                }
            }
        }
    }

    public static func breachPrefixes(entries: [HealthEntry]) throws -> [String] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_breach_prefixes") {
                vb_mac_breach_prefixes(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try $0.string() }
            }
        }
    }

    public static func changePasswordUrl(host: String) throws -> String? {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.call("vb_mac_change_password_url") {
                vb_mac_change_password_url(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    /// A random key id is drawn.
    public static func keyShareSshNewKey(share: UInt64) throws -> SshKey {
        return try library.require("vb_mac_key_share_ssh_new_key") {
            vb_mac_key_share_ssh_new_key(share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try SshKey(from: &r)
        }
    }

    public static func keyShareSshPublicKey(share: UInt64, keyId: Data) throws -> Data {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_ssh_public_key") {
                vb_mac_key_share_ssh_public_key(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// The signing root's share, sealed to the device's own key.
    public static func keyShareSshSealedShare(share: UInt64, deviceKey: Data) throws -> Data {
        return try vbSlice(deviceKey) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_ssh_sealed_share") {
                vb_mac_key_share_ssh_sealed_share(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// The number of a new `SshSignSession`.
    public static func keyShareSshSign(share: UInt64, keyId: Data) throws -> UInt64 {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_ssh_sign") {
                vb_mac_key_share_ssh_sign(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// ONLY after authenticating the asking device and showing the user what `sshDescribe` says.
    public static func keyShareSshCosign(share: UInt64, keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try vbSlice(data) { vbP1, vbN1 in
                try vbSlice(commitment) { vbP2, vbN2 in
                    try library.require("vb_mac_key_share_ssh_cosign") {
                        vb_mac_key_share_ssh_cosign(share, vbP0, vbN0, vbP1, vbN1, UInt64(asker), vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.bytes()
                    }
                }
            }
        }
    }

    /// The point to give the device key, X9.63: `sshOpenShareFinish` takes its answer.
    public static func sshOpenShareBegin(ownKey: Data, sealed: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_ssh_open_share_begin") {
                    vb_mac_ssh_open_share_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The number of a new `SshShare`. `shared` is the device key's answer: SECRET.
    public static func sshOpenShareFinish(ownKey: Data, sealed: Data, shared: Data) throws -> UInt64 {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try vbSlice(shared) { vbP2, vbN2 in
                    try library.require("vb_mac_ssh_open_share_finish") {
                        vb_mac_ssh_open_share_finish(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.u64()
                    }
                }
            }
        }
    }

    public static func sshShareDeviceId(share: UInt64) throws -> UInt8 {
        return try library.require("vb_mac_ssh_share_device_id") {
            vb_mac_ssh_share_device_id(share, $0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func sshShareEpoch(share: UInt64) throws -> UInt32 {
        return try library.require("vb_mac_ssh_share_epoch") {
            vb_mac_ssh_share_epoch(share, $0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func sshSharePublicKey(share: UInt64, keyId: Data) throws -> Data {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_share_public_key") {
                vb_mac_ssh_share_public_key(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// The number of a new `SshSignSession`.
    public static func sshShareSign(share: UInt64, keyId: Data) throws -> UInt64 {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_share_sign") {
                vb_mac_ssh_share_sign(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// As `keyShareSshCosign`, with its ONLY.
    public static func sshShareCosign(share: UInt64, keyId: Data, data: Data, asker: UInt8, commitment: Data) throws -> Data {
        return try vbSlice(keyId) { vbP0, vbN0 in
            try vbSlice(data) { vbP1, vbN1 in
                try vbSlice(commitment) { vbP2, vbN2 in
                    try library.require("vb_mac_ssh_share_cosign") {
                        vb_mac_ssh_share_cosign(share, vbP0, vbN0, vbP1, vbN1, UInt64(asker), vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.bytes()
                    }
                }
            }
        }
    }

    public static func sshSignSessionCommitment(session: UInt64) throws -> Data {
        return try library.require("vb_mac_ssh_sign_session_commitment") {
            vb_mac_ssh_sign_session_commitment(session, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// Signs once: any call uses the session up, one that fails too.
    public static func sshSignSessionFinish(session: UInt64, data: Data, cosigner: UInt8, cosigned: Data) throws -> Data {
        return try vbSlice(data) { vbP0, vbN0 in
            try vbSlice(cosigned) { vbP1, vbN1 in
                try library.require("vb_mac_ssh_sign_session_finish") {
                    vb_mac_ssh_sign_session_finish(session, vbP0, vbN0, UInt64(cosigner), vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    public static func sshDescribe(data: Data, key: Data) throws -> SshRequest {
        return try vbSlice(data) { vbP0, vbN0 in
            try vbSlice(key) { vbP1, vbN1 in
                try library.require("vb_mac_ssh_describe") {
                    vb_mac_ssh_describe(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try SshRequest(from: &r)
                }
            }
        }
    }

    public static func sshDeviceKey(x963: Data) throws -> Data {
        return try vbSlice(x963) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_device_key") {
                vb_mac_ssh_device_key(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func sshDeviceSignature(der: Data) throws -> Data {
        return try vbSlice(der) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_device_signature") {
                vb_mac_ssh_device_signature(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func sshAuthorizedKey(blob: Data, comment: String) throws -> String {
        return try vbSlice(blob) { vbP0, vbN0 in
            try vbSlice(comment) { vbP1, vbN1 in
                try library.require("vb_mac_ssh_authorized_key") {
                    vb_mac_ssh_authorized_key(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.string()
                }
            }
        }
    }

    public static func sshKeyBlob(line: String) throws -> Data {
        return try vbSlice(line) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_key_blob") {
                vb_mac_ssh_key_blob(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func sshFingerprint(blob: Data) throws -> String {
        return try vbSlice(blob) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_fingerprint") {
                vb_mac_ssh_fingerprint(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func sshKeyIdField() throws -> String {
        return try library.require("vb_mac_ssh_key_id_field") {
            vb_mac_ssh_key_id_field($0, $1)
        } read: { r in
            try r.string()
        }
    }

    public static func sshSignerField() throws -> String {
        return try library.require("vb_mac_ssh_signer_field") {
            vb_mac_ssh_signer_field($0, $1)
        } read: { r in
            try r.string()
        }
    }

    public static func sshSignerTwo() throws -> String {
        return try library.require("vb_mac_ssh_signer_two") {
            vb_mac_ssh_signer_two($0, $1)
        } read: { r in
            try r.string()
        }
    }

    public static func sshAgentBodyLength(header: Data) throws -> UInt32? {
        return try vbSlice(header) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_agent_body_length") {
                vb_mac_ssh_agent_body_length(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.optional { try $0.u32() }
            }
        }
    }

    public static func sshAgentRequest(body: Data) throws -> SshAgentRequest {
        return try vbSlice(body) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_agent_request") {
                vb_mac_ssh_agent_request(vbP0, vbN0, $0, $1)
            } read: { r in
                try SshAgentRequest(from: &r)
            }
        }
    }

    public static func sshAgentIdentities(keys: [SshIdentity]) throws -> Data {
        let vbIn0 = VBFrame()
        try vbIn0.list(keys) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_agent_identities") {
                vb_mac_ssh_agent_identities(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func sshAgentSignature(signature: Data) throws -> Data {
        return try vbSlice(signature) { vbP0, vbN0 in
            try library.require("vb_mac_ssh_agent_signature") {
                vb_mac_ssh_agent_signature(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func sshAgentFailure() throws -> Data {
        return try library.require("vb_mac_ssh_agent_failure") {
            vb_mac_ssh_agent_failure($0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func emergencyDeviceId() throws -> UInt8 {
        return try library.require("vb_mac_emergency_device_id") {
            vb_mac_emergency_device_id($0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func spareKeyId() throws -> UInt8 {
        return try library.require("vb_mac_spare_key_id") {
            vb_mac_spare_key_id($0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func minPassphraseLength() throws -> UInt32 {
        return try library.require("vb_mac_min_passphrase_length") {
            vb_mac_min_passphrase_length($0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func emergencyMembers(participants: Data) throws -> Data {
        return try vbSlice(participants) { vbP0, vbN0 in
            try library.require("vb_mac_emergency_members") {
                vb_mac_emergency_members(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    /// Slow on purpose: not on the main thread.
    public static func sealEmergencyKey(share: UInt64, passphrase: String, vaultName: String) throws -> String {
        return try vbSlice(passphrase) { vbP0, vbN0 in
            try vbSlice(vaultName) { vbP1, vbN1 in
                try library.require("vb_mac_seal_emergency_key") {
                    vb_mac_seal_emergency_key(share, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.string()
                }
            }
        }
    }

    /// Slow on purpose: not on the main thread.
    public static func sealEmergencyCode(share: UInt64, spare: Data, passphrase: String, vaultName: String) throws -> String {
        return try vbSlice(spare) { vbP0, vbN0 in
            try vbSlice(passphrase) { vbP1, vbN1 in
                try vbSlice(vaultName) { vbP2, vbN2 in
                    try library.require("vb_mac_seal_emergency_code") {
                        vb_mac_seal_emergency_code(share, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.string()
                    }
                }
            }
        }
    }

    /// Slow on purpose: not on the main thread.
    public static func decoyEmergencyCode(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
        return try vbSlice(passphrase) { vbP0, vbN0 in
            try vbSlice(vaultName) { vbP1, vbN1 in
                try library.require("vb_mac_decoy_emergency_code") {
                    vb_mac_decoy_emergency_code(UInt64(epoch), vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.string()
                }
            }
        }
    }

    /// Slow on purpose: not on the main thread.
    public static func decoyEmergencyKey(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
        return try vbSlice(passphrase) { vbP0, vbN0 in
            try vbSlice(vaultName) { vbP1, vbN1 in
                try library.require("vb_mac_decoy_emergency_key") {
                    vb_mac_decoy_emergency_key(UInt64(epoch), vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.string()
                }
            }
        }
    }

    public static func emergencyDecoySealed() throws -> Data {
        return try library.require("vb_mac_emergency_decoy_sealed") {
            vb_mac_emergency_decoy_sealed($0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func isEmergencyKey(text: String) throws -> Bool {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.require("vb_mac_is_emergency_key") {
                vb_mac_is_emergency_key(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bool()
            }
        }
    }

    /// The number of a new `HiddenPicture`: end it with `objectEnd`.
    public static func hiddenPictureNew() throws -> UInt64 {
        return try library.require("vb_mac_hidden_picture_new") {
            vb_mac_hidden_picture_new($0, $1)
        } read: { r in
            guard try r.u8() == 0 else { throw VBMalformed() }
            return try r.u64()
        }
    }

    /// The number of a new `HiddenPicture`: end it with `objectEnd`.
    public static func hiddenPictureDecoy() throws -> UInt64 {
        return try library.require("vb_mac_hidden_picture_decoy") {
            vb_mac_hidden_picture_decoy($0, $1)
        } read: { r in
            guard try r.u8() == 0 else { throw VBMalformed() }
            return try r.u64()
        }
    }

    /// The number of a new `HiddenPicture`: end it with `objectEnd`.
    public static func hiddenPictureFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_hidden_picture_from_bytes") {
                vb_mac_hidden_picture_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// SECRET.
    public static func hiddenPictureBytes(picture: UInt64) throws -> Data {
        return try library.require("vb_mac_hidden_picture_bytes") {
            vb_mac_hidden_picture_bytes(picture, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func hiddenPictureSeal(picture: UInt64, share: UInt64) throws -> Data {
        return try library.require("vb_mac_hidden_picture_seal") {
            vb_mac_hidden_picture_seal(picture, share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// RGBA. Seconds to a minute: not on the main thread.
    public static func hiddenPictureHide(picture: UInt64, rgba: Data, width: UInt32, height: UInt32) throws -> MarkedPicture {
        return try vbSlice(rgba) { vbP0, vbN0 in
            try library.require("vb_mac_hidden_picture_hide") {
                vb_mac_hidden_picture_hide(picture, vbP0, vbN0, UInt64(width), UInt64(height), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try MarkedPicture(from: &r)
            }
        }
    }

    /// The number of a new `EmergencyKey`: end it with `objectEnd`. RGBA. About a second: not on
    /// the main thread.
    public static func emergencyKeyFromPicture(rgba: Data, width: UInt32, height: UInt32) throws -> UInt64 {
        return try vbSlice(rgba) { vbP0, vbN0 in
            try library.require("vb_mac_emergency_key_from_picture") {
                vb_mac_emergency_key_from_picture(vbP0, vbN0, UInt64(width), UInt64(height), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// The number of a new `EmergencyKey`: end it with `objectEnd`. Slow on purpose: not on the
    /// main thread.
    public static func emergencyKeyOpen(text: String, passphrase: String) throws -> UInt64 {
        return try vbSlice(text) { vbP0, vbN0 in
            try vbSlice(passphrase) { vbP1, vbN1 in
                try library.require("vb_mac_emergency_key_open") {
                    vb_mac_emergency_key_open(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    public static func emergencyKeyEpoch(key: UInt64) throws -> UInt32 {
        return try library.require("vb_mac_emergency_key_epoch") {
            vb_mac_emergency_key_epoch(key, $0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func emergencyKeyIsHidden(key: UInt64) throws -> Bool {
        return try library.require("vb_mac_emergency_key_is_hidden") {
            vb_mac_emergency_key_is_hidden(key, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func emergencyKeyIsKeyOf(key: UInt64, picture: UInt64) throws -> Bool {
        return try library.require("vb_mac_emergency_key_is_key_of") {
            vb_mac_emergency_key_is_key_of(key, picture, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    /// The number of a new `KeyShare`: end it with `objectEnd`.
    public static func emergencyKeyShareFor(key: UInt64, own: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_emergency_key_share_for") {
            vb_mac_emergency_key_share_for(key, own, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    public static func cosignerFirstId() throws -> UInt8 {
        return try library.require("vb_mac_cosigner_first_id") {
            vb_mac_cosigner_first_id($0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func cosignerLastId() throws -> UInt8 {
        return try library.require("vb_mac_cosigner_last_id") {
            vb_mac_cosigner_last_id($0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func isCosignerId(id: UInt8) throws -> Bool {
        return try library.require("vb_mac_is_cosigner_id") {
            vb_mac_is_cosigner_id(UInt64(id), $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func nextCosignerId(share: UInt64) throws -> UInt8 {
        return try library.require("vb_mac_next_cosigner_id") {
            vb_mac_next_cosigner_id(share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u8()
        }
    }

    /// SECRET between the two who enroll.
    public static func newEnrollSeed() throws -> Data {
        return try library.require("vb_mac_new_enroll_seed") {
            vb_mac_new_enroll_seed($0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// SECRET.
    public static func enrollPart(share: UInt64, participants: Data, newId: UInt8, seed: Data) throws -> Data {
        return try vbSlice(participants) { vbP0, vbN0 in
            try vbSlice(seed) { vbP1, vbN1 in
                try library.require("vb_mac_enroll_part") {
                    vb_mac_enroll_part(share, vbP0, vbN0, UInt64(newId), vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The number of a new `KeyShare`: end it with `objectEnd`.
    public static func enrollCosigner(newId: UInt8, publicShares: Data, parts: [Data]) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try vbIn1.list(parts) { vbX0 in try vbIn1.bytes(vbX0) }
        return try vbSlice(publicShares) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_enroll_cosigner") {
                    vb_mac_enroll_cosigner(UInt64(newId), vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// The number of a new `KeyShare`: end it with `objectEnd`.
    public static func shareWithCosigner(share: UInt64, id: UInt8) throws -> UInt64 {
        return try library.require("vb_mac_share_with_cosigner") {
            vb_mac_share_with_cosigner(share, UInt64(id), $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `KeyShare`: end it with `objectEnd`.
    public static func shareWithoutCosigner(share: UInt64, id: UInt8) throws -> UInt64 {
        return try library.require("vb_mac_share_without_cosigner") {
            vb_mac_share_without_cosigner(share, UInt64(id), $0, $1)
        } read: { r in
            guard try r.u8() == 0 else { throw VBMalformed() }
            return try r.u64()
        }
    }

    public static func shareCosigners(share: UInt64) throws -> Data {
        return try library.require("vb_mac_share_cosigners") {
            vb_mac_share_cosigners(share, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// SECRET. Refused for a challenge that is not one of `allowed`.
    public static func cosignUnlock(share: UInt64, challenge: Data, allowed: [Data]) throws -> Data {
        let vbIn1 = VBFrame()
        try vbIn1.list(allowed) { vbX0 in try vbIn1.bytes(vbX0) }
        return try vbSlice(challenge) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_cosign_unlock") {
                    vb_mac_cosign_unlock(share, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    public static func sealEnrollPart(part: Data, cosignerKey: Data) throws -> Data {
        return try vbSlice(part) { vbP0, vbN0 in
            try vbSlice(cosignerKey) { vbP1, vbN1 in
                try library.require("vb_mac_seal_enroll_part") {
                    vb_mac_seal_enroll_part(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The point to give the device's key (X9.63).
    public static func openEnrollPartBegin(ownKey: Data, sealed: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_open_enroll_part_begin") {
                    vb_mac_open_enroll_part_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// SECRET. `sharedSecret` is what the device's key gave for `openEnrollPartBegin`'s point.
    public static func openEnrollPartFinish(ownKey: Data, sealed: Data, sharedSecret: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try vbSlice(sharedSecret) { vbP2, vbN2 in
                    try library.require("vb_mac_open_enroll_part_finish") {
                        vb_mac_open_enroll_part_finish(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.bytes()
                    }
                }
            }
        }
    }

    public static func proveHoldsShare(share: UInt64, context: Data) throws -> Data {
        return try vbSlice(context) { vbP0, vbN0 in
            try library.require("vb_mac_prove_holds_share") {
                vb_mac_prove_holds_share(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func verifyHoldsShare(share: UInt64, proof: Data, context: Data) throws -> UInt8 {
        return try vbSlice(proof) { vbP0, vbN0 in
            try vbSlice(context) { vbP1, vbN1 in
                try library.require("vb_mac_verify_holds_share") {
                    vb_mac_verify_holds_share(share, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u8()
                }
            }
        }
    }

    public static func isCodeTransfer(text: String) throws -> Bool {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.require("vb_mac_is_code_transfer") {
                vb_mac_is_code_transfer(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bool()
            }
        }
    }

    public static func parseCodeTransfer(uri: String) throws -> ImportedCodes {
        return try vbSlice(uri) { vbP0, vbN0 in
            try library.require("vb_mac_parse_code_transfer") {
                vb_mac_parse_code_transfer(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try ImportedCodes(from: &r)
            }
        }
    }

    public static func parseCodeExport(data: Data) throws -> ImportedCodes {
        return try vbSlice(data) { vbP0, vbN0 in
            try library.require("vb_mac_parse_code_export") {
                vb_mac_parse_code_export(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try ImportedCodes(from: &r)
            }
        }
    }

    public static func planCodeImport(entries: [Entry], codes: [Totp]) throws -> [CodePlacement] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(codes) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_plan_code_import") {
                    vb_mac_plan_code_import(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try CodePlacement(from: &$0) }
                }
            }
        }
    }

    /// SECRET: every password is readable in it.
    public static func loginsCsv(entries: [Entry]) throws -> String {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_logins_csv", room: vbN0) {
                vb_mac_logins_csv(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    /// The number of a new `Vault`: end it with `objectEnd`.
    public static func vaultFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_vault_from_bytes") {
                vb_mac_vault_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func vaultToBytes(vault: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_to_bytes") {
            vb_mac_vault_to_bytes(vault, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func vaultUnlockChallenge(vault: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_unlock_challenge") {
            vb_mac_vault_unlock_challenge(vault, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func vaultSealEntry(vault: UInt64, entry: Entry) throws -> Data {
        let vbIn0 = VBFrame()
        try entry.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_vault_seal_entry") {
                vb_mac_vault_seal_entry(vault, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// The number of a new `UnlockedVault`: end it with `objectEnd`.
    public static func vaultUnlock(vault: UInt64, publicShares: Data, partials: [Data]) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try vbIn1.list(partials) { vbX0 in try vbIn1.bytes(vbX0) }
        return try vbSlice(publicShares) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_vault_unlock") {
                    vb_mac_vault_unlock(vault, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    public static func createVaultUnlocked(share: UInt64) throws -> NewVault {
        return try library.require("vb_mac_create_vault_unlocked") {
            vb_mac_create_vault_unlocked(share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try NewVault(from: &r)
        }
    }

    public static func restoreUnlock(head: Data, a: UInt64, b: UInt64) throws -> RestoredPair {
        return try vbSlice(head) { vbP0, vbN0 in
            try library.require("vb_mac_restore_unlock") {
                vb_mac_restore_unlock(vbP0, vbN0, a, b, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try RestoredPair(from: &r)
            }
        }
    }

    /// Not in vulti-ffi: decision 81.
    public static func restoreWithPicture(head: Data, picture: UInt64) throws -> RestoredPair {
        return try vbSlice(head) { vbP0, vbN0 in
            try library.require("vb_mac_restore_with_picture") {
                vb_mac_restore_with_picture(vbP0, vbN0, picture, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try RestoredPair(from: &r)
            }
        }
    }

    /// Not in vulti-ffi: decision 81.
    public static func backupKeyBoxes(head: Data) throws -> Data {
        return try vbSlice(head) { vbP0, vbN0 in
            try library.require("vb_mac_backup_key_boxes") {
                vb_mac_backup_key_boxes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// SECRET.
    public static func unlockedVaultCosignerPieces(unlocked: UInt64, entries: [Entry], id: UInt8) throws -> [CosignerPiece] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_cosigner_pieces") {
                vb_mac_unlocked_vault_cosigner_pieces(unlocked, vbP0, vbN0, UInt64(id), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try CosignerPiece(from: &$0) }
            }
        }
    }

    public static func unlockedVaultCosignProof(unlocked: UInt64, request: Data) throws -> Data {
        return try vbSlice(request) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_cosign_proof") {
                vb_mac_unlocked_vault_cosign_proof(unlocked, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func unlockedVaultCosignProofOk(unlocked: UInt64, request: Data, proof: Data) throws -> Bool {
        return try vbSlice(request) { vbP0, vbN0 in
            try vbSlice(proof) { vbP1, vbN1 in
                try library.require("vb_mac_unlocked_vault_cosign_proof_ok") {
                    vb_mac_unlocked_vault_cosign_proof_ok(unlocked, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.bool()
                }
            }
        }
    }

    /// The number of a new `VaultLog`: end it with `objectEnd`.
    public static func vaultLogNew() throws -> UInt64 {
        return try library.require("vb_mac_vault_log_new") {
            vb_mac_vault_log_new($0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `VaultLog`: end it with `objectEnd`.
    public static func vaultLogFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_from_bytes") {
                vb_mac_vault_log_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func vaultLogToBytes(log: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_log_to_bytes") {
            vb_mac_vault_log_to_bytes(log, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func vaultLogCount(log: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_vault_log_count") {
            vb_mac_vault_log_count(log, $0, $1)
        } read: { r in
            try r.u64()
        }
    }

    public static func vaultLogVersion(log: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_vault_log_version") {
            vb_mac_vault_log_version(log, $0, $1)
        } read: { r in
            try r.u64()
        }
    }

    /// Always true: nothing says whether the record was there or retired.
    public static func vaultLogAdd(log: UInt64, sealed: Data) throws -> Bool {
        return try vbSlice(sealed) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_add") {
                vb_mac_vault_log_add(log, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bool()
            }
        }
    }

    public static func vaultLogApply(log: UInt64, vault: UInt64, delta: Data) throws -> SyncResult {
        return try vbSlice(delta) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_apply") {
                vb_mac_vault_log_apply(log, vault, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try SyncResult(from: &r)
            }
        }
    }

    public static func vaultLogSummary(log: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_log_summary") {
            vb_mac_vault_log_summary(log, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func vaultLogDeltaFor(log: UInt64, theirSummary: Data) throws -> Data {
        return try vbSlice(theirSummary) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_delta_for") {
                vb_mac_vault_log_delta_for(log, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func vaultLogDeltaPartsFor(log: UInt64, theirSummary: Data, maxBytes: UInt64) throws -> [Data] {
        return try vbSlice(theirSummary) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_delta_parts_for") {
                vb_mac_vault_log_delta_parts_for(log, vbP0, vbN0, maxBytes, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    public static func vaultLogDeltaPartsForSketch(log: UInt64, sketch: Data, maxBytes: UInt64) throws -> [Data] {
        return try vbSlice(sketch) { vbP0, vbN0 in
            try library.require("vb_mac_vault_log_delta_parts_for_sketch") {
                vb_mac_vault_log_delta_parts_for_sketch(log, vbP0, vbN0, maxBytes, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// Another one each time: its salt is random.
    public static func vaultLogSketch(log: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_log_sketch") {
            vb_mac_vault_log_sketch(log, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func vaultLogFingerprint(log: UInt64) throws -> Data {
        return try library.require("vb_mac_vault_log_fingerprint") {
            vb_mac_vault_log_fingerprint(log, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func packSummary(summary: Data) throws -> Data {
        return try vbSlice(summary) { vbP0, vbN0 in
            try library.require("vb_mac_pack_summary", room: vbN0) {
                vb_mac_pack_summary(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func packDelta(delta: Data) throws -> Data {
        return try vbSlice(delta) { vbP0, vbN0 in
            try library.require("vb_mac_pack_delta", room: vbN0) {
                vb_mac_pack_delta(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func unpackSync(bytes: Data) throws -> Data {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_unpack_sync", room: vbN0) {
                vb_mac_unpack_sync(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func deltaChanges(delta: Data) throws -> UInt32 {
        return try vbSlice(delta) { vbP0, vbN0 in
            try library.require("vb_mac_delta_changes") {
                vb_mac_delta_changes(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.u32()
            }
        }
    }

    public static func sketchFingerprint(sketch: Data) throws -> Data {
        return try vbSlice(sketch) { vbP0, vbN0 in
            try library.require("vb_mac_sketch_fingerprint") {
                vb_mac_sketch_fingerprint(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func unseenDevices(behind: [DeviceBehind], me: UInt8, roster: Data, now: UInt64) throws -> [DeviceBehind] {
        let vbIn0 = VBFrame()
        try vbIn0.list(behind) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(roster) { vbP1, vbN1 in
                try library.require("vb_mac_unseen_devices") {
                    vb_mac_unseen_devices(vbP0, vbN0, UInt64(me), vbP1, vbN1, now, $0, $1)
                } read: { r in
                    try r.list { try DeviceBehind(from: &$0) }
                }
            }
        }
    }

    public static func deviceEntry(seen: DeviceSeen) throws -> Entry {
        let vbIn0 = VBFrame()
        try seen.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_device_entry") {
                vb_mac_device_entry(vbP0, vbN0, $0, $1)
            } read: { r in
                try Entry(from: &r)
            }
        }
    }

    public static func unlockedVaultSealEntry(unlocked: UInt64, vault: UInt64, entry: Entry) throws -> Data {
        let vbIn0 = VBFrame()
        try entry.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_seal_entry") {
                vb_mac_unlocked_vault_seal_entry(unlocked, vault, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// Whether there are more.
    public static func unlockedVaultOpenSome(unlocked: UInt64, log: UInt64, most: UInt64) throws -> Bool {
        return try library.require("vb_mac_unlocked_vault_open_some") {
            vb_mac_unlocked_vault_open_some(unlocked, log, most, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    /// SECRET. The log is changed: persist it.
    public static func unlockedVaultReconcile(unlocked: UInt64, vault: UInt64, log: UInt64, now: UInt64) throws -> VaultContents {
        return try library.require("vb_mac_unlocked_vault_reconcile") {
            vb_mac_unlocked_vault_reconcile(unlocked, vault, log, now, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try VaultContents(from: &r)
        }
    }

    public static func unlockedVaultResolve(unlocked: UInt64, vault: UInt64, log: UInt64, record: String, resolution: SaveResolution, now: UInt64) throws -> Data {
        let vbIn1 = VBFrame()
        try resolution.write(to: vbIn1)
        return try vbSlice(record) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_unlocked_vault_resolve") {
                    vb_mac_unlocked_vault_resolve(unlocked, vault, log, vbP0, vbN0, vbP1, vbN1, now, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.restBytes()
                }
            }
        }
    }

    /// On the decoy vault's session. True: the log changed, persist it.
    public static func unlockedVaultMirror(unlocked: UInt64, vault: UInt64, log: UInt64, wanted: [Entry], now: UInt64) throws -> Bool {
        let vbIn0 = VBFrame()
        try vbIn0.list(wanted) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_mirror") {
                vb_mac_unlocked_vault_mirror(unlocked, vault, log, vbP0, vbN0, now, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bool()
            }
        }
    }

    public static func activityBoxSize() throws -> UInt64 {
        return try library.require("vb_mac_activity_box_size") {
            vb_mac_activity_box_size($0, $1)
        } read: { r in
            try r.u64()
        }
    }

    public static func activityMaxShown() throws -> UInt32 {
        return try library.require("vb_mac_activity_max_shown") {
            vb_mac_activity_max_shown($0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func activityEvent(kind: String, site: String, name: String, count: UInt32, at: UInt64) throws -> ActivityEvent {
        return try vbSlice(kind) { vbP0, vbN0 in
            try vbSlice(site) { vbP1, vbN1 in
                try vbSlice(name) { vbP2, vbN2 in
                    try library.require("vb_mac_activity_event") {
                        vb_mac_activity_event(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, UInt64(count), at, $0, $1)
                    } read: { r in
                        try ActivityEvent(from: &r)
                    }
                }
            }
        }
    }

    public static func activityLine(event: ActivityEvent) throws -> String {
        let vbIn0 = VBFrame()
        try event.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_activity_line") {
                vb_mac_activity_line(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func decoyEntry(state: DecoyState) throws -> Entry {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_decoy_entry") {
                vb_mac_decoy_entry(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try Entry(from: &r)
            }
        }
    }

    /// The number of a new `ActivityBox`: end it with `objectEnd`.
    public static func activityBoxNew() throws -> UInt64 {
        return try library.require("vb_mac_activity_box_new") {
            vb_mac_activity_box_new($0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `ActivityBox`: end it with `objectEnd`.
    public static func activityBoxFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_activity_box_from_bytes") {
                vb_mac_activity_box_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func activityBoxToBytes(box: UInt64) throws -> Data {
        return try library.require("vb_mac_activity_box_to_bytes") {
            vb_mac_activity_box_to_bytes(box, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func activityBoxRecord(box: UInt64, vault: UInt64, kind: String, site: String, name: String, found: [ActivityLogin], now: UInt64) throws -> Data {
        let vbIn3 = VBFrame()
        try vbIn3.list(found) { vbX0 in try vbX0.write(to: vbIn3) }
        return try vbSlice(kind) { vbP0, vbN0 in
            try vbSlice(site) { vbP1, vbN1 in
                try vbSlice(name) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_activity_box_record") {
                            vb_mac_activity_box_record(box, vault, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, now, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try r.restBytes()
                        }
                    }
                }
            }
        }
    }

    public static func unlockedVaultOpenActivityBox(unlocked: UInt64, activityBox: UInt64, device: UInt8) throws -> [ActivityEvent] {
        return try library.require("vb_mac_unlocked_vault_open_activity_box") {
            vb_mac_unlocked_vault_open_activity_box(unlocked, activityBox, UInt64(device), $0, $1)
        } read: { r in
            try r.list { try ActivityEvent(from: &$0) }
        }
    }

    public static func unlockedVaultSetActivityDecoy(unlocked: UInt64, activityBox: UInt64, decoy: UInt64, wanted: [Entry]) throws -> Bool {
        let vbIn0 = VBFrame()
        try vbIn0.list(wanted) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_set_activity_decoy") {
                vb_mac_unlocked_vault_set_activity_decoy(unlocked, activityBox, decoy, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bool()
            }
        }
    }

    /// The number of a new `Vault`: end it with `objectEnd`.
    public static func unlockedVaultCreateDecoy(unlocked: UInt64, share: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_unlocked_vault_create_decoy") {
            vb_mac_unlocked_vault_create_decoy(unlocked, share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `UnlockedVault`: end it with `objectEnd`.
    public static func unlockedVaultOpenDecoy(unlocked: UInt64, decoy: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_unlocked_vault_open_decoy") {
            vb_mac_unlocked_vault_open_decoy(unlocked, decoy, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// SECRET.
    public static func unlockedVaultCodePieces(unlocked: UInt64, entries: [Entry], me: UInt8) throws -> [Entry] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_code_pieces") {
                vb_mac_unlocked_vault_code_pieces(unlocked, vbP0, vbN0, UInt64(me), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try Entry(from: &$0) }
            }
        }
    }

    public static func unlockedVaultAddActivity(unlocked: UInt64, vault: UInt64, log: UInt64, device: UInt8, events: [ActivityEvent], now: UInt64) throws -> Bool {
        let vbIn0 = VBFrame()
        try vbIn0.list(events) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_add_activity") {
                vb_mac_unlocked_vault_add_activity(unlocked, vault, log, UInt64(device), vbP0, vbN0, now, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bool()
            }
        }
    }

    /// `log` and `decoy_log` are two objects.
    public static func unlockedVaultKeepDecoyActivity(unlocked: UInt64, vault: UInt64, log: UInt64, decoy: UInt64, decoyLog: UInt64, device: UInt8, wanted: [Entry], now: UInt64) throws -> DecoyActivity {
        let vbIn0 = VBFrame()
        try vbIn0.list(wanted) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_keep_decoy_activity") {
                vb_mac_unlocked_vault_keep_decoy_activity(unlocked, vault, log, decoy, decoyLog, UInt64(device), vbP0, vbN0, now, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try DecoyActivity(from: &r)
            }
        }
    }

    public static func unlockedVaultBackupHeader(unlocked: UInt64, vault: UInt64, share: UInt64, log: UInt64, blobs: [BackupBlob], withFiles: Bool, now: UInt64) throws -> Data {
        let vbIn0 = VBFrame()
        try vbIn0.list(blobs) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_backup_header") {
                vb_mac_unlocked_vault_backup_header(unlocked, vault, share, log, vbP0, vbN0, withFiles ? 1 : 0, now, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// Not in vulti-ffi: decision 81.
    public static func unlockedVaultBackupHeaderWithKeys(unlocked: UInt64, vault: UInt64, share: UInt64, log: UInt64, blobs: [BackupBlob], withFiles: Bool, now: UInt64, boxes: Data) throws -> Data {
        let vbIn0 = VBFrame()
        try vbIn0.list(blobs) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(boxes) { vbP1, vbN1 in
                try library.require("vb_mac_unlocked_vault_backup_header_with_keys") {
                    vb_mac_unlocked_vault_backup_header_with_keys(unlocked, vault, share, log, vbP0, vbN0, withFiles ? 1 : 0, now, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    public static func unlockedVaultOpenBackup(unlocked: UInt64, vault: UInt64, head: Data) throws -> OpenedBackup {
        return try vbSlice(head) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_open_backup") {
                vb_mac_unlocked_vault_open_backup(unlocked, vault, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try OpenedBackup(from: &r)
            }
        }
    }

    public static func qrLink(text: String) throws -> String {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.require("vb_mac_qr_link") {
                vb_mac_qr_link(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func qrWithVault(qr: String, vaultName: String) throws -> String {
        return try vbSlice(qr) { vbP0, vbN0 in
            try vbSlice(vaultName) { vbP1, vbN1 in
                try library.require("vb_mac_qr_with_vault") {
                    vb_mac_qr_with_vault(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.string()
                }
            }
        }
    }

    public static func qrWithTailcat(qr: String, vaultName: String, tailcat: String) throws -> String {
        return try vbSlice(qr) { vbP0, vbN0 in
            try vbSlice(vaultName) { vbP1, vbN1 in
                try vbSlice(tailcat) { vbP2, vbN2 in
                    try library.require("vb_mac_qr_with_tailcat") {
                        vb_mac_qr_with_tailcat(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.string()
                    }
                }
            }
        }
    }

    public static func splitQr(text: String) throws -> ScannedQr {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.require("vb_mac_split_qr") {
                vb_mac_split_qr(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try ScannedQr(from: &r)
            }
        }
    }

    public static func readOffer(qr: String) throws -> OfferInfo {
        return try vbSlice(qr) { vbP0, vbN0 in
            try library.require("vb_mac_read_offer") {
                vb_mac_read_offer(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try OfferInfo(from: &r)
            }
        }
    }

    public static func sealDevicePackage(deviceKey: Data, package: DevicePackage) throws -> Data {
        let vbIn1 = VBFrame()
        try package.write(to: vbIn1)
        return try vbSlice(deviceKey) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_seal_device_package", room: vbN1) {
                    vb_mac_seal_device_package(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The point to give the device's key (`ecdh`).
    public static func openDevicePackageBegin(ownKey: Data, sealed: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_open_device_package_begin") {
                    vb_mac_open_device_package_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// SECRET. `sharedSecret` is what the device's key gave for `openDevicePackageBegin`'s point.
    public static func openDevicePackageFinish(ownKey: Data, sealed: Data, sharedSecret: Data) throws -> DevicePackage {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try vbSlice(sharedSecret) { vbP2, vbN2 in
                    try library.require("vb_mac_open_device_package_finish") {
                        vb_mac_open_device_package_finish(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try DevicePackage(from: &r)
                    }
                }
            }
        }
    }

    public static func sealUnsyncedNote(deviceKey: Data, note: UnsyncedNote) throws -> Data {
        let vbIn1 = VBFrame()
        try note.write(to: vbIn1)
        return try vbSlice(deviceKey) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_seal_unsynced_note") {
                    vb_mac_seal_unsynced_note(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The point to give the device's key (`ecdh`).
    public static func openUnsyncedNoteBegin(ownKey: Data, sealed: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_open_unsynced_note_begin") {
                    vb_mac_open_unsynced_note_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// `sharedSecret` is what the device's key gave for `openUnsyncedNoteBegin`'s point.
    public static func openUnsyncedNoteFinish(ownKey: Data, sealed: Data, sharedSecret: Data) throws -> UnsyncedNote {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try vbSlice(sharedSecret) { vbP2, vbN2 in
                    try library.require("vb_mac_open_unsynced_note_finish") {
                        vb_mac_open_unsynced_note_finish(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try UnsyncedNote(from: &r)
                    }
                }
            }
        }
    }

    /// SECRET.
    public static func newPqIdentitySeed() throws -> Data {
        return try library.require("vb_mac_new_pq_identity_seed") {
            vb_mac_new_pq_identity_seed($0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// With the provider's `publicKey`, then its `pqSeed`.
    public static func ownIdentity(publicKey: Data, pqSeed: Data) throws -> Data {
        return try vbSlice(publicKey) { vbP0, vbN0 in
            try vbSlice(pqSeed) { vbP1, vbN1 in
                try library.require("vb_mac_own_identity") {
                    vb_mac_own_identity(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// With the provider's `publicKey`. The number of a new `SessionInitiator`: end it with
    /// `objectEnd`.
    public static func sessionInitiatorNew(purpose: SessionPurpose, publicKey: Data) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try purpose.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(publicKey) { vbP1, vbN1 in
                try library.require("vb_mac_session_initiator_new") {
                    vb_mac_session_initiator_new(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// SECRET.
    public static func sessionInitiatorQr(initiator: UInt64) throws -> String {
        return try library.require("vb_mac_session_initiator_qr") {
            vb_mac_session_initiator_qr(initiator, $0, $1)
        } read: { r in
            try r.string()
        }
    }

    /// Checks the response. The number of a new `finishing`: end it with `objectEnd` after
    /// `sessionInitiatorFinishEnd`, or when anything fails. Next the provider's `pqSeed`.
    public static func sessionInitiatorFinishBegin(initiator: UInt64, response: Data, allowedPeers: [Data]?) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try vbIn1.optional(allowedPeers) { vbX0 in try vbIn1.list(vbX0) { vbX1 in try vbIn1.bytes(vbX1) } }
        return try vbSlice(response) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_session_initiator_finish_begin") {
                    vb_mac_session_initiator_finish_begin(initiator, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// With the provider's `pqSeed`: the message for its `sign`.
    public static func sessionInitiatorFinishSign(finishing: UInt64, pqSeed: Data) throws -> Data {
        return try vbSlice(pqSeed) { vbP0, vbN0 in
            try library.require("vb_mac_session_initiator_finish_sign") {
                vb_mac_session_initiator_finish_sign(finishing, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// With the provider's signature (DER).
    public static func sessionInitiatorFinishEnd(finishing: UInt64, signature: Data) throws -> InitiatorResult {
        return try vbSlice(signature) { vbP0, vbN0 in
            try library.require("vb_mac_session_initiator_finish_end") {
                vb_mac_session_initiator_finish_end(finishing, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try InitiatorResult(from: &r)
            }
        }
    }

    /// Checks the QR and the pins. The number of a new `answering`: end it with `objectEnd` after
    /// `sessionResponderNewEnd`, or when anything fails. Next the provider's `publicKey`, then
    /// its `pqSeed`.
    public static func sessionResponderNewBegin(qr: String, allowedPeers: [Data]?) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try vbIn1.optional(allowedPeers) { vbX0 in try vbIn1.list(vbX0) { vbX1 in try vbIn1.bytes(vbX1) } }
        return try vbSlice(qr) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_session_responder_new_begin") {
                    vb_mac_session_responder_new_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// With the provider's `publicKey` and `pqSeed`: the message for its `sign`.
    public static func sessionResponderNewSign(answering: UInt64, publicKey: Data, pqSeed: Data) throws -> Data {
        return try vbSlice(publicKey) { vbP0, vbN0 in
            try vbSlice(pqSeed) { vbP1, vbN1 in
                try library.require("vb_mac_session_responder_new_sign") {
                    vb_mac_session_responder_new_sign(answering, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// With the provider's signature (DER). The number of a new `SessionResponder`: end it with
    /// `objectEnd`.
    public static func sessionResponderNewEnd(answering: UInt64, signature: Data) throws -> UInt64 {
        return try vbSlice(signature) { vbP0, vbN0 in
            try library.require("vb_mac_session_responder_new_end") {
                vb_mac_session_responder_new_end(answering, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func sessionResponderResponse(responder: UInt64) throws -> Data {
        return try library.require("vb_mac_session_responder_response") {
            vb_mac_session_responder_response(responder, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// The number of a new `SecureSession`: end it with `objectEnd`.
    public static func sessionResponderComplete(responder: UInt64, finishMessage: Data) throws -> UInt64 {
        return try vbSlice(finishMessage) { vbP0, vbN0 in
            try library.require("vb_mac_session_responder_complete") {
                vb_mac_session_responder_complete(responder, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func secureSessionPeerIdentity(session: UInt64) throws -> Data {
        return try library.require("vb_mac_secure_session_peer_identity") {
            vb_mac_secure_session_peer_identity(session, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func secureSessionSeal(session: UInt64, plaintext: Data) throws -> Data {
        return try vbSlice(plaintext) { vbP0, vbN0 in
            try library.require("vb_mac_secure_session_seal", room: vbN0) {
                vb_mac_secure_session_seal(session, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// SECRET.
    public static func secureSessionOpen(session: UInt64, ciphertext: Data) throws -> Data {
        return try vbSlice(ciphertext) { vbP0, vbN0 in
            try library.require("vb_mac_secure_session_open", room: vbN0) {
                vb_mac_secure_session_open(session, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    public static func sharedEntry(state: SharedState) throws -> Entry {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_shared_entry") {
                vb_mac_shared_entry(vbP0, vbN0, $0, $1)
            } read: { r in
                try Entry(from: &r)
            }
        }
    }

    public static func shareStatusEntry(status: ShareStatus) throws -> Entry {
        let vbIn0 = VBFrame()
        try status.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_share_status_entry") {
                vb_mac_share_status_entry(vbP0, vbN0, $0, $1)
            } read: { r in
                try Entry(from: &r)
            }
        }
    }

    public static func memberShare(state: SharedState, memberId: String) throws -> SharedState {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(memberId) { vbP1, vbN1 in
                try library.require("vb_mac_member_share") {
                    vb_mac_member_share(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try SharedState(from: &r)
                }
            }
        }
    }

    public static func shareOwnChoice(state: SharedState, memberId: String, on: Bool) throws -> SharedState {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(memberId) { vbP1, vbN1 in
                try library.require("vb_mac_share_own_choice") {
                    vb_mac_share_own_choice(vbP0, vbN0, vbP1, vbN1, on ? 1 : 0, $0, $1)
                } read: { r in
                    try SharedState(from: &r)
                }
            }
        }
    }

    public static func setMemberShare(state: SharedState, memberId: String, share: SharedState) throws -> SharedState {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn2 = VBFrame()
        try share.write(to: vbIn2)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(memberId) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_set_member_share") {
                        vb_mac_set_member_share(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try SharedState(from: &r)
                    }
                }
            }
        }
    }

    public static func shareMemberSaves(state: SharedState, memberId: String, accepted: [String]) throws -> SharedState {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn2 = VBFrame()
        try vbIn2.list(accepted) { vbX0 in try vbIn2.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(memberId) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_share_member_saves") {
                        vb_mac_share_member_saves(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try SharedState(from: &r)
                    }
                }
            }
        }
    }

    public static func shareKinds() throws -> [ShareKind] {
        return try library.require("vb_mac_share_kinds") {
            vb_mac_share_kinds($0, $1)
        } read: { r in
            try r.list { try ShareKind(from: &$0) }
        }
    }

    public static func shareableKinds(entries: [Entry]) throws -> [String: String] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_shareable_kinds") {
                vb_mac_shareable_kinds(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.map({ try $0.string() }, { try $0.string() })
            }
        }
    }

    /// SECRET.
    public static func sharedLogins(state: SharedState, entries: [Entry]) throws -> [Entry] {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_shared_logins", room: vbN1) {
                    vb_mac_shared_logins(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try Entry(from: &$0) }
                }
            }
        }
    }

    public static func sharedBlobs(state: SharedState, entries: [Entry]) throws -> [String] {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_shared_blobs") {
                    vb_mac_shared_blobs(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try $0.string() }
                }
            }
        }
    }

    public static func sharedIds(state: SharedState, entries: [Entry]) throws -> [String] {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_shared_ids") {
                    vb_mac_shared_ids(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try $0.string() }
                }
            }
        }
    }

    public static func sharedDigest(state: SharedState, entries: [Entry]) throws -> String {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_shared_digest") {
                    vb_mac_shared_digest(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    /// SECRET.
    public static func memberLogins(state: SharedState, entries: [Entry], memberId: String, now: UInt64, ranges: [String: String]) throws -> MemberLogins {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        let vbIn3 = VBFrame()
        try vbIn3.map(ranges) { vbK0, vbX0 in try vbIn3.string(vbK0); try vbIn3.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(memberId) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_member_logins") {
                            vb_mac_member_logins(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, now, vbP3, vbN3, $0, $1)
                        } read: { r in
                            try MemberLogins(from: &r)
                        }
                    }
                }
            }
        }
    }

    /// SECRET. nil: it cannot be granted.
    public static func grantItem(entry: Entry) throws -> GrantLogin? {
        let vbIn0 = VBFrame()
        try entry.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.call("vb_mac_grant_item") {
                vb_mac_grant_item(vbP0, vbN0, $0, $1)
            } read: { r in
                try GrantLogin(from: &r)
            }
        }
    }

    /// SECRET.
    public static func runningGrants(state: SharedState, entries: [Entry], memberId: String, now: UInt64) throws -> [LoginGrant] {
        let vbIn0 = VBFrame()
        try state.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(memberId) { vbP2, vbN2 in
                    try library.require("vb_mac_running_grants") {
                        vb_mac_running_grants(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, now, $0, $1)
                    } read: { r in
                        try r.list { try LoginGrant(from: &$0) }
                    }
                }
            }
        }
    }

    public static func sealLoginGrant(memberKey: Data, grant: LoginGrant) throws -> Data {
        let vbIn1 = VBFrame()
        try grant.write(to: vbIn1)
        return try vbSlice(memberKey) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_seal_login_grant") {
                    vb_mac_seal_login_grant(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    public static func sealSharePackage(memberKey: Data, package: SharePackage) throws -> Data {
        let vbIn1 = VBFrame()
        try package.write(to: vbIn1)
        return try vbSlice(memberKey) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_seal_share_package", room: vbN1) {
                    vb_mac_seal_share_package(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// The point to give the device's key (X9.63).
    public static func openSharePackageBegin(ownKey: Data, sealed: Data) throws -> Data {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_open_share_package_begin") {
                    vb_mac_open_share_package_begin(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    /// SECRET. `sharedSecret` is what the device's key gave for `openSharePackageBegin`'s point.
    public static func openSharePackageFinish(ownKey: Data, sealed: Data, sharedSecret: Data) throws -> SharePackage {
        return try vbSlice(ownKey) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try vbSlice(sharedSecret) { vbP2, vbN2 in
                    try library.require("vb_mac_open_share_package_finish") {
                        vb_mac_open_share_package_finish(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try SharePackage(from: &r)
                    }
                }
            }
        }
    }

    public static func acceptedEntryId(sealed: Data) throws -> String {
        return try vbSlice(sealed) { vbP0, vbN0 in
            try library.require("vb_mac_accepted_entry_id") {
                vb_mac_accepted_entry_id(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func acceptedSaveId(entry: Entry, sealed: Data) throws -> String {
        let vbIn0 = VBFrame()
        try entry.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_accepted_save_id") {
                    vb_mac_accepted_save_id(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    public static func unlockedVaultAcceptedIdOf(unlocked: UInt64, sealed: Data) throws -> String {
        return try vbSlice(sealed) { vbP0, vbN0 in
            try library.require("vb_mac_unlocked_vault_accepted_id_of") {
                vb_mac_unlocked_vault_accepted_id_of(unlocked, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func unlockedVaultMemberSaveAllowed(unlocked: UInt64, sealed: Data, entries: [Entry], shared: SharedState) throws -> Bool {
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        let vbIn2 = VBFrame()
        try shared.write(to: vbIn2)
        return try vbSlice(sealed) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_unlocked_vault_member_save_allowed") {
                        vb_mac_unlocked_vault_member_save_allowed(unlocked, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try r.bool()
                    }
                }
            }
        }
    }

    /// SECRET.
    public static func quickFindInEntriesRanked(entries: [Entry], recent: [String], query: String) throws -> [FoundLogin] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(recent) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(query) { vbP2, vbN2 in
                    try library.require("vb_mac_quick_find_in_entries_ranked") {
                        vb_mac_quick_find_in_entries_ranked(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.list { try FoundLogin(from: &$0) }
                    }
                }
            }
        }
    }

    /// How many points a rebuild with an empty memo asks for, without a rebuild.
    public static func quickKeyOperations(entries: [Entry]) throws -> UInt32 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_quick_key_operations") {
                vb_mac_quick_key_operations(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.u32()
            }
        }
    }

    public static func changedSince(entries: [Entry], seen: UInt64, mine: [String]) throws -> UInt32 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(mine) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_changed_since") {
                    vb_mac_changed_since(vbP0, vbN0, seen, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.u32()
                }
            }
        }
    }

    /// The number of a new `QuickStore`: end it with `objectEnd`.
    public static func quickStoreNew() throws -> UInt64 {
        return try library.require("vb_mac_quick_store_new") {
            vb_mac_quick_store_new($0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `QuickStore`: end it with `objectEnd`.
    public static func quickStoreFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_from_bytes") {
                vb_mac_quick_store_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func quickStoreToBytes(store: UInt64) throws -> Data {
        return try library.require("vb_mac_quick_store_to_bytes") {
            vb_mac_quick_store_to_bytes(store, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// The points (X9.63) to ask the device's key for: one.
    public static func quickStoreGetBegin(host: String) throws -> [Data] {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_get_begin") {
                vb_mac_quick_store_get_begin(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// SECRET.
    public static func quickStoreGetFinish(store: UInt64, host: String, key: KeyAnswers) throws -> [Credential] {
        let vbIn1 = VBFrame()
        try key.write(to: vbIn1)
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_quick_store_get_finish") {
                    vb_mac_quick_store_get_finish(store, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.list { try Credential(from: &$0) }
                }
            }
        }
    }

    /// The code here of the login a member asks for. The points: `quick_store_get_begin`'s.
    /// SECRET.
    public static func quickStoreCodeFinish(store: UInt64, host: String, username: String, key: KeyAnswers) throws -> Totp? {
        let vbIn2 = VBFrame()
        try key.write(to: vbIn2)
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(username) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_quick_store_code_finish") {
                        vb_mac_quick_store_code_finish(store, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.optional { try Totp(from: &$0) }
                    }
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: one.
    public static func quickStoreFindBegin(query: String) throws -> [Data] {
        return try vbSlice(query) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_find_begin") {
                vb_mac_quick_store_find_begin(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// SECRET.
    public static func quickStoreFindFinish(store: UInt64, query: String, key: KeyAnswers) throws -> [FoundLogin] {
        let vbIn1 = VBFrame()
        try key.write(to: vbIn1)
        return try vbSlice(query) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_quick_store_find_finish") {
                    vb_mac_quick_store_find_finish(store, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.list { try FoundLogin(from: &$0) }
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: one, or none for an empty query.
    public static func quickStoreFindWithFilesBegin(query: String) throws -> [Data] {
        return try vbSlice(query) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_find_with_files_begin") {
                vb_mac_quick_store_find_with_files_begin(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// SECRET.
    public static func quickStoreFindWithFilesFinish(store: UInt64, query: String, key: KeyAnswers) throws -> [FoundLogin] {
        let vbIn1 = VBFrame()
        try key.write(to: vbIn1)
        return try vbSlice(query) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_quick_store_find_with_files_finish") {
                    vb_mac_quick_store_find_with_files_finish(store, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.list { try FoundLogin(from: &$0) }
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: one.
    public static func quickStorePasskeysBegin(rpId: String) throws -> [Data] {
        return try vbSlice(rpId) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_passkeys_begin") {
                vb_mac_quick_store_passkeys_begin(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// SECRET.
    public static func quickStorePasskeysFinish(store: UInt64, rpId: String, allow: [Data], key: KeyAnswers) throws -> [Passkey] {
        let vbIn1 = VBFrame()
        try vbIn1.list(allow) { vbX0 in try vbIn1.bytes(vbX0) }
        let vbIn2 = VBFrame()
        try key.write(to: vbIn2)
        return try vbSlice(rpId) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_quick_store_passkeys_finish") {
                        vb_mac_quick_store_passkeys_finish(store, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.list { try Passkey(from: &$0) }
                    }
                }
            }
        }
    }

    /// The number of a new save: end it with `objectEnd`. The store is not changed yet.
    public static func quickStoreUpsertBegin(store: UInt64, host: String, credential: Credential) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try credential.write(to: vbIn1)
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_quick_store_upsert_begin") {
                    vb_mac_quick_store_upsert_begin(store, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// The number of a new save: end it with `objectEnd`. The store is not changed yet.
    public static func quickStoreUpsertEditBegin(store: UInt64, host: String, wasUsername: String, credential: Credential) throws -> UInt64 {
        let vbIn2 = VBFrame()
        try credential.write(to: vbIn2)
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(wasUsername) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_quick_store_upsert_edit_begin") {
                        vb_mac_quick_store_upsert_edit_begin(store, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.u64()
                    }
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: two that are the same, or one.
    public static func quickSavePoints(save: UInt64) throws -> [Data] {
        return try library.require("vb_mac_quick_save_points") {
            vb_mac_quick_save_points(save, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.list { try $0.bytes() }
        }
    }

    /// Changes the store. Once for each save. Throws also after it has changed the store, when
    /// the key refused the second time.
    public static func quickSaveFinish(save: UInt64, key: KeyAnswers) throws -> Bool {
        let vbIn0 = VBFrame()
        try key.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_quick_save_finish") {
                vb_mac_quick_save_finish(save, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bool()
            }
        }
    }

    /// The number of a new rebuild: end it with `objectEnd`.
    public static func quickStoreRebuildBegin(entries: [Entry], decoys: UInt32) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_rebuild_begin") {
                vb_mac_quick_store_rebuild_begin(vbP0, vbN0, UInt64(decoys), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// The number of a new rebuild: end it with `objectEnd`.
    public static func quickStoreRebuildWithBegin(memo: UInt64, entries: [Entry], decoys: UInt32) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_quick_store_rebuild_with_begin") {
                vb_mac_quick_store_rebuild_with_begin(memo, vbP0, vbN0, UInt64(decoys), $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// The number of a new rebuild: end it with `objectEnd`.
    public static func quickStoreRebuildRankedBegin(memo: UInt64, entries: [Entry], recent: [String], decoys: UInt32) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(recent) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_quick_store_rebuild_ranked_begin") {
                    vb_mac_quick_store_rebuild_ranked_begin(memo, vbP0, vbN0, vbP1, vbN1, UInt64(decoys), $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: one for each site the memo has no answer
    /// for.
    public static func quickRebuildPoints(rebuild: UInt64) throws -> [Data] {
        return try library.require("vb_mac_quick_rebuild_points") {
            vb_mac_quick_rebuild_points(rebuild, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.list { try $0.bytes() }
        }
    }

    /// The number of a new `QuickStore`: end it with `objectEnd`. Once for each rebuild. The memo
    /// has the key's answers after it, also when it throws.
    public static func quickRebuildFinish(rebuild: UInt64, key: KeyAnswers) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try key.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_quick_rebuild_finish") {
                vb_mac_quick_rebuild_finish(rebuild, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// The number of a new `QuickKeyMemo`: end it with `objectEnd`.
    public static func quickKeyMemoNew() throws -> UInt64 {
        return try library.require("vb_mac_quick_key_memo_new") {
            vb_mac_quick_key_memo_new($0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.u64()
        }
    }

    /// The number of a new `QuickKeyMemo`: end it with `objectEnd`.
    public static func quickKeyMemoOpen(unlocked: UInt64, devicePublic: Data, sealed: Data) throws -> UInt64 {
        return try vbSlice(devicePublic) { vbP0, vbN0 in
            try vbSlice(sealed) { vbP1, vbN1 in
                try library.require("vb_mac_quick_key_memo_open") {
                    vb_mac_quick_key_memo_open(unlocked, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    public static func quickKeyMemoSeal(memo: UInt64, unlocked: UInt64, devicePublic: Data) throws -> Data {
        return try vbSlice(devicePublic) { vbP0, vbN0 in
            try library.require("vb_mac_quick_key_memo_seal") {
                vb_mac_quick_key_memo_seal(memo, unlocked, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func quickKeyMemoClear(memo: UInt64) throws -> Bool {
        return try library.require("vb_mac_quick_key_memo_clear") {
            vb_mac_quick_key_memo_clear(memo, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func quickKeyMemoCount(memo: UInt64) throws -> UInt64 {
        return try library.require("vb_mac_quick_key_memo_count") {
            vb_mac_quick_key_memo_count(memo, $0, $1)
        } read: { r in
            try r.u64()
        }
    }

    /// SECRET.
    public static func passkeyCreate(rpId: String, userHandle: Data, userName: String, userDisplayName: String, now: UInt64) throws -> Passkey {
        return try vbSlice(rpId) { vbP0, vbN0 in
            try vbSlice(userHandle) { vbP1, vbN1 in
                try vbSlice(userName) { vbP2, vbN2 in
                    try vbSlice(userDisplayName) { vbP3, vbN3 in
                        try library.require("vb_mac_passkey_create") {
                            vb_mac_passkey_create(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, now, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try Passkey(from: &r)
                        }
                    }
                }
            }
        }
    }

    public static func passkeyRegister(passkey: Passkey, clientDataHash: Data) throws -> PasskeyRegistration {
        let vbIn0 = VBFrame()
        try passkey.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(clientDataHash) { vbP1, vbN1 in
                try library.require("vb_mac_passkey_register") {
                    vb_mac_passkey_register(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try PasskeyRegistration(from: &r)
                }
            }
        }
    }

    public static func passkeyAssert(passkey: Passkey, clientDataHash: Data) throws -> PasskeyAssertion {
        let vbIn0 = VBFrame()
        try passkey.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(clientDataHash) { vbP1, vbN1 in
                try library.require("vb_mac_passkey_assert") {
                    vb_mac_passkey_assert(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try PasskeyAssertion(from: &r)
                }
            }
        }
    }

    public static func passkeyFolds(entries: [Entry]) throws -> [PasskeyFold] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_passkey_folds") {
                vb_mac_passkey_folds(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try PasskeyFold(from: &$0) }
            }
        }
    }

    public static func passkeyIdentities(entries: [Entry]) throws -> [PasskeyIdentity] {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_passkey_identities") {
                vb_mac_passkey_identities(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try PasskeyIdentity(from: &$0) }
            }
        }
    }

    public static func normalizeVaultName(name: String) throws -> String {
        return try vbSlice(name) { vbP0, vbN0 in
            try library.require("vb_mac_normalize_vault_name") {
                vb_mac_normalize_vault_name(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.string()
            }
        }
    }

    public static func decoyVaultSlot() throws -> DecoySlot {
        return try library.require("vb_mac_decoy_vault_slot") {
            vb_mac_decoy_vault_slot($0, $1)
        } read: { r in
            try DecoySlot(from: &r)
        }
    }

    /// The points (X9.63) to ask the device's key for: one.
    public static func vaultSlotDeriveBegin(name: String) throws -> [Data] {
        return try vbSlice(name) { vbP0, vbN0 in
            try library.require("vb_mac_vault_slot_derive_begin") {
                vb_mac_vault_slot_derive_begin(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try $0.bytes() }
            }
        }
    }

    /// The number of a new `VaultSlot`: end it with `objectEnd`.
    public static func vaultSlotDeriveFinish(name: String, key: KeyAnswers) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try key.write(to: vbIn1)
        return try vbSlice(name) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_vault_slot_derive_finish") {
                    vb_mac_vault_slot_derive_finish(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// The points (X9.63) to ask the device's key for: one.
    public static func vaultSlotDecoyBegin() throws -> [Data] {
        return try library.require("vb_mac_vault_slot_decoy_begin") {
            vb_mac_vault_slot_decoy_begin($0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.list { try $0.bytes() }
        }
    }

    /// The number of a new `VaultSlot`: end it with `objectEnd`.
    public static func vaultSlotDecoyFinish(key: KeyAnswers) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try key.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_vault_slot_decoy_finish") {
                vb_mac_vault_slot_decoy_finish(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func vaultSlotTag(slot: UInt64) throws -> String {
        return try library.require("vb_mac_vault_slot_tag") {
            vb_mac_vault_slot_tag(slot, $0, $1)
        } read: { r in
            try r.string()
        }
    }

    public static func vaultSlotSeal(slot: UInt64, plaintext: Data) throws -> Data {
        return try vbSlice(plaintext) { vbP0, vbN0 in
            try library.require("vb_mac_vault_slot_seal", room: vbN0) {
                vb_mac_vault_slot_seal(slot, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// `vaultSlotSeal` of `before`, `log` in base64 and `after` put together: a slot's JSON up to
    /// its log and from it on.
    public static func vaultSlotSealLog(slot: UInt64, before: Data, log: Data, after: Data) throws -> Data {
        return try vbSlice(before) { vbP0, vbN0 in
            try vbSlice(log) { vbP1, vbN1 in
                try vbSlice(after) { vbP2, vbN2 in
                    try library.require("vb_mac_vault_slot_seal_log", room: vbN1) {
                        vb_mac_vault_slot_seal_log(slot, vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        let tag = try r.u8()
                        if tag != 0 {
                            let error = try MacError(tag: tag, from: &r)
                            try r.finish()
                            throw error
                        }
                        return try r.bytes()
                    }
                }
            }
        }
    }

    /// SECRET.
    public static func vaultSlotOpen(slot: UInt64, blob: Data) throws -> Data {
        return try vbSlice(blob) { vbP0, vbN0 in
            try library.require("vb_mac_vault_slot_open", room: vbN0) {
                vb_mac_vault_slot_open(slot, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }

    /// The number of a new `EntryIndex` of the state `VaultContents.list` numbers; nil once that
    /// vault is locked or has changed twice since.
    public static func entryIndex(list: UInt64, words: [String: String]) throws -> UInt64? {
        let vbIn0 = VBFrame()
        try vbIn0.map(words) { vbK0, vbX0 in try vbIn0.string(vbK0); try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.call("vb_mac_entry_index") {
                vb_mac_entry_index(list, vbP0, vbN0, $0, $1)
            } read: { r in
                guard try r.u8() == 0 else { throw VBMalformed() }
                return try r.u64()
            }
        }
    }

    /// SECRET in `entries`. The number of a new `EntryIndex` of entries that are no open vault's.
    public static func entryIndexNew(entries: [Entry], words: [String: String]) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(entries) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.map(words) { vbK0, vbX0 in try vbIn1.string(vbK0); try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_entry_index_new") {
                    vb_mac_entry_index_new(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    guard try r.u8() == 0 else { throw VBMalformed() }
                    return try r.u64()
                }
            }
        }
    }

    public static func entryIndexCount(index: UInt64) throws -> UInt32 {
        return try library.require("vb_mac_entry_index_count") {
            vb_mac_entry_index_count(index, $0, $1)
        } read: { r in
            try r.u32()
        }
    }

    /// The number of a new `IndexPick`: the entries with these ids.
    public static func entryIndexPick(index: UInt64, ids: [String]) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(ids) { vbX0 in try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_pick") {
                vb_mac_entry_index_pick(index, vbP0, vbN0, $0, $1)
            } read: { r in
                guard try r.u8() == 0 else { throw VBMalformed() }
                return try r.u64()
            }
        }
    }

    public static func entryIndexPasskeys(index: UInt64) throws -> [IndexPasskey] {
        return try library.require("vb_mac_entry_index_passkeys") {
            vb_mac_entry_index_passkeys(index, $0, $1)
        } read: { r in
            try r.list { try IndexPasskey(from: &$0) }
        }
    }

    public static func entryIndexView(index: UInt64, ask: IndexAsk, only: UInt64) throws -> IndexView {
        let vbIn0 = VBFrame()
        try ask.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_view") {
                vb_mac_entry_index_view(index, vbP0, vbN0, only, $0, $1)
            } read: { r in
                try IndexView(from: &r)
            }
        }
    }

    public static func entryIndexFactors(index: UInt64, only: UInt64) throws -> [IndexFactorChoice] {
        return try library.require("vb_mac_entry_index_factors") {
            vb_mac_entry_index_factors(index, only, $0, $1)
        } read: { r in
            try r.list { try IndexFactorChoice(from: &$0) }
        }
    }

    public static func entryIndexSite(index: UInt64, host: String, used: [String: UInt64]) throws -> Data {
        let vbIn1 = VBFrame()
        try vbIn1.map(used) { vbK0, vbX0 in try vbIn1.string(vbK0); vbIn1.u64(vbX0) }
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_entry_index_site") {
                    vb_mac_entry_index_site(index, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.bytes()
                }
            }
        }
    }

    public static func entryIndexFolders(index: UInt64, extra: [String]) throws -> [String] {
        let vbIn0 = VBFrame()
        try vbIn0.list(extra) { vbX0 in try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_folders") {
                vb_mac_entry_index_folders(index, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try $0.string() }
            }
        }
    }

    public static func entryIndexFilesIn(index: UInt64, folder: String) throws -> Data {
        return try vbSlice(folder) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_files_in") {
                vb_mac_entry_index_files_in(index, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func entryIndexCountIn(index: UInt64, folder: String) throws -> UInt32 {
        return try vbSlice(folder) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_count_in") {
                vb_mac_entry_index_count_in(index, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.u32()
            }
        }
    }

    public static func entryIndexFilesFound(index: UInt64, query: String) throws -> Data {
        return try vbSlice(query) { vbP0, vbN0 in
            try library.require("vb_mac_entry_index_files_found") {
                vb_mac_entry_index_files_found(index, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bytes()
            }
        }
    }

    public static func entryIndexMoved(index: UInt64, from: String, to: String) throws -> [IndexMove] {
        return try vbSlice(from) { vbP0, vbN0 in
            try vbSlice(to) { vbP1, vbN1 in
                try library.require("vb_mac_entry_index_moved") {
                    vb_mac_entry_index_moved(index, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try IndexMove(from: &$0) }
                }
            }
        }
    }

    public static func loginLabels() throws -> [String] {
        return try library.require("vb_mac_login_labels") {
            vb_mac_login_labels($0, $1)
        } read: { r in
            try r.list { try $0.string() }
        }
    }

    public static func loginLabelName(label: String) throws -> String {
        return try vbSlice(label) { vbP0, vbN0 in
            try library.require("vb_mac_login_label_name") {
                vb_mac_login_label_name(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func cleanLabel(text: String) throws -> String? {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.call("vb_mac_clean_label") {
                vb_mac_clean_label(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func labelMenu(inUse: [String]) throws -> [String] {
        let vbIn0 = VBFrame()
        try vbIn0.list(inUse) { vbX0 in try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_label_menu") {
                vb_mac_label_menu(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try $0.string() }
            }
        }
    }

    public static func secondFactorMethods() throws -> [String] {
        return try library.require("vb_mac_second_factor_methods") {
            vb_mac_second_factor_methods($0, $1)
        } read: { r in
            try r.list { try $0.string() }
        }
    }

    public static func secondFactorLabel(method: String) throws -> String {
        return try vbSlice(method) { vbP0, vbN0 in
            try library.require("vb_mac_second_factor_label") {
                vb_mac_second_factor_label(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func cleanAltHosts(host: String, alt: [String]) throws -> [String] {
        let vbIn1 = VBFrame()
        try vbIn1.list(alt) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_clean_alt_hosts") {
                    vb_mac_clean_alt_hosts(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try $0.string() }
                }
            }
        }
    }

    public static func withNoteLine(notes: String, line: String) throws -> String {
        return try vbSlice(notes) { vbP0, vbN0 in
            try vbSlice(line) { vbP1, vbN1 in
                try library.require("vb_mac_with_note_line") {
                    vb_mac_with_note_line(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    public static func withPasswordHistory(previous: Entry, edited: Entry, now: UInt64) throws -> Entry {
        let vbIn0 = VBFrame()
        try previous.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try edited.write(to: vbIn1)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_with_password_history") {
                    vb_mac_with_password_history(vbP0, vbN0, vbP1, vbN1, now, $0, $1)
                } read: { r in
                    try Entry(from: &r)
                }
            }
        }
    }

    /// Of a waiting save: its password, `keepsPassword`, `savedAt`. Of the login: its password
    /// and history.
    public static func pendingPassword(saved: String, keepsPassword: Bool, savedAt: UInt64, current: String, history: [PastPassword]) throws -> PendingPassword {
        let vbIn2 = VBFrame()
        try vbIn2.list(history) { vbX0 in try vbX0.write(to: vbIn2) }
        return try vbSlice(saved) { vbP0, vbN0 in
            try vbSlice(current) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try library.require("vb_mac_pending_password") {
                        vb_mac_pending_password(vbP0, vbN0, keepsPassword ? 1 : 0, savedAt, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try PendingPassword(from: &r)
                    }
                }
            }
        }
    }

    public static func usesEntry(device: UInt8, usage: [UsageRecord], own: [RecentUse], at: UInt64) throws -> Entry? {
        let vbIn0 = VBFrame()
        try vbIn0.list(usage) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(own) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.call("vb_mac_uses_entry") {
                    vb_mac_uses_entry(UInt64(device), vbP0, vbN0, vbP1, vbN1, at, $0, $1)
                } read: { r in
                    try Entry(from: &r)
                }
            }
        }
    }

    public static func entryUsage(usage: [UsageRecord], id: String, now: UInt64) throws -> EntryUsage {
        let vbIn0 = VBFrame()
        try vbIn0.list(usage) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(id) { vbP1, vbN1 in
                try library.require("vb_mac_entry_usage") {
                    vb_mac_entry_usage(vbP0, vbN0, vbP1, vbN1, now, $0, $1)
                } read: { r in
                    try EntryUsage(from: &r)
                }
            }
        }
    }

    public static func usageLine(total: UInt32, byDevice: [DeviceUses], names: [DeviceName]) throws -> String? {
        let vbIn0 = VBFrame()
        try vbIn0.list(byDevice) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(names) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.call("vb_mac_usage_line") {
                    vb_mac_usage_line(UInt64(total), vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    public static func recentEntry(device: UInt8, uses: [RecentUse], at: UInt64) throws -> Entry {
        let vbIn0 = VBFrame()
        try vbIn0.list(uses) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_recent_entry") {
                vb_mac_recent_entry(UInt64(device), vbP0, vbN0, at, $0, $1)
            } read: { r in
                try Entry(from: &r)
            }
        }
    }

    public static func itemKinds() throws -> [ItemKind] {
        return try library.require("vb_mac_item_kinds") {
            vb_mac_item_kinds($0, $1)
        } read: { r in
            try r.list { try ItemKind(from: &$0) }
        }
    }

    public static func itemTitle(item: Item) throws -> String {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_item_title") {
                vb_mac_item_title(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func itemPhotoLabel(item: Item) throws -> String {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_item_photo_label") {
                vb_mac_item_photo_label(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func itemSearchText(item: Item) throws -> String {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_item_search_text") {
                vb_mac_item_search_text(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func itemPhotos(item: Item) throws -> [String] {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_item_photos") {
                vb_mac_item_photos(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try $0.string() }
            }
        }
    }

    public static func itemWithPhotos(item: Item, ids: [String]) throws -> Item {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        let vbIn1 = VBFrame()
        try vbIn1.list(ids) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_item_with_photos") {
                    vb_mac_item_with_photos(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try Item(from: &r)
                }
            }
        }
    }

    /// Holds the network's password.
    public static func wifiQr(item: Item) throws -> String? {
        let vbIn0 = VBFrame()
        try item.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.call("vb_mac_wifi_qr") {
                vb_mac_wifi_qr(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func wifiFromQr(text: String) throws -> Item? {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.call("vb_mac_wifi_from_qr") {
                vb_mac_wifi_from_qr(vbP0, vbN0, $0, $1)
            } read: { r in
                try Item(from: &r)
            }
        }
    }

    /// - Parameter now: Unix seconds by the device's clock, 0 before 1970: the Rust reads the clock itself.
    public static func idFromText(lines: [String], now: UInt64) throws -> Item? {
        let vbIn0 = VBFrame()
        try vbIn0.list(lines) { vbX0 in try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.call("vb_mac_id_from_text") {
                vb_mac_id_from_text(vbP0, vbN0, now, $0, $1)
            } read: { r in
                try Item(from: &r)
            }
        }
    }

    public static func idFromBarcode(text: String) throws -> Item? {
        return try vbSlice(text) { vbP0, vbN0 in
            try library.call("vb_mac_id_from_barcode") {
                vb_mac_id_from_barcode(vbP0, vbN0, $0, $1)
            } read: { r in
                try Item(from: &r)
            }
        }
    }

    public static func idFromPrintedText(front: [String], back: [String]) throws -> Item? {
        let vbIn0 = VBFrame()
        try vbIn0.list(front) { vbX0 in try vbIn0.string(vbX0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(back) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.call("vb_mac_id_from_printed_text") {
                    vb_mac_id_from_printed_text(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try Item(from: &r)
                }
            }
        }
    }

    public static func emergencyGalleryCount() throws -> UInt32 {
        return try library.require("vb_mac_emergency_gallery_count") {
            vb_mac_emergency_gallery_count($0, $1)
        } read: { r in
            try r.u32()
        }
    }

    /// RGBA, 4 bytes a pixel, each side brought to 16 to 4096.
    public static func emergencyGalleryPicture(index: UInt32, width: UInt32, height: UInt32) throws -> Data {
        return try library.require("vb_mac_emergency_gallery_picture") {
            vb_mac_emergency_gallery_picture(UInt64(index), UInt64(width), UInt64(height), $0, $1)
        } read: { r in
            try r.restBytes()
        }
    }

    public static func emergencyGalleryStyle(index: UInt32) throws -> String {
        return try library.require("vb_mac_emergency_gallery_style") {
            vb_mac_emergency_gallery_style(UInt64(index), $0, $1)
        } read: { r in
            try r.string()
        }
    }

    /// A file under a new key from the system's random source. The result holds the key.
    public static func sealFile(plaintext: Data) throws -> SealedFile {
        return try vbSlice(plaintext) { vbP0, vbN0 in
            try library.require("vb_mac_seal_file", room: vbN0) {
                vb_mac_seal_file(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try SealedFile(from: &r)
            }
        }
    }

    /// The file of an entry from its blob.
    public static func openFile(file: FileRef, blob: Data) throws -> Data {
        let vbIn0 = VBFrame()
        try file.write(to: vbIn0)
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(blob) { vbP1, vbN1 in
                try library.require("vb_mac_open_file", room: vbN1) {
                    vb_mac_open_file(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.bytes()
                }
            }
        }
    }

    public static func folderPath(folder: String) throws -> String {
        return try vbSlice(folder) { vbP0, vbN0 in
            try library.require("vb_mac_folder_path") {
                vb_mac_folder_path(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func fileBlobId(blob: Data) throws -> String {
        return try vbSlice(blob) { vbP0, vbN0 in
            try library.require("vb_mac_file_blob_id") {
                vb_mac_file_blob_id(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func isFileBlobId(id: String) throws -> Bool {
        return try vbSlice(id) { vbP0, vbN0 in
            try library.require("vb_mac_is_file_blob_id") {
                vb_mac_is_file_blob_id(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.bool()
            }
        }
    }

    public static func maxFileSize() throws -> UInt64 {
        return try library.require("vb_mac_max_file_size") {
            vb_mac_max_file_size($0, $1)
        } read: { r in
            try r.u64()
        }
    }

    public static func maxBlobSize() throws -> UInt64 {
        return try library.require("vb_mac_max_blob_size") {
            vb_mac_max_blob_size($0, $1)
        } read: { r in
            try r.u64()
        }
    }

    public static func normalizeHost(host: String) throws -> String {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.require("vb_mac_normalize_host") {
                vb_mac_normalize_host(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.string()
            }
        }
    }

    public static func siteClean(address: String) throws -> String {
        return try vbSlice(address) { vbP0, vbN0 in
            try library.require("vb_mac_site_clean") {
                vb_mac_site_clean(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func siteToStore(address: String) throws -> String {
        return try vbSlice(address) { vbP0, vbN0 in
            try library.require("vb_mac_site_to_store") {
                vb_mac_site_to_store(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func siteWithoutWww(host: String) throws -> String {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.require("vb_mac_site_without_www") {
                vb_mac_site_without_www(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func siteLookup(address: String) throws -> String? {
        return try vbSlice(address) { vbP0, vbN0 in
            try library.call("vb_mac_site_lookup") {
                vb_mac_site_lookup(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func siteOfLogin(host: String) throws -> String? {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.call("vb_mac_site_of_login") {
                vb_mac_site_of_login(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func siteLabels(host: String) throws -> SiteLabels {
        return try vbSlice(host) { vbP0, vbN0 in
            try library.require("vb_mac_site_labels") {
                vb_mac_site_labels(vbP0, vbN0, $0, $1)
            } read: { r in
                try SiteLabels(from: &r)
            }
        }
    }

    public static func backupPreambleLength() throws -> UInt64 {
        return try library.require("vb_mac_backup_preamble_length") {
            vb_mac_backup_preamble_length($0, $1)
        } read: { r in
            try r.u64()
        }
    }

    /// Of the file's first `backup_preamble_length` bytes.
    public static func backupHeaderLength(preamble: Data) throws -> UInt64 {
        return try vbSlice(preamble) { vbP0, vbN0 in
            try library.require("vb_mac_backup_header_length") {
                vb_mac_backup_header_length(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func foldersInOrder(paths: [String]) throws -> [String] {
        let vbIn0 = VBFrame()
        try vbIn0.list(paths) { vbX0 in try vbIn0.string(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_folders_in_order") {
                vb_mac_folders_in_order(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.list { try $0.string() }
            }
        }
    }

    public static func foldersInside(folder: String, paths: [String]) throws -> [String] {
        let vbIn1 = VBFrame()
        try vbIn1.list(paths) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(folder) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_folders_inside") {
                    vb_mac_folders_inside(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try $0.string() }
                }
            }
        }
    }

    public static func folderMoved(path: String, from: String, to: String) throws -> String {
        return try vbSlice(path) { vbP0, vbN0 in
            try vbSlice(from) { vbP1, vbN1 in
                try vbSlice(to) { vbP2, vbN2 in
                    try library.require("vb_mac_folder_moved") {
                        vb_mac_folder_moved(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, $0, $1)
                    } read: { r in
                        try r.string()
                    }
                }
            }
        }
    }

    public static func folderNamed(parent: String, name: String, taken: [String], same: String?) throws -> String? {
        let vbIn2 = VBFrame()
        try vbIn2.list(taken) { vbX0 in try vbIn2.string(vbX0) }
        let vbIn3 = VBFrame()
        try vbIn3.optional(same) { vbX0 in try vbIn3.string(vbX0) }
        return try vbSlice(parent) { vbP0, vbN0 in
            try vbSlice(name) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.call("vb_mac_folder_named") {
                            vb_mac_folder_named(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, $0, $1)
                        } read: { r in
                            try r.string()
                        }
                    }
                }
            }
        }
    }

    public static func fileType(name: String) throws -> String {
        return try vbSlice(name) { vbP0, vbN0 in
            try library.require("vb_mac_file_type") {
                vb_mac_file_type(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func fileSize(bytes: UInt64, point: String) throws -> String {
        return try vbSlice(point) { vbP0, vbN0 in
            try library.require("vb_mac_file_size") {
                vb_mac_file_size(bytes, vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func titleLetter(title: String) throws -> String {
        return try vbSlice(title) { vbP0, vbN0 in
            try library.require("vb_mac_title_letter") {
                vb_mac_title_letter(vbP0, vbN0, $0, $1)
            } read: { r in
                try r.string()
            }
        }
    }

    public static func maxPasswordImport() throws -> UInt64 {
        return try library.require("vb_mac_max_password_import") {
            vb_mac_max_password_import($0, $1)
        } read: { r in
            try r.u64()
        }
    }

    /// The number of a new `LoginImport`: end it with `objectEnd`.
    public static func planPasswordImport(data: Data, existing: [Entry], now: UInt64) throws -> UInt64 {
        let vbIn1 = VBFrame()
        try vbIn1.list(existing) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(data) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_plan_password_import") {
                    vb_mac_plan_password_import(vbP0, vbN0, vbP1, vbN1, now, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try LoginImportError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// The number of a new `LoginImport`: end it with `objectEnd`.
    public static func planImportRows(rows: [LoginImportRow], existing: [Entry], now: UInt64) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(rows) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(existing) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_plan_import_rows") {
                    vb_mac_plan_import_rows(vbP0, vbN0, vbP1, vbN1, now, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try LoginImportError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    public static func loginImportCounts(`import`: UInt64) throws -> LoginImportCounts {
        return try library.require("vb_mac_login_import_counts") {
            vb_mac_login_import_counts(`import`, $0, $1)
        } read: { r in
            try LoginImportCounts(from: &r)
        }
    }

    public static func loginImportListed(`import`: UInt64, most: UInt32) throws -> [ListedLogin] {
        return try library.require("vb_mac_login_import_listed") {
            vb_mac_login_import_listed(`import`, UInt64(most), $0, $1)
        } read: { r in
            try r.list { try ListedLogin(from: &$0) }
        }
    }

    public static func loginImportToSave(`import`: UInt64, existing: [Entry]) throws -> [Entry] {
        let vbIn0 = VBFrame()
        try vbIn0.list(existing) { vbX0 in try vbX0.write(to: vbIn0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try library.require("vb_mac_login_import_to_save") {
                vb_mac_login_import_to_save(`import`, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.list { try Entry(from: &$0) }
            }
        }
    }

    /// The logins go, the counts stay.
    public static func loginImportWipe(`import`: UInt64) throws -> Bool {
        return try library.require("vb_mac_login_import_wipe") {
            vb_mac_login_import_wipe(`import`, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    /// Ends an object of any kind; what it held is wiped. Its number is good for nothing after.
    public static func objectEnd(object: UInt64) throws -> Bool {
        return try library.require("vb_mac_object_end") {
            vb_mac_object_end(object, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func importNotIn(existing: [Entry], entries: [Entry]) throws -> [UInt32] {
        let vbIn0 = VBFrame()
        try vbIn0.list(existing) { vbX0 in try vbX0.write(to: vbIn0) }
        let vbIn1 = VBFrame()
        try vbIn1.list(entries) { vbX0 in try vbX0.write(to: vbIn1) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_import_not_in") {
                    vb_mac_import_not_in(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.list { try $0.u32() }
                }
            }
        }
    }

    public static func newLogin(site: String, username: String, password: String, notes: String, quick: Bool, totp: Totp?, loginPage: String, now: UInt64) throws -> Entry {
        let vbIn4 = VBFrame()
        try vbIn4.optional(totp) { vbX0 in try vbX0.write(to: vbIn4) }
        return try vbSlice(site) { vbP0, vbN0 in
            try vbSlice(username) { vbP1, vbN1 in
                try vbSlice(password) { vbP2, vbN2 in
                    try vbSlice(notes) { vbP3, vbN3 in
                        try vbSlice(vbIn4) { vbP4, vbN4 in
                            try vbSlice(loginPage) { vbP5, vbN5 in
                                try library.require("vb_mac_new_login") {
                                    vb_mac_new_login(vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, quick ? 1 : 0, vbP4, vbN4, vbP5, vbN5, now, $0, $1)
                                } read: { r in
                                    try Entry(from: &r)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    public static func normalizeLoginUrl(address: String, site: String) throws -> String? {
        return try vbSlice(address) { vbP0, vbN0 in
            try vbSlice(site) { vbP1, vbN1 in
                try library.call("vb_mac_normalize_login_url") {
                    vb_mac_normalize_login_url(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    public static func openSiteUrl(host: String, loginUrl: String?) throws -> String? {
        let vbIn1 = VBFrame()
        try vbIn1.optional(loginUrl) { vbX0 in try vbIn1.string(vbX0) }
        return try vbSlice(host) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.call("vb_mac_open_site_url") {
                    vb_mac_open_site_url(vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    try r.string()
                }
            }
        }
    }

    /// The number of a new `KeyShare`: end it with `objectEnd`.
    public static func keyShareFromBytes(bytes: Data) throws -> UInt64 {
        return try vbSlice(bytes) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_from_bytes") {
                vb_mac_key_share_from_bytes(vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// SECRET.
    public static func keyShareToBytes(share: UInt64) throws -> Data {
        return try library.require("vb_mac_key_share_to_bytes") {
            vb_mac_key_share_to_bytes(share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func keyShareDeviceId(share: UInt64) throws -> UInt8 {
        return try library.require("vb_mac_key_share_device_id") {
            vb_mac_key_share_device_id(share, $0, $1)
        } read: { r in
            try r.u8()
        }
    }

    public static func keyShareEpoch(share: UInt64) throws -> UInt32 {
        return try library.require("vb_mac_key_share_epoch") {
            vb_mac_key_share_epoch(share, $0, $1)
        } read: { r in
            try r.u32()
        }
    }

    public static func keyShareMembers(share: UInt64) throws -> Data {
        return try library.require("vb_mac_key_share_members") {
            vb_mac_key_share_members(share, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func keyShareHasEmergencyKey(share: UInt64) throws -> Bool {
        return try library.require("vb_mac_key_share_has_emergency_key") {
            vb_mac_key_share_has_emergency_key(share, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func keyShareIsOneDevice(share: UInt64) throws -> Bool {
        return try library.require("vb_mac_key_share_is_one_device") {
            vb_mac_key_share_is_one_device(share, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func keyShareSealedKey(share: UInt64) throws -> Data? {
        return try library.require("vb_mac_key_share_sealed_key") {
            vb_mac_key_share_sealed_key(share, $0, $1)
        } read: { r in
            try r.optional { try $0.bytes() }
        }
    }

    /// The number of a new `KeyShare`, this one keeping `sealed`.
    public static func keyShareWithSealedKey(share: UInt64, sealed: Data) throws -> UInt64 {
        return try vbSlice(sealed) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_with_sealed_key") {
                vb_mac_key_share_with_sealed_key(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func keySharePublicShares(share: UInt64) throws -> Data {
        return try library.require("vb_mac_key_share_public_shares") {
            vb_mac_key_share_public_shares(share, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    public static func keyShareHasSigningRoot(share: UInt64) throws -> Bool {
        return try library.require("vb_mac_key_share_has_signing_root") {
            vb_mac_key_share_has_signing_root(share, $0, $1)
        } read: { r in
            try r.bool()
        }
    }

    public static func keyShareSigningEpoch(share: UInt64) throws -> UInt32? {
        return try library.require("vb_mac_key_share_signing_epoch") {
            vb_mac_key_share_signing_epoch(share, $0, $1)
        } read: { r in
            try r.optional { try $0.u32() }
        }
    }

    /// X9.63, 97 bytes.
    public static func keyShareVaultPublicKey(share: UInt64) throws -> Data {
        return try library.require("vb_mac_key_share_vault_public_key") {
            vb_mac_key_share_vault_public_key(share, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    /// A new `SetupSession` of members 1, 2 and 3.
    public static func setupSessionNew(deviceId: UInt8, context: Data) throws -> UInt64 {
        return try vbSlice(context) { vbP0, vbN0 in
            try library.require("vb_mac_setup_session_new") {
                vb_mac_setup_session_new(UInt64(deviceId), vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// A new `SetupSession` of members 1, 2 and 4.
    public static func setupSessionTwoDevices(deviceId: UInt8, context: Data) throws -> UInt64 {
        return try vbSlice(context) { vbP0, vbN0 in
            try library.require("vb_mac_setup_session_two_devices") {
                vb_mac_setup_session_two_devices(UInt64(deviceId), vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    /// A new `SetupSession` of members 1, 4 and 5.
    public static func setupSessionOneDevice(deviceId: UInt8, context: Data) throws -> UInt64 {
        return try vbSlice(context) { vbP0, vbN0 in
            try library.require("vb_mac_setup_session_one_device") {
                vb_mac_setup_session_one_device(UInt64(deviceId), vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func setupSessionMembers(session: UInt64) throws -> Data {
        return try library.require("vb_mac_setup_session_members") {
            vb_mac_setup_session_members(session, $0, $1)
        } read: { r in
            try r.bytes()
        }
    }

    public static func setupSessionDealing(session: UInt64) throws -> Data {
        return try library.require("vb_mac_setup_session_dealing") {
            vb_mac_setup_session_dealing(session, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// SECRET. Send only to `recipient`, encrypted.
    public static func setupSessionShareFor(session: UInt64, recipient: UInt8) throws -> Data {
        return try library.require("vb_mac_setup_session_share_for") {
            vb_mac_setup_session_share_for(session, UInt64(recipient), $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// A new `KeyShare`.
    public static func setupSessionFinalize(session: UInt64, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> UInt64 {
        let vbIn0 = VBFrame()
        try vbIn0.list(dealings) { vbX0 in try vbIn0.bytes(vbX0) }
        let vbIn1 = VBFrame()
        try vbIn1.map(sharesForMe) { vbK0, vbX0 in vbIn1.u8(vbK0); try vbIn1.bytes(vbX0) }
        return try vbSlice(vbIn0) { vbP0, vbN0 in
            try vbSlice(vbIn1) { vbP1, vbN1 in
                try library.require("vb_mac_setup_session_finalize") {
                    vb_mac_setup_session_finalize(session, vbP0, vbN0, vbP1, vbN1, $0, $1)
                } read: { r in
                    let tag = try r.u8()
                    if tag != 0 {
                        let error = try MacError(tag: tag, from: &r)
                        try r.finish()
                        throw error
                    }
                    return try r.u64()
                }
            }
        }
    }

    /// A new `ReshareSession` of the `KeyShare` `current`.
    public static func reshareSessionNew(current: UInt64, participants: Data) throws -> UInt64 {
        return try vbSlice(participants) { vbP0, vbN0 in
            try library.require("vb_mac_reshare_session_new") {
                vb_mac_reshare_session_new(current, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.u64()
            }
        }
    }

    public static func reshareSessionDealing(session: UInt64) throws -> Data {
        return try library.require("vb_mac_reshare_session_dealing") {
            vb_mac_reshare_session_dealing(session, $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// SECRET. Send only to `recipient`, encrypted.
    public static func reshareSessionShareFor(session: UInt64, recipient: UInt8) throws -> Data {
        return try library.require("vb_mac_reshare_session_share_for") {
            vb_mac_reshare_session_share_for(session, UInt64(recipient), $0, $1)
        } read: { r in
            let tag = try r.u8()
            if tag != 0 {
                let error = try MacError(tag: tag, from: &r)
                try r.finish()
                throw error
            }
            return try r.bytes()
        }
    }

    /// A new `KeyShare`, of members 1, 2 and 3.
    public static func reshareFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> UInt64 {
        let vbIn2 = VBFrame()
        try vbIn2.list(dealings) { vbX0 in try vbIn2.bytes(vbX0) }
        let vbIn3 = VBFrame()
        try vbIn3.map(sharesForMe) { vbK0, vbX0 in vbIn3.u8(vbK0); try vbIn3.bytes(vbX0) }
        return try vbSlice(oldPublicShares) { vbP0, vbN0 in
            try vbSlice(participants) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_reshare_finalize") {
                            vb_mac_reshare_finalize(UInt64(deviceId), vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try r.u64()
                        }
                    }
                }
            }
        }
    }

    /// A new `KeyShare`, of members 1, 4 and 5.
    public static func newKeysFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> UInt64 {
        let vbIn2 = VBFrame()
        try vbIn2.list(dealings) { vbX0 in try vbIn2.bytes(vbX0) }
        let vbIn3 = VBFrame()
        try vbIn3.map(sharesForMe) { vbK0, vbX0 in vbIn3.u8(vbK0); try vbIn3.bytes(vbX0) }
        return try vbSlice(oldPublicShares) { vbP0, vbN0 in
            try vbSlice(participants) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_new_keys_finalize") {
                            vb_mac_new_keys_finalize(UInt64(deviceId), vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try r.u64()
                        }
                    }
                }
            }
        }
    }

    /// A new `KeyShare`, of members 1, 2 and 4.
    public static func addDeviceFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> UInt64 {
        let vbIn2 = VBFrame()
        try vbIn2.list(dealings) { vbX0 in try vbIn2.bytes(vbX0) }
        let vbIn3 = VBFrame()
        try vbIn3.map(sharesForMe) { vbK0, vbX0 in vbIn3.u8(vbK0); try vbIn3.bytes(vbX0) }
        return try vbSlice(oldPublicShares) { vbP0, vbN0 in
            try vbSlice(participants) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_add_device_finalize") {
                            vb_mac_add_device_finalize(UInt64(deviceId), vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try r.u64()
                        }
                    }
                }
            }
        }
    }

    /// A new `KeyShare`, of the participants and the emergency key.
    public static func emergencyFinalize(deviceId: UInt8, oldPublicShares: Data, participants: Data, dealings: [Data], sharesForMe: [UInt8: Data]) throws -> UInt64 {
        let vbIn2 = VBFrame()
        try vbIn2.list(dealings) { vbX0 in try vbIn2.bytes(vbX0) }
        let vbIn3 = VBFrame()
        try vbIn3.map(sharesForMe) { vbK0, vbX0 in vbIn3.u8(vbK0); try vbIn3.bytes(vbX0) }
        return try vbSlice(oldPublicShares) { vbP0, vbN0 in
            try vbSlice(participants) { vbP1, vbN1 in
                try vbSlice(vbIn2) { vbP2, vbN2 in
                    try vbSlice(vbIn3) { vbP3, vbN3 in
                        try library.require("vb_mac_emergency_finalize") {
                            vb_mac_emergency_finalize(UInt64(deviceId), vbP0, vbN0, vbP1, vbN1, vbP2, vbN2, vbP3, vbN3, $0, $1)
                        } read: { r in
                            let tag = try r.u8()
                            if tag != 0 {
                                let error = try MacError(tag: tag, from: &r)
                                try r.finish()
                                throw error
                            }
                            return try r.u64()
                        }
                    }
                }
            }
        }
    }

    /// SECRET: it has the member's share of k.
    public static func keySharePartialUnlock(share: UInt64, challenge: Data) throws -> Data {
        return try vbSlice(challenge) { vbP0, vbN0 in
            try library.require("vb_mac_key_share_partial_unlock") {
                vb_mac_key_share_partial_unlock(share, vbP0, vbN0, $0, $1)
            } read: { r in
                let tag = try r.u8()
                if tag != 0 {
                    let error = try MacError(tag: tag, from: &r)
                    try r.finish()
                    throw error
                }
                return try r.bytes()
            }
        }
    }
}

extension VBMac.MacError {
    init(tag: UInt8, from r: inout VBReader) throws {
        switch tag {
        case 1: self = .malformed(reason: try r.string())
        case 2: self = .needsSecondDevice
        case 3: self = .other(reason: try r.string())
        case 4: self = .notFound
        case 5: self = .notEnoughDevices
        case 6: self = .badPeer(device: try r.u8(), reason: try r.string())
        case 7: self = .deviceKey(reason: try r.string())
        case 8: self = .unknownDevice
        case 9: self = .handshakeFailed
        case 10: self = .staleShare
        default: throw VBMalformed()
        }
    }
}

extension VBMac.PasswordStyle {
    init(from r: inout VBReader) throws {
        self.init(
            words: try r.u8(),
            digits: try r.bool(),
            special: try r.bool()
        )
    }
}

extension VBMac.TotpAlgorithm {
    init(from r: inout VBReader) throws {
        guard let v = Self(rawValue: try r.u8()) else { throw VBMalformed() }
        self = v
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(rawValue)
    }
}

extension VBMac.Totp {
    init(from r: inout VBReader) throws {
        self.init(
            secret: try r.string(),
            issuer: try r.string(),
            account: try r.string(),
            digits: try r.u8(),
            period: try r.u32(),
            algorithm: try VBMac.TotpAlgorithm(from: &r),
            piece: try r.u8(),
            alone: try r.bool(),
            fixed: try r.bool()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(secret)
        try vbW.string(issuer)
        try vbW.string(account)
        vbW.u8(digits)
        vbW.u32(period)
        try algorithm.write(to: vbW)
        vbW.u8(piece)
        vbW.bool(alone)
        vbW.bool(fixed)
    }
}

extension VBMac.TotpCode {
    init(from r: inout VBReader) throws {
        self.init(
            code: try r.string(),
            period: try r.u32(),
            secondsRemaining: try r.u32()
        )
    }
}

extension VBMac.HealthEntry {
    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(host)
        try vbW.string(username)
        try vbW.string(password)
        vbW.u64(createdAt)
        vbW.u64(updatedAt)
        vbW.bool(deleted)
        vbW.u64(retiredAt)
        vbW.bool(file)
        vbW.bool(totp)
        vbW.bool(secondFactor)
        try vbW.optional(replacedAt) { vbX0 in vbW.u64(vbX0) }
    }
}

extension VBMac.LoginHealth {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            reused: try r.u32(),
            weak: try r.optional { try $0.string() },
            noTotp: try r.bool(),
            old: try r.bool(),
            breaches: try r.u64(),
            uses: try r.u32(),
            unusedSince: try r.u64()
        )
    }
}

extension VBMac.PasswordHealth {
    init(from r: inout VBReader) throws {
        self.init(
            logins: try r.list { try VBMac.LoginHealth(from: &$0) },
            reused: try r.u32(),
            weak: try r.u32(),
            noTotp: try r.u32(),
            old: try r.u32(),
            breached: try r.u32(),
            unused: try r.u32(),
            checked: try r.u32(),
            atRisk: try r.u32()
        )
    }
}

extension VBMac.SshKey {
    init(from r: inout VBReader) throws {
        self.init(
            keyId: try r.bytes(),
            publicKey: try r.bytes()
        )
    }
}

extension VBMac.SshRequest {
    init(from r: inout VBReader) throws {
        switch try r.u8() {
        case 0: self = .login(user: try r.string(), hostKey: try r.optional { try $0.bytes() })
        case 1: self = .signature(namespace: try r.string())
        default: throw VBMalformed()
        }
    }
}

extension VBMac.SshAgentRequest {
    init(from r: inout VBReader) throws {
        switch try r.u8() {
        case 0: self = .identities
        case 1: self = .sign(key: try r.bytes(), data: try r.bytes())
        case 2: self = .other
        default: throw VBMalformed()
        }
    }
}

extension VBMac.SshIdentity {
    func write(to vbW: VBFrame) throws {
        try vbW.bytes(blob)
        try vbW.string(comment)
    }
}

extension VBMac.MarkedPicture {
    init(from r: inout VBReader) throws {
        self.init(
            rgba: try r.bytes(),
            width: try r.u32(),
            height: try r.u32()
        )
    }
}

extension VBMac.CodeSkipReason {
    init(from r: inout VBReader) throws {
        guard let v = Self(rawValue: try r.u8()) else { throw VBMalformed() }
        self = v
    }
}

extension VBMac.SkippedCode {
    init(from r: inout VBReader) throws {
        self.init(
            issuer: try r.string(),
            account: try r.string(),
            reason: try VBMac.CodeSkipReason(from: &r)
        )
    }
}

extension VBMac.ImportedCodes {
    init(from r: inout VBReader) throws {
        self.init(
            codes: try r.list { try VBMac.Totp(from: &$0) },
            skipped: try r.list { try VBMac.SkippedCode(from: &$0) },
            batchIndex: try r.u32(),
            batchSize: try r.u32(),
            batchId: try r.u32()
        )
    }
}

extension VBMac.CodePlacement {
    init(from r: inout VBReader) throws {
        switch try r.u8() {
        case 0: self = .attach(entryId: try r.string())
        case 1: self = .alreadyThere(entryId: try r.string())
        case 2: self = .newLogin(site: try r.string())
        case 3: self = .place(candidates: try r.list { try $0.string() })
        default: throw VBMalformed()
        }
    }
}

extension VBMac.NewVault {
    init(from r: inout VBReader) throws {
        self.init(
            vault: try r.u64(),
            unlocked: try r.u64()
        )
    }
}

extension VBMac.RestoredPair {
    init(from r: inout VBReader) throws {
        self.init(
            key: try r.u64(),
            spare: try r.u64(),
            vault: try r.u64(),
            unlocked: try r.u64()
        )
    }
}

extension VBMac.CosignerPiece {
    init(from r: inout VBReader) throws {
        self.init(
            entryId: try r.string(),
            piece: try VBMac.Totp(from: &r)
        )
    }
}

extension VBMac.DeviceSeen {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.u8(),
            name: try r.string(),
            syncedAt: try r.u64(),
            watermark: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(id)
        try vbW.string(name)
        vbW.u64(syncedAt)
        vbW.u64(watermark)
    }
}

extension VBMac.DeviceBehind {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.u8(),
            name: try r.string(),
            lastSeen: try r.u64(),
            missing: try r.u32(),
            oldestMissing: try r.u64(),
            unknown: try r.bool()
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(id)
        try vbW.string(name)
        vbW.u64(lastSeen)
        vbW.u32(missing)
        vbW.u64(oldestMissing)
        vbW.bool(unknown)
    }
}

extension VBMac.SyncResult {
    init(from r: inout VBReader) throws {
        self.init(
            recordsAdded: try r.u32(),
            recordsRetired: try r.u32()
        )
    }
}

extension VBMac.PendingSave {
    init(from r: inout VBReader) throws {
        self.init(
            record: try r.string(),
            host: try r.string(),
            username: try r.string(),
            password: try r.string(),
            notes: try r.string(),
            editOf: try r.optional { try $0.string() },
            secondFactor: try r.optional { try VBMac.SecondFactor(from: &$0) },
            keepsPassword: try r.bool(),
            savedAt: try r.u64(),
            matches: try r.list { try $0.string() },
            retire: try r.bool(),
            changes: try r.list { try $0.string() },
            noteLine: try r.string(),
            item: try r.optional { try VBMac.Item(from: &$0) },
            agentChange: try r.bool()
        )
    }
}

extension VBMac.SaveResolution {
    func write(to vbW: VBFrame) throws {
        switch self {
        case .update(let vbV0):
            vbW.u8(0)
            try vbW.string(vbV0)
        case .addAsNew:
            vbW.u8(1)
        case .reject:
            vbW.u8(2)
        }
    }
}

extension VBMac.VaultContents {
    init(from r: inout VBReader) throws {
        self.init(
            entries: try r.list { try VBMac.Entry(from: &$0) },
            pending: try r.list { try VBMac.PendingSave(from: &$0) },
            accepted: try r.u32(),
            dropped: try r.u32(),
            decoy: try r.optional { try VBMac.DecoyState(from: &$0) },
            devices: try r.list { try VBMac.DeviceSeen(from: &$0) },
            watermark: try r.u64(),
            behind: try r.list { try VBMac.DeviceBehind(from: &$0) },
            recent: try r.list { try VBMac.RecentUse(from: &$0) },
            lastUsed: try r.list { try VBMac.RecentUse(from: &$0) },
            usage: try r.list { try VBMac.UsageRecord(from: &$0) },
            shared: try r.optional { try VBMac.SharedState(from: &$0) },
            shareStatus: try r.list { try VBMac.ShareStatus(from: &$0) },
            activity: try r.list { try VBMac.ActivityEvent(from: &$0) },
            blobs: try r.list { try $0.string() },
            goneBlobs: try r.list { try $0.string() },
            list: try r.u64()
        )
    }
}

extension VBMac.ActivityEvent {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            at: try r.u64(),
            device: try r.u8(),
            kind: try r.string(),
            site: try r.string(),
            name: try r.string(),
            count: try r.u32(),
            inDecoy: try r.bool()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        vbW.u64(at)
        vbW.u8(device)
        try vbW.string(kind)
        try vbW.string(site)
        try vbW.string(name)
        vbW.u32(count)
        vbW.bool(inDecoy)
    }
}

extension VBMac.ActivityLogin {
    func write(to vbW: VBFrame) throws {
        try vbW.string(site)
        try vbW.string(username)
        try vbW.string(password)
    }
}

extension VBMac.DecoyState {
    init(from r: inout VBReader) throws {
        self.init(
            vault: try r.bytes(),
            ids: try r.list { try $0.string() },
            createdAt: try r.u64(),
            updatedAt: try r.u64(),
            retired: try r.bool(),
            shown: try r.list { try $0.string() }
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.bytes(vault)
        try vbW.list(ids) { vbX0 in try vbW.string(vbX0) }
        vbW.u64(createdAt)
        vbW.u64(updatedAt)
        vbW.bool(retired)
        try vbW.list(shown) { vbX0 in try vbW.string(vbX0) }
    }
}

extension VBMac.DecoyActivity {
    init(from r: inout VBReader) throws {
        self.init(
            decoyChanged: try r.bool(),
            realChanged: try r.bool()
        )
    }
}

extension VBMac.BackupBlob {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            size: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        vbW.u64(size)
    }
}

extension VBMac.OpenedBackup {
    init(from r: inout VBReader) throws {
        self.init(
            createdAt: try r.u64(),
            withFiles: try r.bool(),
            blobs: try r.list { try VBMac.BackupBlob(from: &$0) },
            log: try r.u64()
        )
    }
}

extension VBMac.SessionPurpose {
    init(from r: inout VBReader) throws {
        guard let v = Self(rawValue: try r.u8()) else { throw VBMalformed() }
        self = v
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(rawValue)
    }
}

extension VBMac.OfferInfo {
    init(from r: inout VBReader) throws {
        self.init(
            purpose: try VBMac.SessionPurpose(from: &r),
            identity: try r.bytes(),
            sessionId: try r.bytes()
        )
    }
}

extension VBMac.ScannedQr {
    init(from r: inout VBReader) throws {
        self.init(
            qr: try r.string(),
            vaultName: try r.string(),
            tailcat: try r.string()
        )
    }
}

extension VBMac.DevicePackage {
    init(from r: inout VBReader) throws {
        self.init(
            mark: try r.string(),
            seq: try r.u64(),
            entries: try r.list { try VBMac.Entry(from: &$0) },
            recent: try r.list { try $0.string() }
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(mark)
        vbW.u64(seq)
        try vbW.list(entries) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.list(recent) { vbX0 in try vbW.string(vbX0) }
    }
}

extension VBMac.UnsyncedNote {
    init(from r: inout VBReader) throws {
        self.init(
            site: try r.string(),
            username: try r.string(),
            kind: try r.string(),
            at: try r.u64(),
            by: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(site)
        try vbW.string(username)
        try vbW.string(kind)
        vbW.u64(at)
        try vbW.string(by)
    }
}

extension VBMac.InitiatorResult {
    init(from r: inout VBReader) throws {
        self.init(
            session: try r.u64(),
            finishMessage: try r.bytes()
        )
    }
}

extension VBMac.MemberGrant {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            ids: try r.list { try $0.string() },
            keys: try r.u32(),
            purpose: try r.string(),
            at: try r.u64(),
            until: try r.u64(),
            ended: try r.bool()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.list(ids) { vbX0 in try vbW.string(vbX0) }
        vbW.u32(keys)
        try vbW.string(purpose)
        vbW.u64(at)
        vbW.u64(until)
        vbW.bool(ended)
    }
}

extension VBMac.SharedMember {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            name: try r.string(),
            kind: try r.string(),
            key: try r.bytes(),
            identity: try r.bytes(),
            uid: try r.u32(),
            addedAt: try r.u64(),
            lastSeen: try r.u64(),
            synced: try r.string(),
            sent: try r.string(),
            sentSeq: try r.u64(),
            syncedVersion: try r.u64(),
            own: try r.bool(),
            ownAll: try r.bool(),
            ownIds: try r.list { try $0.string() },
            ownKinds: try r.list { try $0.string() },
            agent: try r.bool(),
            ask: try r.bool(),
            openIds: try r.list { try $0.string() },
            grants: try r.list { try VBMac.MemberGrant(from: &$0) }
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(name)
        try vbW.string(kind)
        try vbW.bytes(key)
        try vbW.bytes(identity)
        vbW.u32(uid)
        vbW.u64(addedAt)
        vbW.u64(lastSeen)
        try vbW.string(synced)
        try vbW.string(sent)
        vbW.u64(sentSeq)
        vbW.u64(syncedVersion)
        vbW.bool(own)
        vbW.bool(ownAll)
        try vbW.list(ownIds) { vbX0 in try vbW.string(vbX0) }
        try vbW.list(ownKinds) { vbX0 in try vbW.string(vbX0) }
        vbW.bool(agent)
        vbW.bool(ask)
        try vbW.list(openIds) { vbX0 in try vbW.string(vbX0) }
        try vbW.list(grants) { vbX0 in try vbX0.write(to: vbW) }
    }
}

extension VBMac.SharedState {
    init(from r: inout VBReader) throws {
        self.init(
            all: try r.bool(),
            ids: try r.list { try $0.string() },
            members: try r.list { try VBMac.SharedMember(from: &$0) },
            createdAt: try r.u64(),
            updatedAt: try r.u64(),
            base: try r.string(),
            codes: try r.bool(),
            kinds: try r.list { try $0.string() }
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.bool(all)
        try vbW.list(ids) { vbX0 in try vbW.string(vbX0) }
        try vbW.list(members) { vbX0 in try vbX0.write(to: vbW) }
        vbW.u64(createdAt)
        vbW.u64(updatedAt)
        try vbW.string(base)
        vbW.bool(codes)
        try vbW.list(kinds) { vbX0 in try vbW.string(vbX0) }
    }
}

extension VBMac.MemberStatus {
    init(from r: inout VBReader) throws {
        self.init(
            member: try r.string(),
            lastSeen: try r.u64(),
            synced: try r.string(),
            sent: try r.string(),
            sentSeq: try r.u64(),
            syncedVersion: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(member)
        vbW.u64(lastSeen)
        try vbW.string(synced)
        try vbW.string(sent)
        vbW.u64(sentSeq)
        vbW.u64(syncedVersion)
    }
}

extension VBMac.ShareStatus {
    init(from r: inout VBReader) throws {
        self.init(
            device: try r.u8(),
            members: try r.list { try VBMac.MemberStatus(from: &$0) },
            createdAt: try r.u64(),
            updatedAt: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(device)
        try vbW.list(members) { vbX0 in try vbX0.write(to: vbW) }
        vbW.u64(createdAt)
        vbW.u64(updatedAt)
    }
}

extension VBMac.ShareKind {
    init(from r: inout VBReader) throws {
        self.init(
            kind: try r.string(),
            name: try r.string(),
            plural: try r.string()
        )
    }
}

extension VBMac.AskHealth {
    init(from r: inout VBReader) throws {
        self.init(
            why: try r.list { try $0.string() },
            reused: try r.u32(),
            group: try r.u32(),
            weak: try r.string(),
            changed: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.list(why) { vbX0 in try vbW.string(vbX0) }
        vbW.u32(reused)
        vbW.u32(group)
        try vbW.string(weak)
        vbW.u64(changed)
    }
}

extension VBMac.AskFirstLogin {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            host: try r.string(),
            username: try r.string(),
            ownerCode: try r.bool(),
            health: try r.optional { try VBMac.AskHealth(from: &$0) },
            kind: try r.string(),
            title: try r.string(),
            keyType: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(host)
        try vbW.string(username)
        vbW.bool(ownerCode)
        try vbW.optional(health) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.string(kind)
        try vbW.string(title)
        try vbW.string(keyType)
    }
}

extension VBMac.MemberLogins {
    init(from r: inout VBReader) throws {
        self.init(
            logins: try r.list { try VBMac.Entry(from: &$0) },
            askFirst: try r.list { try VBMac.AskFirstLogin(from: &$0) }
        )
    }
}

extension VBMac.GrantLogin {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            host: try r.string(),
            username: try r.string(),
            password: try r.string(),
            notes: try r.string(),
            kind: try r.string(),
            title: try r.string(),
            keyType: try r.string(),
            passphrase: try r.string(),
            public: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(host)
        try vbW.string(username)
        try vbW.string(password)
        try vbW.string(notes)
        try vbW.string(kind)
        try vbW.string(title)
        try vbW.string(keyType)
        try vbW.string(passphrase)
        try vbW.string(`public`)
    }
}

extension VBMac.LoginGrant {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            member: try r.string(),
            until: try r.u64(),
            purpose: try r.string(),
            logins: try r.list { try VBMac.GrantLogin(from: &$0) }
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(member)
        vbW.u64(until)
        try vbW.string(purpose)
        try vbW.list(logins) { vbX0 in try vbX0.write(to: vbW) }
    }
}

extension VBMac.SharePackage {
    init(from r: inout VBReader) throws {
        self.init(
            vault: try r.bytes(),
            roster: try r.map({ try $0.u8() }, { try $0.bytes() }),
            from: try r.string(),
            member: try r.string(),
            seq: try r.u64(),
            logins: try r.list { try VBMac.Entry(from: &$0) },
            version: try r.u64(),
            noteKeys: try r.list { try $0.bytes() },
            askFirst: try r.list { try VBMac.AskFirstLogin(from: &$0) }
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.bytes(vault)
        try vbW.map(roster) { vbK0, vbX0 in vbW.u8(vbK0); try vbW.bytes(vbX0) }
        try vbW.string(from)
        try vbW.string(member)
        vbW.u64(seq)
        try vbW.list(logins) { vbX0 in try vbX0.write(to: vbW) }
        vbW.u64(version)
        try vbW.list(noteKeys) { vbX0 in try vbW.bytes(vbX0) }
        try vbW.list(askFirst) { vbX0 in try vbX0.write(to: vbW) }
    }
}

extension VBMac.Credential {
    init(from r: inout VBReader) throws {
        self.init(
            username: try r.string(),
            password: try r.string(),
            totp: try r.optional { try VBMac.Totp(from: &$0) },
            notes: try r.string(),
            passkey: try r.optional { try VBMac.Passkey(from: &$0) },
            recent: try r.bool(),
            home: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(username)
        try vbW.string(password)
        try vbW.optional(totp) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.string(notes)
        try vbW.optional(passkey) { vbX0 in try vbX0.write(to: vbW) }
        vbW.bool(recent)
        try vbW.string(home)
    }
}

extension VBMac.FoundCard {
    init(from r: inout VBReader) throws {
        self.init(
            holder: try r.string(),
            number: try r.string(),
            expiry: try r.string()
        )
    }
}

extension VBMac.FoundItem {
    init(from r: inout VBReader) throws {
        self.init(
            kind: try r.string(),
            fields: try r.map({ try $0.string() }, { try $0.string() })
        )
    }
}

extension VBMac.FoundLogin {
    init(from r: inout VBReader) throws {
        self.init(
            site: try r.string(),
            username: try r.string(),
            password: try r.string(),
            totp: try r.optional { try VBMac.Totp(from: &$0) },
            file: try r.optional { try $0.string() },
            notes: try r.string(),
            shared: try r.bool(),
            recent: try r.bool(),
            ownerCode: try r.bool(),
            card: try r.optional { try VBMac.FoundCard(from: &$0) },
            item: try r.optional { try VBMac.FoundItem(from: &$0) },
            id: try r.string(),
            fileRef: try r.optional { try VBMac.FileRef(from: &$0) }
        )
    }
}

extension VBMac.FileRef {
    init(from r: inout VBReader) throws {
        self.init(
            label: try r.string(),
            name: try r.string(),
            mime: try r.string(),
            size: try r.u64(),
            blob: try r.string(),
            key: try r.string(),
            folder: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(label)
        try vbW.string(name)
        try vbW.string(mime)
        vbW.u64(size)
        try vbW.string(blob)
        try vbW.string(key)
        try vbW.string(folder)
    }
}

extension VBMac.Passkey {
    init(from r: inout VBReader) throws {
        self.init(
            rpId: try r.string(),
            credentialId: try r.bytes(),
            userHandle: try r.bytes(),
            userName: try r.string(),
            userDisplayName: try r.string(),
            privateKey: try r.bytes(),
            createdAt: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(rpId)
        try vbW.bytes(credentialId)
        try vbW.bytes(userHandle)
        try vbW.string(userName)
        try vbW.string(userDisplayName)
        try vbW.bytes(privateKey)
        vbW.u64(createdAt)
    }
}

extension VBMac.PastPassword {
    init(from r: inout VBReader) throws {
        self.init(
            password: try r.string(),
            replacedAt: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(password)
        vbW.u64(replacedAt)
    }
}

extension VBMac.Item {
    init(from r: inout VBReader) throws {
        self.init(
            kind: try r.string(),
            title: try r.string(),
            fields: try r.map({ try $0.string() }, { try $0.string() }),
            folder: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(kind)
        try vbW.string(title)
        try vbW.map(fields) { vbK0, vbX0 in try vbW.string(vbK0); try vbW.string(vbX0) }
        try vbW.string(folder)
    }
}

extension VBMac.SecondFactor {
    init(from r: inout VBReader) throws {
        self.init(
            method: try r.string(),
            detail: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(method)
        try vbW.string(detail)
    }
}

extension VBMac.Entry {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            host: try r.string(),
            username: try r.string(),
            password: try r.string(),
            notes: try r.string(),
            quick: try r.bool(),
            createdAt: try r.u64(),
            updatedAt: try r.u64(),
            deleted: try r.bool(),
            file: try r.optional { try VBMac.FileRef(from: &$0) },
            totp: try r.optional { try VBMac.Totp(from: &$0) },
            passkey: try r.optional { try VBMac.Passkey(from: &$0) },
            editOf: try r.optional { try $0.string() },
            passwordHistory: try r.list { try VBMac.PastPassword(from: &$0) },
            item: try r.optional { try VBMac.Item(from: &$0) },
            loginUrl: try r.optional { try $0.string() },
            ownerCode: try r.bool(),
            retiredAt: try r.u64(),
            secondFactor: try r.optional { try VBMac.SecondFactor(from: &$0) },
            keepsPassword: try r.bool(),
            changes: try r.list { try $0.string() },
            noteLine: try r.string(),
            label: try r.string(),
            altHosts: try r.list { try $0.string() },
            agentChange: try r.bool()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        try vbW.string(host)
        try vbW.string(username)
        try vbW.string(password)
        try vbW.string(notes)
        vbW.bool(quick)
        vbW.u64(createdAt)
        vbW.u64(updatedAt)
        vbW.bool(deleted)
        try vbW.optional(file) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(totp) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(passkey) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(editOf) { vbX0 in try vbW.string(vbX0) }
        try vbW.list(passwordHistory) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(item) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(loginUrl) { vbX0 in try vbW.string(vbX0) }
        vbW.bool(ownerCode)
        vbW.u64(retiredAt)
        try vbW.optional(secondFactor) { vbX0 in try vbX0.write(to: vbW) }
        vbW.bool(keepsPassword)
        try vbW.list(changes) { vbX0 in try vbW.string(vbX0) }
        try vbW.string(noteLine)
        try vbW.string(label)
        try vbW.list(altHosts) { vbX0 in try vbW.string(vbX0) }
        vbW.bool(agentChange)
    }
}

extension VBMac.PasskeyRegistration {
    init(from r: inout VBReader) throws {
        self.init(
            credentialId: try r.bytes(),
            attestationObject: try r.bytes(),
            authenticatorData: try r.bytes(),
            publicKeyCose: try r.bytes(),
            publicKeySpki: try r.bytes()
        )
    }
}

extension VBMac.PasskeyAssertion {
    init(from r: inout VBReader) throws {
        self.init(
            credentialId: try r.bytes(),
            userHandle: try r.bytes(),
            authenticatorData: try r.bytes(),
            signature: try r.bytes()
        )
    }
}

extension VBMac.PasskeyFold {
    init(from r: inout VBReader) throws {
        self.init(
            passkey: try r.string(),
            login: try r.string()
        )
    }
}

extension VBMac.PasskeyIdentity {
    init(from r: inout VBReader) throws {
        self.init(
            rpId: try r.string(),
            credentialId: try r.bytes(),
            userHandle: try r.bytes(),
            userName: try r.string()
        )
    }
}

extension VBMac.KeyAnswers {
    func write(to vbW: VBFrame) throws {
        try vbW.list(answers) { vbX0 in try vbW.bytes(vbX0) }
        try vbW.optional(refused) { vbX0 in try vbW.string(vbX0) }
    }
}

extension VBMac.DecoySlot {
    init(from r: inout VBReader) throws {
        self.init(
            tag: try r.string(),
            blob: try r.bytes()
        )
    }
}

extension VBMac.IndexSort {
    func write(to vbW: VBFrame) throws {
        vbW.u8(rawValue)
    }
}

extension VBMac.IndexKind {
    init(from r: inout VBReader) throws {
        guard let v = Self(rawValue: try r.u8()) else { throw VBMalformed() }
        self = v
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(rawValue)
    }
}

extension VBMac.IndexPill {
    func write(to vbW: VBFrame) throws {
        vbW.u8(rawValue)
    }
}

extension VBMac.IndexFactor {
    init(from r: inout VBReader) throws {
        switch try r.u8() {
        case 0: self = .vulti
        case 1: self = .email(address: try r.string())
        case 2: self = .number(digits: try r.string())
        case 3: self = .other
        case 4: self = .none
        default: throw VBMalformed()
        }
    }

    func write(to vbW: VBFrame) throws {
        switch self {
        case .vulti:
            vbW.u8(0)
        case .email(let vbV0):
            vbW.u8(1)
            try vbW.string(vbV0)
        case .number(let vbV0):
            vbW.u8(2)
            try vbW.string(vbV0)
        case .other:
            vbW.u8(3)
        case .none:
            vbW.u8(4)
        }
    }
}

extension VBMac.IndexFactorChoice {
    init(from r: inout VBReader) throws {
        self.init(
            factor: try VBMac.IndexFactor(from: &r),
            shown: try r.string(),
            count: try r.u32()
        )
    }
}

extension VBMac.IndexAsk {
    func write(to vbW: VBFrame) throws {
        try vbW.string(query)
        try sort.write(to: vbW)
        try kind.write(to: vbW)
        try vbW.optional(factor) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.optional(pill) { vbX0 in try vbX0.write(to: vbW) }
        try vbW.map(used) { vbK0, vbX0 in try vbW.string(vbK0); vbW.u64(vbX0) }
    }
}

extension VBMac.IndexSite {
    init(from r: inout VBReader) throws {
        self.init(
            line: try r.u32(),
            shown: try r.string(),
            logins: try r.bytes()
        )
    }
}

extension VBMac.IndexGroup {
    init(from r: inout VBReader) throws {
        self.init(
            key: try r.string(),
            name: try r.string(),
            count: try r.u32()
        )
    }
}

extension VBMac.IndexView {
    init(from r: inout VBReader) throws {
        self.init(
            rows: try r.bytes(),
            recent: try r.bytes(),
            long: try r.bool(),
            letters: try r.string(),
            letterLines: try r.list { try $0.u32() },
            lines: try r.bytes(),
            sites: try r.list { try VBMac.IndexSite(from: &$0) },
            groups: try r.list { try VBMac.IndexGroup(from: &$0) },
            counts: try r.list { try $0.u32() },
            held: try r.list { try $0.bool() },
            filter: try r.bool(),
            kind: try VBMac.IndexKind(from: &r),
            retired: try r.bool()
        )
    }
}

extension VBMac.IndexPasskey {
    init(from r: inout VBReader) throws {
        self.init(
            passkey: try r.u32(),
            login: try r.u32()
        )
    }
}

extension VBMac.IndexMove {
    init(from r: inout VBReader) throws {
        self.init(
            row: try r.u32(),
            folder: try r.string()
        )
    }
}

extension VBMac.UsageRecord {
    init(from r: inout VBReader) throws {
        self.init(
            device: try r.u8(),
            notes: try r.string()
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(device)
        try vbW.string(notes)
    }
}

extension VBMac.RecentUse {
    init(from r: inout VBReader) throws {
        self.init(
            id: try r.string(),
            usedAt: try r.u64()
        )
    }

    func write(to vbW: VBFrame) throws {
        try vbW.string(id)
        vbW.u64(usedAt)
    }
}

extension VBMac.DeviceUses {
    init(from r: inout VBReader) throws {
        self.init(
            device: try r.u8(),
            count: try r.u32()
        )
    }

    func write(to vbW: VBFrame) throws {
        vbW.u8(device)
        vbW.u32(count)
    }
}

extension VBMac.DeviceName {
    func write(to vbW: VBFrame) throws {
        vbW.u8(id)
        try vbW.string(name)
    }
}

extension VBMac.EntryUsage {
    init(from r: inout VBReader) throws {
        self.init(
            total: try r.u32(),
            recent: try r.u32(),
            lastUsed: try r.u64(),
            months: try r.list { try $0.u32() },
            devices: try r.list { try VBMac.DeviceUses(from: &$0) }
        )
    }
}

extension VBMac.PendingPassword {
    init(from r: inout VBReader) throws {
        switch try r.u8() {
        case 0: self = .same
        case 1: self = .earlier(until: try r.u64())
        case 2: self = .older(changed: try r.u64())
        case 3: self = .new
        default: throw VBMalformed()
        }
    }
}

extension VBMac.ItemField {
    init(from r: inout VBReader) throws {
        self.init(
            key: try r.string(),
            label: try r.string(),
            secret: try r.bool(),
            multiline: try r.bool(),
            hint: try r.string(),
            choices: try r.list { try $0.string() },
            date: try r.bool()
        )
    }
}

extension VBMac.ItemKind {
    init(from r: inout VBReader) throws {
        self.init(
            kind: try r.string(),
            name: try r.string(),
            plural: try r.string(),
            fields: try r.list { try VBMac.ItemField(from: &$0) },
            group: try r.string(),
            titled: try r.bool(),
            types: try r.list { try $0.string() }
        )
    }
}

extension VBMac.SealedFile {
    init(from r: inout VBReader) throws {
        self.init(
            blob: try r.bytes(),
            blobId: try r.string(),
            key: try r.string()
        )
    }
}

extension VBMac.SiteLabels {
    init(from r: inout VBReader) throws {
        self.init(
            shown: try r.string(),
            name: try r.string(),
            key: try r.string()
        )
    }
}

extension VBMac.LoginImportError {
    init(tag: UInt8, from r: inout VBReader) throws {
        switch tag {
        case 1: self = .notText
        case 2: self = .noColumns
        case 3: self = .empty
        case 4: self = .tooLarge
        default: throw VBMalformed()
        }
    }
}

extension VBMac.LoginImportRow {
    func write(to vbW: VBFrame) throws {
        try vbW.string(title)
        try vbW.string(url)
        try vbW.string(username)
        try vbW.string(password)
        try vbW.string(notes)
        try vbW.string(otp)
    }
}

extension VBMac.LoginImportCounts {
    init(from r: inout VBReader) throws {
        self.init(
            new: try r.u32(),
            duplicates: try r.u32(),
            repeated: try r.u32(),
            unusable: try r.u32(),
            noPasswords: try r.bool()
        )
    }
}

extension VBMac.ListedLogin {
    init(from r: inout VBReader) throws {
        self.init(
            host: try r.string(),
            username: try r.string()
        )
    }
}

// ---- VBRuntime.swift

// The runtime every generated Vb<module>.swift shares (bindgen/README.md).
// Written by hand; `vbgen swift` copies it.


/// A call that trapped inside a Blood library: a failure of the port,
/// never an answer.
public struct VBTrap: Error, Equatable, Sendable, CustomStringConvertible, CustomReflectable {
    public let function: String
    /// `blood_last_trap_code()`; 0 when the call returned 0 and the library
    /// keeps no trap record (the Rust reference).
    public let code: Int32
    /// The library's words, which can have values of the call in them, secrets too: for a debugger, never to print
    /// or log. Whatever prints the error itself leaves them out.
    public let message: String

    public var description: String { "\(function): trap \(code)" }
    /// What `dump` prints.
    public var customMirror: Mirror { Mirror(self, children: ["function": function, "code": code] as KeyValuePairs<String, Any>, displayStyle: .struct) }
}

/// Every other way a call fails.
public enum VBError: Error, Equatable, Sendable {
    /// The seam's "none" where the schema does not allow for one: invalid input.
    case noResult(function: String)
    /// The result is not framed as the schema says.
    case malformedResult(function: String)
    /// The result is past `VBLibrary.maxCapacity`.
    case resultTooLarge(function: String)
    /// A byte string or list past the frame's u32 length.
    case inputTooLarge
}

/// The reader ran off the frame, or met a value the schema does not have.
struct VBMalformed: Error {}

@inline(__always)
func vbWipe(_ p: UnsafeMutableRawPointer, _ n: Int) {
    if n > 0 { _ = memset_s(p, n, 0, n) }
}

// MARK: - The library and its call loop

/// One thread's output buffer, and the libraries whose runtime it entered.
private final class VBThread {
    var buffer: UnsafeMutablePointer<UInt8>
    var capacity: Int
    var entered: [Bool] = []
    var leave: [@convention(c) () -> Void] = []

    init(capacity: Int) {
        self.capacity = capacity
        buffer = .allocate(capacity: capacity)
    }

    deinit {
        buffer.deallocate()
        for f in leave { f() }
    }

    func resize(to n: Int) {
        buffer.deallocate()
        buffer = .allocate(capacity: n)
        capacity = n
    }

    private static let key: pthread_key_t = {
        var k = pthread_key_t()
        // Runs when the thread ends.
        let r = pthread_key_create(&k) { Unmanaged<VBThread>.fromOpaque($0).release() }
        precondition(r == 0, "pthread_key_create: \(r)")
        return k
    }()

    @inline(__always)
    static var current: VBThread {
        if let p = pthread_getspecific(key) { return Unmanaged<VBThread>.fromOpaque(p).takeUnretainedValue() }
        let t = VBThread(capacity: VBLibrary.firstCapacity)
        pthread_setspecific(key, Unmanaged.passRetained(t).toOpaque())
        return t
    }
}

/// The library behind one module's C functions.
final class VBLibrary: @unchecked Sendable {
    /// A thread's output buffer at first; four times as much on VB_TOO_SMALL, when the call is made again.
    /// Memory that is never written is never taken, so a generous first size costs nothing.
    static let firstCapacity = 1 << 20
    /// Past this a callee that keeps asking for more is wrong.
    static let maxCapacity = 1 << 30
    /// A buffer that grew past this is given back after the call.
    static let keptCapacity = 4 << 20

    private static let lock = NSLock()
    nonisolated(unsafe) private static var count = 0

    private static func nextIndex() -> Int {
        lock.withLock {
            defer { count += 1 }
            return count
        }
    }

    let module: String
    private let index: Int
    private let trapCode: (@convention(c) () -> Int32)?
    private let trapMessage: (@convention(c) () -> UnsafePointer<CChar>?)?
    private let threadEnter: (@convention(c) () -> Int32)?
    private let threadLeave: (@convention(c) () -> Void)?

    /// Whether the library keeps a trap record (it is a Blood library).
    var reportsTraps: Bool { trapCode != nil }

    /// `anchor` is the address of one of the module's functions. Every Blood
    /// library exports the same `blood_*` names with a record of its own, so
    /// they are looked up in the image `anchor` is in, not by linking.
    init(module: String, anchor: UnsafeRawPointer) {
        self.module = module
        index = Self.nextIndex()
        var info = Dl_info()
        var handle: UnsafeMutableRawPointer?
        let found = dladdr(anchor, &info) != 0
        if found, let name = info.dli_fname { handle = dlopen(name, RTLD_LAZY | RTLD_NOLOAD) }
        func own(_ name: String) -> UnsafeMutableRawPointer? {
            guard let handle, let p = dlsym(handle, name) else { return nil }
            var at = Dl_info()
            // dlsym also searches the image's dependencies.
            return dladdr(p, &at) != 0 && at.dli_fbase == info.dli_fbase ? p : nil
        }
        trapCode = own("blood_last_trap_code").map { unsafeBitCast($0, to: (@convention(c) () -> Int32).self) }
        trapMessage = own("blood_last_trap_msg").map {
            unsafeBitCast($0, to: (@convention(c) () -> UnsafePointer<CChar>?).self)
        }
        threadEnter = own("blood_thread_enter").map { unsafeBitCast($0, to: (@convention(c) () -> Int32).self) }
        threadLeave = own("blood_thread_leave").map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) }
    }

    /// A library linked statically, built with `--rt-prefix vb_<module>` so
    /// that its runtime's names are its own (`vbgen swift --link static`).
    init(
        module: String,
        threadEnter: @escaping @convention(c) () -> Int32,
        threadLeave: @escaping @convention(c) () -> Void,
        trapCode: @escaping @convention(c) () -> Int32,
        trapMessage: @escaping @convention(c) () -> UnsafePointer<CChar>?
    ) {
        self.module = module
        index = Self.nextIndex()
        self.threadEnter = threadEnter
        self.threadLeave = threadLeave
        self.trapCode = trapCode
        self.trapMessage = trapMessage
    }

    nonisolated(unsafe) private static var runtimes: [String: VBLibrary] = [:]

    /// One archive with several modules in it (`vbgen swift --rt-prefix NAME`):
    /// they share a runtime and its trap record, so a thread enters it once.
    static func shared(
        module: String,
        threadEnter: @escaping @convention(c) () -> Int32,
        threadLeave: @escaping @convention(c) () -> Void,
        trapCode: @escaping @convention(c) () -> Int32,
        trapMessage: @escaping @convention(c) () -> UnsafePointer<CChar>?
    ) -> VBLibrary {
        // Outside the lock: `init` takes it too.
        let new = VBLibrary(module: module, threadEnter: threadEnter, threadLeave: threadLeave,
                            trapCode: trapCode, trapMessage: trapMessage)
        return lock.withLock {
            if let there = runtimes[module] { return there }
            runtimes[module] = new
            return new
        }
    }

    private func enter(_ t: VBThread, _ function: String) throws {
        while t.entered.count <= index { t.entered.append(false) }
        if let threadEnter {
            let r = threadEnter()
            if r != 0 { throw VBTrap(function: function, code: r, message: "blood_thread_enter failed") }
            if let threadLeave { t.leave.append(threadLeave) }
        }
        t.entered[index] = true
    }

    /// One seam call: `body(out, out_cap)` with this thread's buffer, again
    /// with a bigger one while it says VB_TOO_SMALL, then `read` on what it
    /// wrote. `nil` for VB_NONE. The buffer is wiped of the result.
    /// `body` and `read` must not make a seam call themselves.
    /// `room`: how long the result may well be, so that the first call has it
    /// (a call that is told VB_TOO_SMALL has done its work for nothing).
    func call<R>(
        _ function: String,
        room: Int = 0,
        _ body: (UnsafeMutablePointer<UInt8>, Int) -> Int32,
        read: (inout VBReader) throws -> R
    ) throws -> R? {
        let t = VBThread.current
        if t.entered.count <= index || !t.entered[index] { try enter(t, function) }
        if t.capacity < room { t.resize(to: min(room, Self.maxCapacity)) }
        while true {
            let n = Int(body(t.buffer, t.capacity))
            let code = trapCode?() ?? 0
            if n == 0 || code != 0 {
                vbWipe(t.buffer, t.capacity)
                let message = code == 0 ? "the call returned 0" : trapMessage?().map { String(cString: $0) } ?? ""
                throw VBTrap(function: function, code: code, message: message)
            }
            if n > 0 {
                guard n <= t.capacity else { throw VBError.malformedResult(function: function) }
                defer {
                    vbWipe(t.buffer, n)
                    if t.capacity > Self.keptCapacity { t.resize(to: Self.firstCapacity) }
                }
                var r = VBReader(UnsafeRawBufferPointer(start: t.buffer, count: n))
                do {
                    let v = try read(&r)
                    try r.finish()
                    return v
                } catch is VBMalformed {
                    throw VBError.malformedResult(function: function)
                }
            }
            if n == -1 { return nil }
            guard n == -2 else { throw VBError.malformedResult(function: function) }
            guard t.capacity < Self.maxCapacity else { throw VBError.resultTooLarge(function: function) }
            t.resize(to: t.capacity * 4)
        }
    }

    /// `call` where VB_NONE is an error.
    @inline(__always)
    func require<R>(
        _ function: String,
        room: Int = 0,
        _ body: (UnsafeMutablePointer<UInt8>, Int) -> Int32,
        read: (inout VBReader) throws -> R
    ) throws -> R {
        guard let r = try call(function, room: room, body, read: read) else { throw VBError.noResult(function: function) }
        return r
    }
}

// MARK: - Input slices

/// A string's UTF-8, or no bytes for `nil`.
@inline(__always)
func vbSlice<R>(_ s: String?, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    guard var s else { return try body(nil, 0) }
    return try s.withUTF8 { try body($0.baseAddress, $0.count) }
}

@inline(__always)
func vbSlice<R>(_ d: Data?, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    guard let d else { return try body(nil, 0) }
    return try d.withUnsafeBytes { try body($0.bindMemory(to: UInt8.self).baseAddress, $0.count) }
}

@inline(__always)
func vbSlice<R>(_ f: VBFrame, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    try withExtendedLifetime(f) { try body(UnsafePointer(f.bytes), f.count) }
}

// MARK: - Framing

/// Writes the seam's framing: the twin of vb-kit's `Frame`. Its memory is
/// wiped when it grows and when it goes.
final class VBFrame {
    fileprivate(set) var bytes: UnsafeMutablePointer<UInt8>
    fileprivate(set) var count = 0
    private var capacity: Int

    init(capacity: Int = 256) {
        self.capacity = capacity
        bytes = .allocate(capacity: capacity)
    }

    deinit {
        vbWipe(bytes, count)
        bytes.deallocate()
    }

    var data: Data { Data(bytes: bytes, count: count) }

    /// The bytes written so far, handed over without a copy: they are wiped
    /// when the last `Data` that shares them goes. The frame is empty after.
    func handOver() -> Data {
        let n = count, room = capacity
        let d = Data(bytesNoCopy: bytes, count: n, deallocator: .custom { p, _ in
            vbWipe(p, n)
            p.deallocate()
        })
        bytes = .allocate(capacity: room)
        count = 0
        return d
    }

    @inline(__always)
    private func room(_ n: Int) -> UnsafeMutableRawPointer {
        if capacity - count < n { grow(n) }
        defer { count += n }
        return UnsafeMutableRawPointer(bytes + count)
    }

    private func grow(_ n: Int) {
        let bigger = max(capacity * 2, count + n)
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: bigger)
        p.update(from: bytes, count: count)
        vbWipe(bytes, count)
        bytes.deallocate()
        bytes = p
        capacity = bigger
    }

    private func integer<T: FixedWidthInteger>(_ v: T) {
        room(MemoryLayout<T>.size).storeBytes(of: v.littleEndian, as: T.self)
    }

    func u8(_ v: UInt8) { integer(v) }
    func u32(_ v: UInt32) { integer(v) }
    func u64(_ v: UInt64) { integer(v) }
    func bool(_ v: Bool) { integer(v ? 1 : 0 as UInt8) }
    func f32(_ v: Float) { integer(v.bitPattern) }
    func f64(_ v: Double) { integer(v.bitPattern) }

    private func length(_ n: Int) throws {
        guard let n = UInt32(exactly: n) else { throw VBError.inputTooLarge }
        u32(n)
    }

    private func raw(_ p: UnsafeRawPointer?, _ n: Int) {
        if n > 0, let p { room(n).copyMemory(from: p, byteCount: n) }
    }

    func string(_ v: String) throws {
        var v = v
        try v.withUTF8 {
            try length($0.count)
            raw($0.baseAddress, $0.count)
        }
    }

    func bytes(_ v: Data) throws {
        try length(v.count)
        restBytes(v)
    }

    func restString(_ v: String) {
        var v = v
        v.withUTF8 { raw($0.baseAddress, $0.count) }
    }

    func restBytes(_ v: Data) { v.withUnsafeBytes { raw($0.baseAddress, $0.count) } }

    func list<T>(_ v: [T], _ item: (T) throws -> Void) throws {
        try length(v.count)
        for x in v { try item(x) }
    }

    /// In whatever order the dictionary has: the other side sorts.
    func map<K, V>(_ v: [K: V], _ item: (K, V) throws -> Void) throws {
        try length(v.count)
        for (k, x) in v { try item(k, x) }
    }

    func optional<T>(_ v: T?, _ item: (T) throws -> Void) throws {
        u8(v == nil ? 0 : 1)
        if let v { try item(v) }
    }
}

/// Reads what `VBFrame` wrote: the twin of vb-kit's `Reader`. Valid only
/// inside the closure it is given to.
struct VBReader {
    private let src: UnsafeRawBufferPointer
    private var at = 0

    init(_ src: UnsafeRawBufferPointer) { self.src = src }

    var remaining: Int { src.count - at }

    func finish() throws { if remaining != 0 { throw VBMalformed() } }

    private mutating func raw(_ n: Int) throws -> UnsafeRawBufferPointer {
        guard n <= remaining else { throw VBMalformed() }
        defer { at += n }
        return UnsafeRawBufferPointer(rebasing: src[at..<at + n])
    }

    private mutating func integer<T: FixedWidthInteger>(_: T.Type) throws -> T {
        T(littleEndian: try raw(MemoryLayout<T>.size).loadUnaligned(as: T.self))
    }

    mutating func u8() throws -> UInt8 { try integer(UInt8.self) }
    mutating func u32() throws -> UInt32 { try integer(UInt32.self) }
    mutating func u64() throws -> UInt64 { try integer(UInt64.self) }
    mutating func f32() throws -> Float { Float(bitPattern: try u32()) }
    mutating func f64() throws -> Double { Double(bitPattern: try u64()) }

    mutating func bool() throws -> Bool {
        let v = try u8()
        guard v <= 1 else { throw VBMalformed() }
        return v == 1
    }

    private func text(_ b: UnsafeRawBufferPointer) throws -> String {
        var s = String(decoding: b, as: UTF8.self)
        // `decoding` repairs what is not UTF-8: then the bytes differ.
        let same = s.withUTF8 { $0.count == b.count && (b.isEmpty || memcmp($0.baseAddress!, b.baseAddress!, b.count) == 0) }
        guard same else { throw VBMalformed() }
        return s
    }

    mutating func string() throws -> String { try text(raw(Int(try u32()))) }
    mutating func bytes() throws -> Data { Data(try raw(Int(try u32()))) }
    mutating func restString() throws -> String { try text(raw(remaining)) }
    mutating func restBytes() throws -> Data { Data(try raw(remaining)) }

    mutating func list<T>(_ item: (inout VBReader) throws -> T) throws -> [T] {
        let n = Int(try u32())
        // An item is at least one byte: a wrong count must not allocate.
        guard n <= remaining else { throw VBMalformed() }
        var v: [T] = []
        v.reserveCapacity(n)
        for _ in 0..<n { v.append(try item(&self)) }
        return v
    }

    /// A key that is there twice is malformed.
    mutating func map<K: Hashable, V>(_ key: (inout VBReader) throws -> K, _ item: (inout VBReader) throws -> V) throws -> [K: V] {
        let n = Int(try u32())
        guard n <= remaining else { throw VBMalformed() }
        var v: [K: V] = [:]
        v.reserveCapacity(n)
        for _ in 0..<n {
            let k = try key(&self)
            guard v.updateValue(try item(&self), forKey: k) == nil else { throw VBMalformed() }
        }
        return v
    }

    mutating func optional<T>(_ item: (inout VBReader) throws -> T) throws -> T? {
        try bool() ? try item(&self) : nil
    }

    /// An optional whose value is there (as zero) even for none.
    mutating func optionalFixed<T>(_ item: (inout VBReader) throws -> T) throws -> T? {
        let some = try bool()
        let v = try item(&self)
        return some ? v : nil
    }
}

