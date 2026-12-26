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
        try VBMac.passwordHealth(entries: entries.map { .init(of: $0) }, now: now, ranges: ranges.map { .init(prefix: $0.key, reply: $0.value) },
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
