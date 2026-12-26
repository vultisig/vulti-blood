// WRITTEN AND READ ONLY, NEVER COMPILED (../README.md).
//
// vulti-ffi's objects, held by Blood. Swift has the object's number; what it
// holds stays in the library (mac/blood-ffi/held.blood). Each class here is a
// subclass of the core's own, made with its `noHandle` and with every method
// overridden, so the app keeps its types.
//
// SUCH AN OBJECT MUST NOT BE GIVEN TO A FUNCTION THE RUST ANSWERS: there is no
// Rust object behind it, and the binding stops the app. So all the functions
// that take a kind of object move to Blood together, or none.
#if VULTI_BLOOD
import Foundation

/// One object of the library's: its number, and a lock, as the library refuses
/// a second caller instead of making it wait. Ended once, by `close` or when
/// nothing refers to it any more; what it held is wiped then.
final class BloodObject: @unchecked Sendable {
    private let lock = NSLock()
    private var number: UInt64?
    private let kind: StaticString

    init(_ number: UInt64, kind: StaticString) { self.number = number; self.kind = kind }

    /// `nil` when it was ended. After a trap in `body` the library has lost the
    /// object: it answers no call, cannot be ended, and was NOT wiped. The
    /// number is dropped, and every later call gives `nil`.
    func use<T>(_ body: (UInt64) throws -> T) throws -> T? {
        lock.lock(); defer { lock.unlock() }
        guard let n = number else { return nil }
        do { return try body(n) } catch let trap as VBTrap {
            number = nil
            Log.net("blood: \(kind) is lost, code \(trap.code)")
            throw trap
        }
    }

    func close() {
        lock.lock(); defer { lock.unlock() }
        guard let n = number else { return }
        number = nil
        if (try? VBMac.objectEnd(object: n)) != true { Log.net("blood: \(kind) could not be ended") }
    }

    deinit { close() }
}

// MARK: importing logins

public final class BloodLoginImport: LoginImport, @unchecked Sendable {
    private let object: BloodObject
    /// They do not change, and are asked for after the logins are gone.
    private let held: LoginImportCounts

    /// `nil`, and the object ended, when it does not answer.
    init?(number: UInt64) {
        let o = BloodObject(number, kind: "LoginImport")
        guard let c = try? o.use({ try VBMac.loginImportCounts(import: $0) }) else { o.close(); return nil }
        object = o
        held = LoginImportCounts(new: c.new, duplicates: c.duplicates, repeated: c.repeated, unusable: c.unusable, noPasswords: c.noPasswords)
        super.init(noHandle: .init())
    }

    @available(*, unavailable)
    required init(unsafeFromHandle handle: UInt64) { fatalError("a Rust object") }

    public override func counts() -> LoginImportCounts { held }

    /// Lost is as wiped: nothing to list.
    public override func listed(most: UInt32) -> [ListedLogin] {
        ((try? object.use { try VBMac.loginImportListed(import: $0, most: most) }) ?? []).map { ListedLogin(host: $0.host, username: $0.username) }
    }

    /// The Rust cannot answer in Blood's place: the logins are here alone. A
    /// failed call throws, and nothing is saved.
    public override func toSave(existing: [Entry]) throws -> [Entry] {
        do {
            guard let all = try object.use({ try VBMac.loginImportToSave(import: $0, existing: existing.map { toBlood($0) }) }) else { throw VultiError.NotFound }
            return all.map { toApp($0) }
        } catch let e as VBMac.MacError {
            throw VultiError(e)
        } catch let e as VultiError {
            throw e
        } catch {
            Log.net("blood: toSave failed")
            throw VultiError.Other(reason: "the import could not be read")
        }
    }

    /// The logins go. The counts stay, here.
    public override func wipe() { object.close() }
}

public func planPasswordImport(data: Data, existing: [Entry], now: UInt64) throws -> LoginImport {
    if BloodCore.usable {
        do {
            let n = try VBMac.planPasswordImport(data: data, existing: existing.map { toBlood($0) }, now: now)
            if let p = BloodLoginImport(number: n) { return p }
        } catch let e as VBMac.LoginImportError {
            switch e {
            case .notText: throw LoginImportError.NotText
            case .noColumns: throw LoginImportError.NoColumns
            case .empty: throw LoginImportError.Empty
            case .tooLarge: throw LoginImportError.TooLarge
            }
        } catch { Log.net("blood: planPasswordImport failed") }
    }
    return try rustPlanPasswordImport(data: data, existing: existing, now: now)
}

public func planImportRows(rows: [LoginImportRow], existing: [Entry], now: UInt64) -> LoginImport {
    if BloodCore.usable,
       let n = try? VBMac.planImportRows(
           rows: rows.map { .init(title: $0.title, url: $0.url, username: $0.username, password: $0.password, notes: $0.notes, otp: $0.otp) },
           existing: existing.map { toBlood($0) }, now: now),
       let p = BloodLoginImport(number: n) { return p }
    return rustPlanImportRows(rows: rows, existing: existing, now: now)
}
#endif
