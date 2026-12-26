// WRITTEN AND READ ONLY, NEVER COMPILED (../README.md).
//
// vulti-ffi's functions answered by Blood, for the Mac app's targets, built with
// VULTI_BLOOD. They have the names and types the app calls, so no call changes;
// the core's own are rustTotpCode and so on (make-room.py). Most are in
// BloodBridge.swift, written by bridge.py; here are the ones that differ.
//
// Blood's error is thrown as the core's would be. When the call itself fails (a
// trap, a frame that does not read, a library of another version) the Rust core
// answers and the function's name is logged, never what it was given.
#if VULTI_BLOOD
import Foundation

enum BloodCore {
    /// The schema's number that this file is written for.
    private static let interface: UInt32 = 2
    static let usable: Bool = {
        let there = try? VBMac.interfaceVersion()
        if there != interface { Log.net("blood: the library has interface \(there.map(String.init) ?? "none"), not \(interface)") }
        return there == interface
    }()

    /// `body`'s answer, or `rust`'s when the call failed.
    static func answer<T>(_ name: StaticString, _ body: () throws -> T, else rust: () throws -> T) throws -> T {
        guard usable else { return try rust() }
        do { return try body() } catch let e as VBMac.MacError {
            throw VultiError(e)
        } catch let trap as VBTrap {
            Log.net("blood: \(name) trapped, code \(trap.code)")
        } catch {
            Log.net("blood: \(name) failed")
        }
        return try rust()
    }

    /// The same for a function that cannot fail. Rust's own is not one that throws.
    static func answer<T>(_ name: StaticString, _ body: () throws -> T, orElse rust: () -> T) -> T {
        guard usable else { return rust() }
        do { return try body() } catch let trap as VBTrap {
            Log.net("blood: \(name) trapped, code \(trap.code)")
        } catch {
            Log.net("blood: \(name) failed")
        }
        return rust()
    }
}

// The app's Entry, by a name that VBMac does not have: in an extension of a type
// of VBMac's a bare `Entry` could be read as either.
private typealias AppEntry = Entry

extension VultiError {
    init(_ e: VBMac.MacError) {
        switch e {
        case .malformed(let reason): self = .Malformed(reason: reason)
        case .needsSecondDevice: self = .NeedsSecondDevice
        case .notFound: self = .NotFound
        case .notEnoughDevices: self = .NotEnoughDevices
        case .badPeer(let device, let reason): self = .BadPeer(device: device, reason: reason)
        case .deviceKey(let reason): self = .DeviceKey(reason: reason)
        case .unknownDevice: self = .UnknownDevice
        case .handshakeFailed: self = .HandshakeFailed
        case .staleShare: self = .StaleShare
        case .other(let reason): self = .Other(reason: reason)
        }
    }
}

private extension VBMac.HealthEntry {
    /// Notes, keys, files and earlier passwords are not sent, only whether there is one.
    init(_ e: AppEntry) {
        self.init(id: e.id, host: e.host, username: e.username, password: e.password, createdAt: e.createdAt, updatedAt: e.updatedAt,
                  deleted: e.deleted, retiredAt: e.retiredAt, file: e.file != nil, totp: e.totp != nil || e.ownerCode,
                  secondFactor: e.secondFactor != nil, replacedAt: e.passwordHistory.first?.replacedAt)
    }
}

/// `Item.fields`: a dictionary for the app, by key for Blood.
func bloodFields(_ f: [String: String]) -> [VBMac.ItemField] { f.sorted { $0.key < $1.key }.map { .init(key: $0.key, value: $0.value) } }
func appFields(_ f: [VBMac.ItemField]) -> [String: String] { Dictionary(f.map { ($0.key, $0.value) }, uniquingKeysWith: { $1 }) }

// MARK: password health

public func passwordHealth(entries: [Entry], now: UInt64, ranges: [String: String], usage: [UsageRecord] = []) -> PasswordHealth {
    BloodCore.answer("passwordHealth", {
        let r = try VBMac.passwordHealth(entries: entries.map { .init($0) }, now: now,
                                         ranges: ranges.map { .init(prefix: $0.key, reply: $0.value) }, usage: usage.map(\.notes))
        return PasswordHealth(
            logins: r.logins.map {
                LoginHealth(id: $0.id, reused: $0.reused, weak: $0.weak, noTotp: $0.noTotp, old: $0.old, breaches: $0.breaches,
                            uses: $0.uses, unusedSince: $0.unusedSince)
            },
            reused: r.reused, weak: r.weak, noTotp: r.noTotp, old: r.old, breached: r.breached, unused: r.unused,
            checked: r.checked, atRisk: r.atRisk)
    }, orElse: { rustPasswordHealth(entries: entries, now: now, ranges: ranges, usage: usage) })
}

public func breachPrefixes(entries: [Entry]) -> [String] {
    BloodCore.answer("breachPrefixes", { try VBMac.breachPrefixes(entries: entries.map { .init($0) }) }, orElse: { rustBreachPrefixes(entries: entries) })
}

// MARK: IDs

/// Blood has no clock here: the time goes over, whole seconds since 1970 as the core reads them.
public func idFromText(lines: [String]) -> Item? {
    BloodCore.answer("idFromText", {
        try VBMac.idFromText(lines: lines, now: UInt64(max(0, Date().timeIntervalSince1970))).map { toApp($0) }
    }, orElse: { rustIdFromText(lines: lines) })
}

// MARK: held saves and uses

/// Only what decides goes over: no notes, no name.
public func pendingPassword(save: PendingSave, current: Entry) -> PendingPassword {
    BloodCore.answer("pendingPassword", {
        try toApp(VBMac.pendingPassword(saved: save.password, keepsPassword: save.keepsPassword, savedAt: save.savedAt,
                                        current: current.password, history: current.passwordHistory.map { toBlood($0) }))
    }, orElse: { rustPendingPassword(save: save, current: current) })
}

public func usageLine(usage: EntryUsage, devices: [DeviceSeen]) -> String? {
    BloodCore.answer("usageLine", {
        try VBMac.usageLine(total: usage.total, byDevice: usage.devices.map { toBlood($0) }, names: devices.map { .init(id: $0.id, name: $0.name) })
    }, orElse: { rustUsageLine(usage: usage, devices: devices) })
}

// MARK: the device's key between two halves

/// The Rust is asked only before the device's key was: nobody confirms twice.
public func openEnrollPart(key: DeviceKeyProvider, ownKey: Data, sealed: Data) throws -> Data {
    guard BloodCore.usable else { return try rustOpenEnrollPart(key: key, ownKey: ownKey, sealed: sealed) }
    let point: Data
    do { point = try VBMac.openEnrollPartBegin(ownKey: ownKey, sealed: sealed) } catch let e as VBMac.MacError {
        throw VultiError(e)
    } catch {
        Log.net("blood: openEnrollPartBegin failed")
        return try rustOpenEnrollPart(key: key, ownKey: ownKey, sealed: sealed)
    }
    let shared = try bloodDeviceKey(key, point)
    do { return try VBMac.openEnrollPartFinish(ownKey: ownKey, sealed: sealed, sharedSecret: shared) } catch let e as VBMac.MacError {
        throw VultiError(e)
    } catch {
        Log.net("blood: openEnrollPartFinish failed")
        throw VultiError.Other(reason: "Vulti stopped a step that went wrong. Try again.")
    }
}

/// What the core makes of a device key that refuses: `deviceKey`, with the text of the key's own error.
func bloodDeviceKey(_ key: DeviceKeyProvider, _ point: Data) throws -> Data {
    do { return try key.ecdh(peerPublicKey: point) } catch let e as VultiError {
        throw VultiError.DeviceKey(reason: coreText(e))
    } catch { throw VultiError.DeviceKey(reason: "device key: \(error)") }
}

/// `VultiError` as vulti-ffi's Display writes it (lib.rs 50 to 81).
private func coreText(_ e: VultiError) -> String {
    switch e {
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
#endif
