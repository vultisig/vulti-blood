// The golden vectors through the generated Swift: `vbAnswer` (vbgen answers)
// is every function of the schemas. A schema that no longer says what the seam
// does either takes an input otherwise or not at all, reads another answer, or
// refuses the right one: each fails here. See check-vectors.sh.

import Foundation

struct NotExpressible: Error {}
struct NoSuchFunction: Error {}

func hex(_ s: String) -> Data {
    var d = Data(capacity: s.utf8.count / 2)
    var hi: UInt8 = 0
    for (i, c) in s.utf8.enumerated() {
        let v = c < 58 ? c - 48 : c - 87
        if i % 2 == 0 { hi = v << 4 } else { d.append(hi | v) }
    }
    return d
}

func parse<T>(_ d: Data, _ read: (inout VBReader) throws -> T) throws -> T {
    try d.withUnsafeBytes {
        var r = VBReader($0)
        do {
            let v = try read(&r)
            try r.finish()
            return v
        } catch is VBMalformed { throw NotExpressible() }
    }
}

func text(_ d: Data) throws -> String { try parse(d) { try $0.restString() } }

func scalar<T: FixedWidthInteger>(_ s: String) throws -> T {
    guard let v = T(s) else { throw NotExpressible() }
    return v
}
func scalarU8(_ s: String) throws -> UInt8 { try scalar(s) }
func scalarU32(_ s: String) throws -> UInt32 { try scalar(s) }
func scalarU64(_ s: String) throws -> UInt64 { try scalar(s) }
func scalarF64(_ s: String) throws -> Double { Double(bitPattern: try scalar(s)) }
func scalarF32(_ s: String) throws -> Float { Float(bitPattern: try scalar(s)) }
func scalarBool(_ s: String) throws -> Bool {
    guard s == "0" || s == "1" else { throw NotExpressible() }
    return s == "1"
}

/// Cases that have a result though the types cannot say their input, and why.
/// Exactly this many: one more is a schema that has fallen behind.
let unsaid = CommandLine.arguments.dropFirst(2).reduce(into: [String: Int]()) { d, a in
    let p = a.split(separator: "=")
    d[String(p[0])] = Int(p[1])!
}

struct Count { var right = 0, wrong = 0, none = 0, lost = 0, skipped = 0 }
var counts: [String: Count] = [:]
var said = 0

func wrong(_ symbol: String, _ line: Int, _ what: String) {
    counts[symbol, default: Count()].wrong += 1
    said += 1
    // Never the bytes: a case may look like a secret.
    if said <= 20 { print("FAIL \(symbol), case \(line): \(what)") }
}

let all = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
for (i, line) in all.split(separator: "\n").enumerated() {
    let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    let want = f.last! == "-" ? nil : hex(f.last!)
    do {
        let got: Data?
        do { got = try vbAnswer(f[0], Array(f[1..<f.count - 1])) } catch VBError.noResult { got = nil }
        if got == want {
            counts[f[0], default: Count()].right += 1
            if want == nil { counts[f[0]]!.none += 1 }
        } else if let got, let want {
            let at = zip(got, want).enumerated().first { $1.0 != $1.1 }?.offset ?? min(got.count, want.count)
            wrong(f[0], i + 1, "\(got.count) bytes, not \(want.count), apart from byte \(at)")
        } else {
            wrong(f[0], i + 1, got == nil ? "no result, where there is one" : "a result, where there is none")
        }
    } catch is NotExpressible {
        if want == nil { counts[f[0], default: Count()].skipped += 1 } else { counts[f[0], default: Count()].lost += 1 }
    } catch {
        wrong(f[0], i + 1, "\(error)")
    }
}

var bad = counts.values.reduce(0) { $0 + $1.wrong }
for s in vbSymbols.sorted() {
    let c = counts[s] ?? Count(), known = unsaid[s] ?? 0
    var line = "  \(s): \(c.right) right (\(c.none) with no result), \(c.skipped) bad inputs the types refuse"
    if c.wrong > 0 { line += ", \(c.wrong) WRONG" }
    if known < 0 {
        // Said to have no vectors.
        line = "  \(s): no vectors"
        if counts[s] != nil { line += "; FAIL but it has some"; bad += 1 }
        print(line)
        continue
    }
    if c.lost != known {
        line += "; FAIL \(c.lost) with a result (\(known) known) whose input the schema does not take"
        bad += 1
    } else if known > 0 { line += ", \(known) known ones with a result" }
    if c.right == 0 {
        line += "; FAIL no case ran"
        bad += 1
    }
    print(line)
}
for s in counts.keys where !vbSymbols.contains(s) {
    print("  \(s): FAIL not in a schema")
    bad += 1
}
let ran = counts.values.reduce(0) { $0 + $1.right }
print(bad == 0 ? "vectors: \(ran) cases of \(counts.count) functions, all right" : "vectors: FAILED")
exit(bad == 0 ? 0 : 1)
