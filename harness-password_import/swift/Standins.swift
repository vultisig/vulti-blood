// Stand-ins for what PasswordImport.swift, and the pieces build-runners.sh
// takes out of QuickTier.swift, EntryList.swift, VaultOps.swift and Wire.swift,
// use of the UniFFI bindings and of Words.swift. The functions call the real
// vulti-core at the pin through a plain C signature (../src/core_c.rs).
import Foundation

/// The binding's Entry with the fields the import names; `file` is only nil or not.
struct Entry {
    var id: String, host: String, username: String, password: String, notes: String, quick: Bool
    var createdAt: UInt64, updatedAt: UInt64, deleted: Bool
    var file: Bool?
    var totp: Totp?
    var loginUrl: String?
    var label = ""
}

/// The binding's Totp without `piece`, `alone` and `fixed`, which no import sets.
struct Totp { var secret: String, issuer: String, account: String, digits: UInt32, period: UInt32, algorithm: UInt32 }

struct VultiError: Error {}

/// English: the tests compare which error, not its words.
func tr(_ en: String) -> String { en }

@_silgen_name("vb_pi_normalize_host")
private func cNormalizeHost(_ a: UnsafePointer<UInt8>, _ an: Int, _ out: UnsafeMutablePointer<UInt8>, _ cap: Int) -> Int32
@_silgen_name("vb_pi_normalize_login_url")
private func cNormalizeLoginUrl(_ a: UnsafePointer<UInt8>, _ an: Int, _ b: UnsafePointer<UInt8>, _ bn: Int, _ out: UnsafeMutablePointer<UInt8>, _ cap: Int) -> Int32
@_silgen_name("vb_pi_parse_otpauth")
private func cParseOtpauth(_ a: UnsafePointer<UInt8>, _ an: Int, _ out: UnsafeMutablePointer<UInt8>, _ cap: Int) -> Int32
@_silgen_name("vb_pi_totp_from_secret")
private func cTotpFromSecret(_ a: UnsafePointer<UInt8>, _ an: Int, _ b: UnsafePointer<UInt8>, _ bn: Int, _ c: UnsafePointer<UInt8>, _ cn: Int, _ out: UnsafeMutablePointer<UInt8>, _ cap: Int) -> Int32

private func call(_ f: (UnsafeMutablePointer<UInt8>, Int) -> Int32) -> [UInt8]? {
    var out = [UInt8](repeating: 0, count: 512)
    while true {
        let n = f(&out, out.count)
        if n > 0 { return Array(out[..<Int(n)]) }
        if n != -2 { return nil }
        out = [UInt8](repeating: 0, count: out.count * 4)
    }
}

func normalizeHost(host: String) throws -> String {
    let a = Array(host.utf8)
    guard let r = call({ cNormalizeHost(a, a.count, $0, $1) }) else { throw VultiError() }
    return String(decoding: r, as: UTF8.self)
}

func normalizeLoginUrl(address: String, site: String) -> String? {
    let a = Array(address.utf8), b = Array(site.utf8)
    return call { cNormalizeLoginUrl(a, a.count, b, b.count, $0, $1) }.map { String(decoding: $0, as: UTF8.self) }
}

func parseOtpauth(uri: String) throws -> Totp {
    let a = Array(uri.utf8)
    guard let r = call({ cParseOtpauth(a, a.count, $0, $1) }) else { throw VultiError() }
    return totp(r)
}

func totpFromSecret(secret: String, issuer: String, account: String) throws -> Totp {
    let a = Array(secret.utf8), b = Array(issuer.utf8), c = Array(account.utf8)
    guard let r = call({ cTotpFromSecret(a, a.count, b, b.count, c, c.count, $0, $1) }) else { throw VultiError() }
    return totp(r)
}

private func totp(_ frame: [UInt8]) -> Totp {
    var r = In(frame)
    return Totp(secret: r.str(), issuer: r.str(), account: r.str(), digits: r.u32(), period: r.u32(), algorithm: r.u32())
}
