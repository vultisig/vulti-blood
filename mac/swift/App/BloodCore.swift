// WRITTEN AND READ ONLY, NEVER COMPILED (../README.md).
//
// Ten of vulti-ffi's functions, answered by Blood: for the Mac app's targets,
// built with VULTI_BLOOD. They have the names and types the app calls, so no
// call changes; the core's own are rustTotpCode and so on (make-room.py).
//
// Blood's error is thrown as the core's would be. When the call itself fails (a
// trap, a frame that does not read, a library of another version) the Rust core
// answers and the function's name is logged, never what it was given.
//
// Not here: parseOtpauth. Blood's reads a Steam link ("encoder=steam") as an
// ordinary code and would show wrong digits; the Rust refuses it. When
// mac/blood-ffi/offers/steam-link.patch is in the port, it belongs here too.
#if VULTI_BLOOD
import Foundation

enum BloodCore {
    /// mac.toml's number that this file is written for.
    private static let interface: UInt32 = 1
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

// The app's own types, by names that VBMac does not have: in an extension of
// VBMac.Totp a bare `Totp` could be read as either.
private typealias AppTotp = Totp
private typealias AppStyle = PasswordStyle
private typealias AppEntry = Entry

private extension VultiError {
    init(_ e: VBMac.MacError) {
        switch e {
        case .malformed(let reason): self = .Malformed(reason: reason)
        case .needsSecondDevice: self = .NeedsSecondDevice
        case .other(let reason): self = .Other(reason: reason)
        }
    }
}

private extension VBMac.PasswordStyle {
    init(_ s: AppStyle) { self.init(words: s.words, digits: s.digits, special: s.special) }
}

private extension VBMac.Totp {
    init(_ t: AppTotp) {
        let a: VBMac.TotpAlgorithm = switch t.algorithm { case .sha1: .sha1; case .sha256: .sha256; case .sha512: .sha512 }
        self.init(secret: t.secret, issuer: t.issuer, account: t.account, digits: t.digits, period: t.period,
                  algorithm: a, piece: t.piece, alone: t.alone, fixed: t.fixed)
    }
}

private extension Totp {
    init(_ t: VBMac.Totp) {
        let a: TotpAlgorithm = switch t.algorithm { case .sha1: .sha1; case .sha256: .sha256; case .sha512: .sha512 }
        self.init(secret: t.secret, issuer: t.issuer, account: t.account, digits: t.digits, period: t.period,
                  algorithm: a, piece: t.piece, alone: t.alone, fixed: t.fixed)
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

// MARK: passwords

public func defaultPasswordStyle() -> PasswordStyle {
    BloodCore.answer("defaultPasswordStyle", {
        let s = try VBMac.defaultPasswordStyle()
        return PasswordStyle(words: s.words, digits: s.digits, special: s.special)
    }, orElse: { rustDefaultPasswordStyle() })
}

public func generatePassword(style: PasswordStyle) throws -> String {
    try BloodCore.answer("generatePassword", { try VBMac.generatePassword(style: .init(style)) }, else: { try rustGeneratePassword(style: style) })
}

public func passwordStrength(style: PasswordStyle) -> String {
    BloodCore.answer("passwordStrength", { try VBMac.passwordStrength(style: .init(style)) }, orElse: { rustPasswordStrength(style: style) })
}

// MARK: one-time codes

public func totpFromSecret(secret: String, issuer: String, account: String) throws -> Totp {
    try BloodCore.answer("totpFromSecret", { Totp(try VBMac.totpFromSecret(secret: secret, issuer: issuer, account: account)) },
                         else: { try rustTotpFromSecret(secret: secret, issuer: issuer, account: account) })
}

public func totpFixedValue(value: String) -> Totp? {
    BloodCore.answer("totpFixedValue", { try VBMac.totpFixedValue(value: value).map { Totp($0) } }, orElse: { rustTotpFixedValue(value: value) })
}

public func totpJoin(mine: Totp, theirs: Totp) throws -> Totp {
    try BloodCore.answer("totpJoin", { Totp(try VBMac.totpJoin(mine: .init(mine), theirs: .init(theirs))) },
                         else: { try rustTotpJoin(mine: mine, theirs: theirs) })
}

public func totpCode(totp: Totp, unixSeconds: UInt64) throws -> TotpCode {
    try BloodCore.answer("totpCode", {
        let c = try VBMac.totpCode(totp: .init(totp), unixSeconds: unixSeconds)
        return TotpCode(code: c.code, period: c.period, secondsRemaining: c.secondsRemaining)
    }, else: { try rustTotpCode(totp: totp, unixSeconds: unixSeconds) })
}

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

public func changePasswordUrl(host: String) -> String? {
    BloodCore.answer("changePasswordUrl", { try VBMac.changePasswordUrl(host: host) }, orElse: { rustChangePasswordUrl(host: host) })
}
#endif
