import Foundation
func normalizeHost(host: String) throws -> String { host }
enum Sites {
    /// The name part of a lookup host, as the core's name slots use it:
    /// "northbank.com.au" -> "northbank", "northbank" -> "northbank". nil for an IP
    /// address.
    static func siteName(_ host: String) -> String? {
        isAddress(host) ? nil : firstPart(host)
    }

    // A site is read by code point, never by visible character, in which a
    // dot and a mark after it are one: Kotlin (`withoutWww`, `rootName` in
    // engine/ListModel.kt) and the core read it so.

    /// Whether `c` is in `host`.
    static func has(_ host: String, _ c: Unicode.Scalar) -> Bool { host.unicodeScalars.contains(c) }

    /// An IP address: a colon, or nothing but digits and dots.
    static func isAddress(_ host: String) -> Bool {
        has(host, ":") || host.unicodeScalars.allSatisfy { $0 == "." || ($0.value <= 0xFFFF && $0.properties.generalCategory == .decimalNumber) }
    }

    /// What stands before the first dot, dots at the start aside.
    private static func firstPart(_ host: String) -> String? {
        host.unicodeScalars.split(separator: ".").first.map(String.init)
    }

    /// "https://www.Bank.com:443/login" -> "www.bank.com". Keeps the
    /// hostname only; the quick tier reduces it to the registrable domain.
    static func clean(_ input: String) -> String {
        // By scalar, not by character: a mark after a "/" or an "@" does not hide it.
        var s = Array(lower(trim(input)).unicodeScalars)[...]
        if let i = s.indices.first(where: { s[$0...].starts(with: "://".unicodeScalars) }) { s = s[(i + 3)...] }
        if let i = s.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) { s = s[..<i] }
        if let at = s.lastIndex(of: "@") { s = s[(at + 1)...] }
        func digits(_ p: ArraySlice<Unicode.Scalar>) -> Bool { p.allSatisfy { ("0"..."9").contains($0) } }
        if s.first == "[" {
            // An IPv6 address with a port: the brackets hold the address.
            if let end = s.firstIndex(of: "]"), s[(end + 1)...].first == ":", digits(s[(end + 2)...]) { s = s[...end] }
        } else if s.filter({ $0 == ":" }).count > 1,
                  s.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) || $0 == ":" || $0 == "." }) {
            // A bare IPv6 address: its last part is no port.
        } else if let colon = s.lastIndex(of: ":"), digits(s[(colon + 1)...]) {
            s = s[..<colon]
        }
        return string(s)
    }

    /// `s` as the list compares, groups and searches text: in lower case, a
    /// Greek final sigma as any other.
    static func fold(_ s: String) -> String {
        let l = s.lowercased()
        return l.utf8.contains(0xCF) ? l.replacingOccurrences(of: "ς", with: "σ") : l
    }

    // What an import reads and compares text by. White space, lower case and
    // equality are spelled out here, not left to the language, so that Swift
    // and Kotlin (`Sites` in engine/PasswordImport.kt) answer the same for
    // every text.

    /// Unicode's spaces and line ends, the ASCII separators, and the
    /// invisible U+200B and U+FEFF that spreadsheets and web pages leave
    /// behind.
    static func isSpace(_ c: Unicode.Scalar) -> Bool {
        switch c.value {
        case 0x09...0x0D, 0x1C...0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200B, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: return true
        default: return false
        }
    }

    static func string<S: Sequence>(_ scalars: S) -> String where S.Element == Unicode.Scalar {
        var v = String.UnicodeScalarView()
        v.append(contentsOf: scalars)
        return String(v)
    }

    /// `s` without the white space at its ends.
    static func trim(_ s: String) -> String {
        let u = s.unicodeScalars
        guard let a = u.firstIndex(where: { !isSpace($0) }), let b = u.lastIndex(where: { !isSpace($0) }) else { return "" }
        return String(u[a...b])
    }

    /// `s` in lower case, letter by letter: Latin, Greek, Cyrillic and
    /// Armenian, whose letters no longer change between Unicode versions. A
    /// Greek capital sigma is always σ, as in a site's address.
    static func lower(_ s: String) -> String {
        if s.utf8.allSatisfy({ $0 < 0x80 }) { return s.lowercased() }
        var v = String.UnicodeScalarView()
        for c in s.unicodeScalars {
            switch c.value {
            case 0..<0x590, 0x1E00...0x1FFF, 0xFF21...0xFF3A: v.append(contentsOf: c.properties.lowercaseMapping.unicodeScalars)
            default: v.append(c)
            }
        }
        return String(v)
    }

    /// One login, by site and username, for a Set or a Dictionary: as bytes,
    /// since two Swift strings are equal when they only look the same, and a
    /// site takes a composed é and an e with an accent as two usernames.
    static func loginKey(_ site: String, _ username: String) -> Data { Data((site + "\u{0}" + username).utf8) }

    /// What a login's site is stored as: `clean`, without a leading
    /// "www." ("https://www.bank.com/login" -> "bank.com").
    static func site(_ input: String) -> String { withoutWww(clean(input)) }

    /// A site without a leading "www." (what a new login is stored as, and
    /// what an import tells duplicates by). "www.com" stays as it is.
    static func withoutWww(_ host: String) -> String {
        let u = host.unicodeScalars, rest = u.dropFirst(4)
        guard u.count > 4, u.prefix(3).allSatisfy({ $0 == "w" || $0 == "W" }), u.dropFirst(3).first == ".", rest.contains(".") else { return host }
        return String(rest)
    }

    private static let roots = RootCache()

    /// A stored site as the list names, sorts and groups it: its
    /// registrable domain (the core's `normalizeHost`, by the public suffix
    /// list), so "beta.foreflight.com" is "foreflight.com", under F, with
    /// the site's other logins. Anything that is not a domain (an address,
    /// "localhost") is shown without a leading "www.".
    static func shown(_ host: String) -> String {
        if host.isEmpty { return host }
        if let r = roots.get(host) { return r }
        let root = (try? normalizeHost(host: host)) ?? withoutWww(host)
        roots.set(host, root)
        return root
    }

    /// What search matches a login's site by: its root name, the
    /// registrable domain without its public suffix ("beta.foreflight.com"
    /// -> "foreflight", "login.bbc.co.uk" -> "bbc"), so neither a subdomain
    /// nor ".com" finds it. An address or "localhost" is matched whole.
    static func rootName(_ host: String) -> String {
        let r = fold(shown(host))
        return isAddress(r) ? r : firstPart(r) ?? r
    }

    /// True for a bare site name ("github"), false for a host or address.
    static func isBareName(_ asked: String) -> Bool {
        let c = clean(asked)
        return !c.isEmpty && !has(c, ".") && !has(c, ":")
    }

    /// What Add is prefilled with after "None found": a bare name gets
    /// ".com", to be corrected in the form.
    static func fullSite(_ asked: String) -> String {
        isBareName(asked) ? clean(asked) + ".com" : asked
    }

    /// The quick-tier lookup key, or nil if `input` is not a site.
    static func lookupHost(_ input: String) -> String? {
        let c = clean(input)
        guard !c.isEmpty else { return nil }
        return try? normalizeHost(host: c)
    }
}

/// `Sites.shown` answers, so sorting a long list asks the core once per site.
/// By bytes: two Swift strings are equal when they only look the same, and
/// one site would get the other's answer.
private final class RootCache: @unchecked Sendable {
    private let lock = NSLock()
    private var map: [Data: String] = [:]
    func get(_ k: String) -> String? { let k = Data(k.utf8); return lock.withLock { map[k] } }
    func set(_ k: String, _ v: String) {
        let k = Data(k.utf8)
        lock.withLock {
            if map.count > 50_000 { map.removeAll() }
            map[k] = v
        }
    }
}
while let l = readLine() { let c = Sites.clean(l); print(c.isEmpty ? " {1}nil" : c) }
