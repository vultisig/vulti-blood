// Every generated function against the golden vectors, and what the runtime
// must do besides: grow, trap, threads. `test <cases.tsv>` or `test bench`.

import CVbCodeImport
import CVbEcho
import CVbGenpass
import CVbLoginPage
import CVbUsage
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)
nonisolated(unsafe) var failures = 0
nonisolated(unsafe) var checks = 0

func expect(_ ok: Bool, _ what: @autoclosure () -> String) {
    checks += 1
    if !ok {
        failures += 1
        if failures <= 20 { print("FAIL \(what())") }
    }
}

func expectError<E: Error & Equatable>(_ want: E, _ what: String, _ body: () throws -> Void) {
    do {
        try body()
        expect(false, "\(what): no error")
    } catch {
        expect(error as? E == want, "\(what): \(error)")
    }
}

func hex(_ s: String) -> Data {
    var d = Data(capacity: s.utf8.count / 2)
    var hi: UInt8 = 0
    for (i, c) in s.utf8.enumerated() {
        let v = c < 58 ? c - 48 : c - 87
        if i % 2 == 0 { hi = v << 4 } else { d.append(hi | v) }
    }
    return d
}

// MARK: Golden vectors

/// An input the typed wrapper cannot say (not UTF-8, a broken frame).
struct NotExpressible: Error {}

func text(_ d: Data) throws -> String {
    guard let s = try? parse(d, { try $0.restString() }) else { throw NotExpressible() }
    return s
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

func frame(_ write: (VBFrame) throws -> Void) rethrows -> Data {
    let w = VBFrame()
    try write(w)
    return w.data
}

func style(_ a: [String]) throws -> VBGenpass.PasswordStyle {
    guard let w = UInt8(a[0]), let d = Int(a[1]), let s = Int(a[2]), d < 2, s < 2 else { throw NotExpressible() }
    return .init(words: w, digits: d == 1, special: s == 1)
}

/// The case through the typed wrapper, and its answer framed again.
func answer(_ symbol: String, _ a: [String]) throws -> Data? {
    func opt(_ s: String?) -> Data { frame { w in w.bool(s != nil); if let s { w.restString(s) } } }
    func codes(_ c: () throws -> VBCodeImport.ImportedCodes) throws -> Data {
        do {
            let c = try c()
            return try frame { w in w.u8(0); try c.write(to: w) }
        } catch let e as VBCodeImport.CodeImportError {
            return Data([e == .notCodeExport ? 1 : e == .encryptedCodeExport ? 2 : 3])
        }
    }
    switch symbol {
    case "vb_genpass_generate_password":
        let r = try VBGenpass.generatePassword(style: style(a), random: hex(a[3]))
        return try frame { try r.write(to: $0) }
    case "vb_genpass_password_bits":
        let r = try VBGenpass.passwordBits(style: style(a))
        return frame { $0.u32(r) }
    case "vb_genpass_crack_times":
        let r = try VBGenpass.crackTimes(style: style(a))
        return try frame { try r.write(to: $0) }
    case "vb_genpass_human_duration":
        return Data(try VBGenpass.humanDuration(secs: Double(bitPattern: UInt64(a[0])!)).utf8)
    case "vb_genpass_strength_line":
        return Data(try VBGenpass.strengthLine(style: style(a)).utf8)
    case "vb_usage_add":
        let own = try parse(hex(a[1])) { try $0.list { try VBUsage.Use(from: &$0) } }
        return try VBUsage.add(prev: a[0].isEmpty ? nil : text(hex(a[0])), own: own, now: UInt64(a[2])!).map { Data($0.utf8) }
    case "vb_usage_entry":
        let records = try parse(hex(a[0])) { try $0.list { try VBUsage.UsageRecord(from: &$0) } }
        let r = try VBUsage.entry(records: records, id: text(hex(a[1])), now: UInt64(a[2])!)
        return try frame { try r.write(to: $0) }
    case "vb_usage_summary":
        let records = try parse(hex(a[0])) { try $0.list { try VBUsage.UsageRecord(from: &$0) } }
        let r = try VBUsage.summary(records: records, now: UInt64(a[1])!)
        return try frame { try r.write(to: $0) }
    case "vb_login_page_normalize":
        return try opt(VBLoginPage.normalize(address: text(hex(a[0])), site: text(hex(a[1]))))
    case "vb_login_page_open":
        return try opt(VBLoginPage.open(host: text(hex(a[0])), loginUrl: a[1].isEmpty ? nil : text(hex(a[1]))))
    case "vb_login_page_of_proposal":
        return try opt(VBLoginPage.ofProposal(
            loginUrl: text(hex(a[0])), host: text(hex(a[1])),
            site: a[2].isEmpty ? nil : text(hex(a[2])), pageSite: a[3].isEmpty ? nil : text(hex(a[3]))
        ))
    case "vb_code_import_migration":
        let uri = try text(hex(a[0]))
        return try codes { try VBCodeImport.migration(uri: uri) }
    case "vb_code_import_export":
        return try codes { try VBCodeImport.export(data: hex(a[0])) }
    case "vb_code_import_plan":
        let roots = try parse(hex(a[1])) { try VBCodeImport.Roots(from: &$0) }
        let totps = try parse(hex(a[2])) { try $0.list { try VBCodeImport.Totp(from: &$0) } }
        let r = try VBCodeImport.plan(entries: text(hex(a[0])), roots: roots, codes: totps)
        return try frame { w in try w.list(r) { try $0.write(to: w) } }
    default: fatalError("no such symbol: \(symbol)")
    }
}

func vectors(_ path: String) throws {
    var count: [String: (ran: Int, none: Int, skipped: Int, lost: Int)] = [:]
    for line in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") {
        let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        let want = f.last! == "-" ? nil : hex(f.last!)
        var c = count[f[0]] ?? (0, 0, 0, 0)
        do {
            let got: Data?
            do { got = try answer(f[0], Array(f[1..<f.count - 1])) } catch VBError.noResult(function: f[0]) { got = nil }
            c.ran += 1
            if want == nil { c.none += 1 }
            expect(got == want, "\(line.prefix(300)): \(got.map { $0.map { String(format: "%02x", $0) }.joined() } ?? "-")")
        } catch is NotExpressible {
            c.skipped += 1
            if want != nil { c.lost += 1 }
        } catch {
            expect(false, "\(line.prefix(300)): \(error)")
        }
        count[f[0]] = c
    }
    for (k, c) in count.sorted(by: { $0.key < $1.key }) {
        print("  \(k): \(c.ran) cases, \(c.none) with no result, \(c.skipped) not expressible in types (\(c.lost) of them with a result)")
    }
}

// MARK: By hand

func byHand() throws {
    let random = hex("92e08fffe5742b0030b2335be9a985473841662c484cded14aefa5d147e52664")
    let style = VBGenpass.PasswordStyle(words: 4, digits: false, special: true)
    expect(try VBGenpass.generatePassword(style: style, random: random)
        == .init(used: 20, password: "BannerOriginalEcologyDiamond!"), "generatePassword")
    expect(try VBGenpass.passwordBits(style: .init(words: 4, digits: true, special: true)) == 56, "passwordBits")
    expect(try VBGenpass.strengthLine(style: .init(words: 4, digits: true, special: true))
        == "Takes about 22,000 years to guess.", "strengthLine")
    expect(try VBGenpass.humanDuration(secs: 2.6) == "3 seconds", "humanDuration")
    expectError(VBError.noResult(function: "vb_genpass_generate_password"), "random ran out") {
        _ = try VBGenpass.generatePassword(style: style, random: Data([1, 2, 3]))
    }

    let fresh = try (0..<2).map { _ in try VBGenpass.generatePasswordSystem(style: .init(words: 5, digits: true, special: true)) }
    expect(fresh[0] != fresh[1] && fresh.allSatisfy { $0.count > 15 && $0.utf8.allSatisfy { $0 > 32 && $0 < 127 } }, "generatePasswordSystem")

    let id = "9e37b79b94f7a14c"
    let notes = try VBUsage.add(prev: nil, own: [.init(at: 1_798_113_540, entryId: id)], now: 1_798_113_600)
    expect(notes == #"{"since":20811,"u":{"9e37b79b94f7a14c":[1798113540,20811,1]},"v":1}"#, "add: \(notes ?? "nil")")
    expect(try VBUsage.add(prev: notes, own: [], now: 1_798_113_600) == nil, "add: nothing new is nil")
    let records = [VBUsage.UsageRecord(device: 7, notes: notes!), .init(device: 9, notes: "not a record")]
    let e = try VBUsage.entry(records: records, id: id, now: 1_798_113_600)
    expect(e == .init(total: 1, recent: 1, lastUsed: 1_798_113_540,
                      months: Array(repeating: 0, count: 11) + [1], devices: [.init(device: 7, count: 1)]), "entry: \(e)")
    let s = try VBUsage.summary(records: records, now: 1_798_113_600)
    expect(s.entries == [.init(entryId: id, recent: 1, lastUsed: 1_798_113_540)] && s.since != nil, "summary: \(s)")
    expect(try VBUsage.summary(records: [], now: 0) == .init(since: nil, entries: []), "summary of nothing")

    expect(try VBLoginPage.normalize(address: "https://jo@example.com/login?u=jo", site: "example.com")
        == "https://example.com/login", "normalize")
    expect(try VBLoginPage.normalize(address: "https://example.com/", site: "example.com") == nil, "normalize: none")
    expect(try VBLoginPage.open(host: "example.co.uk", loginUrl: nil) == "https://example.co.uk/", "open")

    let c = try VBCodeImport.migration(uri: "otpauth-migration://offline?data=CgkKBWhlbGxvIAE=")
    expect(c == .init(batchIndex: 0, batchSize: 1, batchId: 0, missingParts: 0, codes: [.init(
        secret: "NBSWY3DP", issuer: "", account: "", digits: 6, period: 30, algorithm: .sha1,
        piece: 0, alone: false, fixed: false
    )], skipped: []), "migration: \(c)")
    expectError(VBCodeImport.CodeImportError.notCodeExport, "export of junk") {
        _ = try VBCodeImport.export(data: Data("junk".utf8))
    }
    expect(try VBCodeImport.plan(entries: "[]", roots: .init(entries: [], codes: ["github.com"]), codes: [
        .init(secret: "A", issuer: "github.com", account: "jo", digits: 6, period: 30, algorithm: .sha256,
              piece: 0, alone: false, fixed: false),
    ]) == [.newLogin(site: "github.com")], "plan")
    print("  by hand: done")
}

func bigRecords(_ n: Int = 5000) -> [VBUsage.UsageRecord] {
    let u = (0..<n).map { "\"" + String(format: "%016x", $0) + "\":[1798113540,20811,\($0 % 9 + 1)]" }
    return [.init(device: 1, notes: "{\"v\":1,\"since\":20811,\"u\":{\(u.joined(separator: ","))}}")]
}

/// 40,000 entries: a result past the first buffer of 1 MiB.
func grows() throws {
    let s = try VBUsage.summary(records: bigRecords(40_000), now: 1_798_113_600)
    let right = s.entries.enumerated().allSatisfy { i, e in
        e.entryId == String(format: "%016x", i) && e.recent == UInt32(i % 9 + 1) && e.lastUsed == 1_798_113_540
    }
    expect(s.entries.count == 40_000 && right, "big summary")
    let bytes = try frame { try s.write(to: $0) }.count
    expect(bytes > VBLibrary.firstCapacity, "big summary: only \(bytes) bytes")
    print("  a result of \(bytes) bytes past a buffer of \(VBLibrary.firstCapacity): right")
}

/// The library's words about a trap can have a secret in them: nothing that prints the error shows them.
func trapWords() {
    let secret = "MARKED-SECRET-7c1f"
    let t = VBTrap(function: "f", code: 3, message: "index 9 of \(secret)")
    let e: Error = t
    var dumped = ""
    dump(t, to: &dumped)
    dump(e, to: &dumped)
    for said in [t.description, "\(t)", "\(e)", String(reflecting: t), String(reflecting: e), "\([e])", "\(Optional(t) as Any)", e.localizedDescription, "\(e as NSError)", "\(Result<Int, Error>.failure(e))", dumped] {
        expect(!said.contains(secret), "a trap's words are shown")
    }
    expect(t.description == "f: trap 3", "a trap's description")
}

func traps() throws {
    func call(_ what: String, _ body: (UnsafeMutablePointer<UInt8>, Int) -> Int32) {
        do {
            let r: Data? = try VBUsage.library.call("vb_usage_summary", body) { try $0.restBytes() }
            // The Rust reference has no traps: a null pointer is VB_NONE.
            expect(!VBUsage.library.reportsTraps && r == nil, "\(what): an answer, not a trap")
            print("  \(what): no result (a library without traps)")
        } catch let t as VBTrap {
            expect(t.code != 0 && VBUsage.library.reportsTraps, "\(what): \(t)")
            print("  \(what): \(t)")
        } catch { expect(false, "\(what): \(error)") }
    }
    call("null pointer with a length") { vb_usage_summary(nil, 5, 0, $0, $1) }
    if VBUsage.library.reportsTraps {
        // Undefined behaviour in the Rust reference: only for Blood.
        call("out overlapping an input") { vb_usage_summary($0, 4, 0, $0, $1) }
    }
    // Not blamed on the next call, in this library or another.
    expect(try VBUsage.summary(records: [], now: 0).entries.isEmpty, "after a trap")
    expect(try VBGenpass.passwordBits(style: .init(words: 4, digits: true, special: true)) == 56, "after a trap elsewhere")
}

func wiped() throws {
    _ = try VBGenpass.strengthLine(style: .init(words: 4, digits: true, special: true))
    let left = try VBUsage.library.call("vb_usage_summary") { out, cap in
        (0..<34).contains { out[$0] != 0 } ? -3 : vb_usage_summary([0, 0, 0, 0], 4, 0, out, cap)
    } read: { try $0.restBytes() }
    expect(left != nil, "the last result is still in the buffer")
}

/// Every type and way of passing, over a C library that gives back its input.
func echo() throws {
    let numbers = VBEcho.Numbers(a: 255, b: 0xDEAD_BEEF, n: .max, d: true, e: -1.5, w: .infinity)
    let all = VBEcho.Everything(
        numbers: numbers, text: "ż\u{0}\u{FEFF}😀", data: Data([0, 255]), nested: [[], [nil, "", "x"]],
        shape: .in(class: "c", color: .default), shapes: [.point, .many(shapes: [.red, .default])], some: 7, none: nil
    )
    expect(try VBEcho.frame(new: all) == all, "echo")
    let words = [255, 0xDEAD_BEEF, .max, 1, UInt64(Float(-1.5).bitPattern), Double.infinity.bitPattern]
    let framed = frame { w in words.forEach { w.u64($0) } }
    expect(try VBEcho.numbers(numbers: numbers) == framed, "echo: a record as scalars")
    expect(try VBEcho.scalars(r: 255, cap: 0xDEAD_BEEF, n: .max, in: true, p0: -1.5, w: .infinity) == framed, "echo: scalars")
    expect(try VBEcho.nothing() == 42, "echo: no arguments")
    expect(try VBEcho.reply(raw: Data([1, 1, 9, 1, 0, 0, 0, 3]), more: nil) == .many(shapes: [.red]), "echo: ok tag")
    expect(try VBEcho.reply(raw: Data([1, 0]), more: nil) == nil, "echo: none by its tag")
    expect(try VBEcho.reply(raw: Data(), more: nil) == nil, "echo: none by VB_NONE")
    expect(try VBEcho.reply(raw: Data([1, 0]), more: Data([1, 1, 0])) == .point, "echo: optional bytes")
    expectError(VBEcho.EchoError.refused(code: 513, why: "no"), "echo: an error with a payload") {
        _ = try VBEcho.reply(raw: Data([0, 1, 2, 0, 0, 110, 111]), more: nil)
    }
    let flags = VBEcho.Flags(on: true, count: 7, off: false, text: "hi", color: nil)
    let bits = Data([65, 7, 0, 0, 0, 2, 0, 0, 0, 104, 105])
    expect(try VBEcho.flagged(flags: flags) == bits, "echo: flags written")
    expect(try VBEcho.flags(raw: Data([1]) + bits) == flags, "echo: flags read, after the byte every result starts with")
    expect(try VBEcho.flags(raw: Data([1, 130, 0, 0, 0, 0, 200])) == .init(on: false, count: 0, off: true, text: nil, color: .default), "echo: flags")
    for bad in [[0, 0, 0, 0, 0, 0], [1, 4, 0, 0, 0, 0], [1, 0, 0, 0, 0]] as [[UInt8]] {
        expectError(VBError.malformedResult(function: "vb_echo_frame"), "echo: flags \(bad)") { _ = try VBEcho.flags(raw: Data(bad)) }
    }
    let malformed = VBError.malformedResult(function: "vb_echo_reply")
    for bad: [UInt8] in [[1, 2], [1, 0, 0], [1, 1, 8], [1, 1, 9, 1, 0, 0, 0, 4], [5], [2, 0], [1, 1, 9, 255, 255, 255, 255]] {
        expectError(malformed, "echo: \(bad)") { _ = try VBEcho.reply(raw: Data(bad), more: nil) }
    }
    print("  every schema type, there and back: right")
}

func malformed() {
    expectError(VBError.malformedResult(function: "vb_usage_summary"), "a wrong shape") {
        _ = try VBUsage.library.call("vb_usage_summary") { vb_usage_summary([0, 0, 0, 0], 4, 0, $0, $1) } read: { try $0.u32() }
    }
    // A count past the frame must not allocate.
    expect((try? parse(Data([255, 255, 255, 255])) { try $0.list { try $0.u8() } }) == nil, "a wrong count")
    expect((try? parse(Data([0xC3, 0x28])) { try $0.restString() }) == nil, "not UTF-8")
    expect((try? parse(Data([0xEF, 0xBB, 0xBF, 0x41])) { try $0.restString() })?.utf8.count == 4, "a byte-order mark is kept")
}

func threads() {
    let bad = NSLock()
    nonisolated(unsafe) var wrong = 0
    let done = DispatchGroup()
    for i in 0..<200 {
        done.enter()
        let t = Thread {
            let ok = (0..<20).allSatisfy { _ in
                (try? VBLoginPage.open(host: "h\(i).example", loginUrl: nil)) == "https://h\(i).example/"
                    && (try? VBUsage.summary(records: [], now: 0).entries.isEmpty) == true
            }
            if !ok { bad.withLock { wrong += 1 } }
            done.leave()
        }
        t.start()
    }
    done.wait()
    expect(wrong == 0, "threads: \(wrong) of 200 wrong")
    print("  200 threads, each entered and left two libraries: right")
}

// MARK: Overhead

nonisolated(unsafe) var sink = 0

typealias Times = (median: Double, least: Double)

/// The two by turns, in runs of about 2 ms, so that both see the same machine.
func pair(_ a: () throws -> Int, _ b: () throws -> Int) rethrows -> (Times, Times) {
    func run(_ n: Int, _ f: () throws -> Int) rethrows -> Double {
        let t = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<n { sink &+= try f() }
        return Double(DispatchTime.now().uptimeNanoseconds - t) / Double(n)
    }
    let one = try min(run(20, a), run(20, a), run(20, a))
    let n = max(1, Int(2e6 / one))
    var x: [Double] = [], y: [Double] = []
    for _ in 0..<101 {
        x.append(try run(n, a))
        y.append(try run(n, b))
    }
    x.sort()
    y.sort()
    return ((x[50], x[0]), (y[50], y[0]))
}

func bench() throws {
    func line(_ name: String, _ direct: () throws -> Int, _ wrapper: () throws -> Int) rethrows {
        let (c, w) = try pair(direct, wrapper)
        print(String(format: "  %@ C %7.0f (%.0f)  wrapper %7.0f (%.0f)  added %6.0f (%.0f)",
                     name.padding(toLength: 28, withPad: " ", startingAt: 0),
                     c.median, c.least, w.median, w.least, w.median - c.median, w.least - c.least))
    }
    print("ns per call, median of 101 (fastest)")
    let out = UnsafeMutablePointer<UInt8>.allocate(capacity: 1 << 20), cap = 1 << 16
    let style = VBGenpass.PasswordStyle(words: 4, digits: true, special: true)
    try line("a C function of no work",
         { Int(vb_echo_no_args(out, cap)) },
         { Int(try VBEcho.nothing()) })
    try line("genpass.password_bits",
         { Int(vb_genpass_password_bits(4, 1, 1, out, cap)) },
         { Int(try VBGenpass.passwordBits(style: style)) })
    let host = Array("accounts.example.co.uk".utf8), url = Array("https://accounts.example.co.uk/login".utf8)
    let hostS = "accounts.example.co.uk", urlS = "https://accounts.example.co.uk/login"
    try line("login_page.open",
         { Int(vb_login_page_open(host, host.count, url, url.count, out, cap)) },
         { try VBLoginPage.open(host: hostS, loginUrl: urlS)!.utf8.count })
    let id = "9e37b79b94f7a14c"
    let small = (1...3).map { d in VBUsage.UsageRecord(
        device: UInt8(d), notes: "{\"v\":1,\"since\":20711,\"u\":{\"\(id)\":[1798113540,20811,\(d),20790,2]}}") }
    func entry(_ name: String, _ rs: [VBUsage.UsageRecord], _ cap: Int) throws {
        let f = [UInt8](try frame { w in try w.list(rs) { try $0.write(to: w) } })
        try line(name,
             { Int(vb_usage_summary(f, f.count, 1_798_113_600, out, cap)) },
             { try VBUsage.summary(records: rs, now: 1_798_113_600).entries.count })
    }
    try entry("usage.summary, 3 records", small, cap)
    try entry("usage.summary, 5,000 entries", bigRecords(), 1 << 20)
}

let arg = CommandLine.arguments[1]
print("Swift, \(VBUsage.library.reportsTraps ? "Blood" : "Rust reference") libraries")
if arg == "bench" {
    try bench()
} else {
    try vectors(arg)
    try byHand()
    try grows()
    trapWords()
    try traps()
    try wiped()
    try echo()
    malformed()
    threads()
    print("swift: \(checks) checks, \(failures) failed")
    exit(failures == 0 ? 0 : 1)
}
