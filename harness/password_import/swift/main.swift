// The Swift reference runner: PasswordImport.swift over a file of framed
// cases, as ../kotlin/Main.kt.
import Foundation

struct In {
    let b: [UInt8]
    var at = 0
    init(_ b: [UInt8]) { self.b = b }
    mutating func u8() -> UInt8 { at += 1; return b[at - 1] }
    mutating func u32() -> UInt32 {
        at += 4
        return UInt32(b[at - 4]) | UInt32(b[at - 3]) << 8 | UInt32(b[at - 2]) << 16 | UInt32(b[at - 1]) << 24
    }
    mutating func bytes() -> ArraySlice<UInt8> { let n = Int(u32()); at += n; return b[(at - n)..<at] }
    mutating func str() -> String { String(decoding: bytes(), as: UTF8.self) }
    mutating func entries() -> [Entry] {
        (0..<u32()).map { i in
            let host = str(), username = str(), password = str(), notes = str()
            let secret = u8() == 1 ? str() : nil
            let file = u8() == 1, deleted = u8() == 1
            return Entry(id: "e\(i)", host: host, username: username, password: password, notes: notes, quick: true,
                         createdAt: 1, updatedAt: 1, deleted: deleted, file: file ? true : nil,
                         totp: secret.map { Totp(secret: $0, issuer: "", account: "", digits: 6, period: 30, algorithm: 0) })
        }
    }
}

struct Out {
    var o: [UInt8] = []
    mutating func u8(_ v: UInt8) { o.append(v) }
    mutating func u32(_ v: UInt32) { for s in [0, 8, 16, 24] as [UInt32] { o.append(UInt8(truncatingIfNeeded: v >> s)) } }
    mutating func bytes(_ v: [UInt8]) { u32(UInt32(v.count)); o += v }
    mutating func str(_ v: String) { bytes(Array(v.utf8)) }
}

struct Case { let data: Data, existing: [Entry], later: [Entry] }

let now: UInt64 = 1000

func answer(_ c: Case) -> (answer: [UInt8], pages: [String?]) {
    var o = Out()
    let p: ImportPlan
    do { p = try PasswordImport.plan(c.data, existing: c.existing, now: now) } catch {
        switch error as! ImportError {
        case .notText: o.u8(2)
        case .noColumns: o.u8(3)
        case .empty: o.u8(4)
        case .tooLarge: o.u8(5)
        }
        return (o.o, [])
    }
    o.u8(1); o.u32(UInt32(p.duplicates)); o.u32(UInt32(p.unusable)); o.u32(UInt32(p.repeated))
    o.u8(p.noPasswords ? 1 : 0)
    o.u32(UInt32(p.entries.count))
    for e in p.entries {
        precondition(e.createdAt == now && e.updatedAt == now && !e.deleted && e.file == nil && e.id.utf8.count == 32)
        precondition(p.unsupported == 0 && e.label.isEmpty)
        o.str(e.host); o.str(e.username); o.str(e.password); o.str(e.notes)
        o.u8(e.quick ? 1 : 0)
        o.u8(e.totp == nil ? 0 : 1)
        if let t = e.totp { o.str(t.secret); o.str(t.issuer); o.str(t.account); o.u32(t.digits); o.u32(t.period); o.u32(t.algorithm) }
    }
    let fresh = PasswordImport.notIn(c.later, p.entries)
    let at = Dictionary(uniqueKeysWithValues: p.entries.enumerated().map { ($0.element.id, $0.offset) })
    o.u32(UInt32(fresh.count))
    for e in fresh { o.u32(UInt32(at[e.id]!)) }
    return (o.o, p.entries.map(\.loginUrl))
}

let args = CommandLine.arguments
var f = In(Array(try Data(contentsOf: URL(fileURLWithPath: args[2]))))
let cases = (0..<f.u32()).map { _ in Case(data: Data(f.bytes()), existing: f.entries(), later: f.entries()) }
switch args[1] {
case "run":
    var o = Out()
    o.u32(UInt32(cases.count))
    for c in cases {
        let a = answer(c)
        o.bytes(a.answer)
        o.u32(UInt32(a.pages.count))
        for p in a.pages { o.u8(p == nil ? 0 : 1); if let p { o.str(p) } }
    }
    try Data(o.o).write(to: URL(fileURLWithPath: args[3]))
case "bench":
    let c = cases[0]
    var sink = 0
    for _ in 0..<Int(args[3])! { sink += try PasswordImport.plan(c.data, existing: c.existing, now: now).entries.count }
    var t: [UInt64] = []
    for _ in 0..<Int(args[4])! {
        let a = DispatchTime.now().uptimeNanoseconds
        sink += try PasswordImport.plan(c.data, existing: c.existing, now: now).entries.count
        t.append(DispatchTime.now().uptimeNanoseconds - a)
    }
    t.sort()
    var ids: [UInt64] = []
    for _ in 0..<Int(args[4])! {
        let a = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<5000 { sink += VaultOps.newId().utf8.count }
        ids.append(DispatchTime.now().uptimeNanoseconds - a)
    }
    ids.sort()
    print("\(t[t.count / 2]) \(t[0]) \(ids[ids.count / 2]) \(ids[0]) \(sink)")
default: fatalError("run or bench")
}
