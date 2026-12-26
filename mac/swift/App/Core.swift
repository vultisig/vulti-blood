// What is by hand of the file that takes UniFFI's place (binding.py): errors, the
// objects the library holds, and the calls whose parameters are not Blood's one to one.
// WRITTEN AND READ ONLY, NEVER COMPILED (../README.md).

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

/// A call that Blood does not have yet.
func missing(_ name: StaticString) -> Never { fatalError("blood: not here yet: \(name)") }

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
