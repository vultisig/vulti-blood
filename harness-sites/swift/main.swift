// The Swift runner: `Sites` and `EntryList.rootKey`, as shipped, over a file
// of texts. Formats: ../src/lib.rs.
import Foundation

struct VultiError: Error {}
@_silgen_name("vb_sites_normalize_host")
private func cNormalizeHost(_ a: UnsafePointer<UInt8>, _ an: Int, _ out: UnsafeMutablePointer<UInt8>, _ cap: Int) -> Int32

/// The binding's: vulti-core's own at the apps' commit (../src/core_c.rs).
func normalizeHost(host: String) throws -> String {
    let a = Array(host.utf8)
    var out = [UInt8](repeating: 0, count: 256) // a host is 253 bytes at most
    let n = cNormalizeHost(a, a.count, &out, out.count)
    if n < 0 { throw VultiError() }
    return String(decoding: out[..<Int(n)], as: UTF8.self)
}

let input = [UInt8](try! Data(contentsOf: URL(filePath: CommandLine.arguments[1])))
var out: [UInt8] = []
func u32(_ v: UInt32) { for s in [0, 8, 16, 24] as [UInt32] { out.append(UInt8(truncatingIfNeeded: v >> s)) } }
func put(_ v: String?) { if let v { let x = Array(v.utf8); u32(UInt32(x.count)); out += x } else { u32(.max) } }
/// What only Kotlin has.
func none() { u32(.max - 1) }
var at = 0
while at < input.count {
    let n = Int(input[at]) | Int(input[at + 1]) << 8 | Int(input[at + 2]) << 16 | Int(input[at + 3]) << 24
    let s = String(decoding: input[(at + 4)..<(at + 4 + n)], as: UTF8.self)
    at += 4 + n
    #if RELEASED
    // What a released app stores for a typed address: a new login's site, an
    // edited one's, and one's saved while locked.
    put(Sites.site(s))
    put(Sites.clean(s))
    put(Sites.lookupHost(s))
    #else
    put(Sites.clean(s))
    none()
    put(Sites.lookupHost(s))
    put(Sites.site(s))
    none()
    put(try? normalizeHost(host: s))
    put(Sites.shown(s))
    put(Sites.rootName(s))
    put(EntryList.rootKey(s))
    // As QuickTier's findWithFiles asks for it.
    let q = Sites.isBareName(s) ? Sites.clean(s) : Sites.lookupHost(s)
    put(q?.isEmpty == true ? nil : q)
    none()
    put(Sites.fullSite(s))
    put(Sites.trim(s))
    put(Sites.lower(s))
    put(Sites.fold(s))
    #endif
}
try! Data(out).write(to: URL(filePath: CommandLine.arguments[2]))
