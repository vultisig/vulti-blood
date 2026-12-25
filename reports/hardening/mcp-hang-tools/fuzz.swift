import Foundation
var g = SystemRandomNumberGenerator()
func n(_ k: Int) -> Int { Int.random(in: 0..<k, using: &g) }
func ws() -> String { n(4) == 0 ? [" ", "\t", "\r", "\n", "  "][n(5)] : "" }
func str() -> String { "\"" + (0..<n(5)).map { _ in ["a", "id", "\\\"", "\\\\", "{", "}", "[", "]", ",", ":", "é", "\\u0041", "\\n"][n(13)] }.joined() + "\"" }
func key() -> String { [#""id""#, #""id""#, #""\u0069d""#, #""i\u0064""#, #""ID""#, #""idx""#, str(), str()][n(8)] }
func val(_ d: Int) -> String {
    switch n(d > 3 ? 5 : 7) {
    case 0: return ["0", "7", "-1e999", "0.10", "123456789012345678901234567890"][n(5)]
    case 1: return ["true", "false", "null"][n(3)]
    case 2, 3, 4: return str()
    case 5: return obj(d + 1)
    default: return "[" + ws() + (0..<n(4)).map { _ in val(d + 1) + ws() }.joined(separator: "," + ws()) + "]"
    }
}
func obj(_ d: Int) -> String { "{" + ws() + (0..<n(5)).map { _ in key() + ws() + ":" + ws() + val(d) + ws() }.joined(separator: "," + ws()) + "}" }
var out = Data(), bad = 0, found = 0, broken = 0, notJSON = 0
for k in 0..<1_000_000 {
    var d = Data((ws() + obj(0) + ws()).utf8)
    let damaged = k % 3 == 0
    if damaged { for _ in 0...n(2) where !d.isEmpty { let i = n(d.count); if n(2) == 0 { d.remove(at: i) } else { d[i] = [0x22, 0x5C, 0x7B, 0x7D, 0x5B, 0x5D, 0x2C, 0x3A, 0xFF, 0x30][n(10)] }; d = Data(d) } }
    func run(_ cut: Bool) -> Data? { let p = PassingId(); d.withUnsafeBytes { b in var i = 0; while i < b.count { let j = cut ? min(b.count, i + 1 + n(9)) : b.count; p.read(UnsafeRawBufferPointer(rebasing: b[i..<j])); i = j } }; return p.id }
    let a = run(true), whole = run(false)
    let isObject = d.withUnsafeBytes { ((try? JSONSerialization.jsonObject(with: Data($0))) as? [String: Any]) != nil }
    let want = d.withUnsafeBytes { b in RawJSON.requestId(b).map { Data(b[$0]) } }
    if a != whole || a != want { bad += 1; if bad < 6 { print(String(decoding: d, as: UTF8.self)) } }
    if want != nil { found += 1 }
    if damaged { broken += 1; if !isObject { notJSON += 1 } }
    if k < 200_000, !d.contains(0x0A) { out.append(d); out.append(0x0A) }
}
try! out.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("1000000 messages: \(bad) differ; \(found) with an id; \(broken) damaged, \(notJSON) of them no JSON")
