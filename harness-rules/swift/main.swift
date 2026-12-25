// The Swift runner: as ../kotlin/Main.kt, by Shared/Core and what
// build-runners.sh cut out of the app.
import Foundation

struct Held { var entries: [Entry] = [] }
final class Saved {
    var news: [Entry] = [], edits: [Entry] = []
    func saveAll(_ e: [Entry]) async throws { news += e }
    func save(_ e: Entry) async throws { edits.append(e) }
}

func data(_ h: Substring) -> Data {
    let b = Array(h.utf8)
    func v(_ c: UInt8) -> UInt8 { c < 58 ? c - 48 : c - 87 }
    return Data((0..<b.count / 2).map { v(b[2 * $0]) << 4 | v(b[2 * $0 + 1]) })
}
func text(_ h: Substring) -> String { String(decoding: data(h), as: UTF8.self) }
let digits = Array("0123456789abcdef".utf8)
func hx(_ s: String) -> String { String(decoding: s.utf8.flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 15)]] }, as: UTF8.self) }
func parts(_ s: Substring, _ c: Character) -> [Substring] { s.split(separator: c, omittingEmptySubsequences: false) }
func list(_ f: Substring) -> [Substring] { f == "-" ? [] : parts(f, ",") }
func num(_ h: Substring) -> Double { Double(bitPattern: UInt64(h, radix: 16)!) }
func bits(_ d: Double) -> String { String(d.bitPattern, radix: 16) }
func pin(_ s: Substring) -> Data {
    let p = parts(s, ".").map { Int($0)! }
    return Data((0..<p[2]).map { UInt8($0 == 0 ? p[3] : $0 < 65 ? p[0] : p[1]) })
}
struct Kept: Codable { var misses, finds, at: Double; var logged: Double? }

final class Now: @unchecked Sendable { var t = 0.0 }
func limit(_ f: [Substring]) -> String {
    let secrets = MemorySecrets(), now = Now()
    if f[1] != "-" {
        let n = parts(f[1], ":").map { "\(num($0))" }
        let json = "{\"misses\":\(n[0]),\"finds\":\(n[1]),\"at\":\(n[2])" + (n.count > 3 ? ",\"logged\":\(n[3])}" : "}")
        try! secrets.set(GetThrottle.account, Data(json.utf8))
    }
    let t = GetThrottle(secrets: secrets) { now.t }
    return list(f[2]).map { op in
        let o = parts(op, ":"); now.t = num(o[0])
        var r = ""
        switch o[1] {
        case "c": do { try t.check(); r = "0" } catch { r = String((error as! GetThrottled).seconds) }
        case "l": r = t.shouldLogRefusal() ? "1" : "0"
        default: t.record(found: o[1] == "f")
        }
        let k = try! JSONDecoder().decode(Kept.self, from: secrets.get(GetThrottle.account)!)
        return r + "/" + ([k.misses, k.finds, k.at] + (k.logged.map { [$0] } ?? [])).map(bits).joined(separator: ":")
    }.joined(separator: ";")
}

func names(_ f: Substring) -> [UInt8: String] {
    Dictionary(uniqueKeysWithValues: list(f).map { let p = parts($0, ":"); return (UInt8(p[0])!, text(p[1])) })
}

func steps(_ f: [Substring]) -> String {
    var j = JoinProgress()
    j.joined = names(f[1]); j.known = names(f[2]); j.newcomer = UInt8(f[3]); j.complete = f[4] == "1"
    j.members = list(f[5]).map { UInt8($0)! }; j.devices = Int(f[6])!
    if f[7] != "-" { let p = parts(f[7], ":"); j.received = .init(got: Int(p[0])!, of: Int(p[1])!) }
    return j.steps.map { "\(hx($0.title))/\(hx($0.detail))/\($0.state == .done ? 0 : $0.state == .now ? 1 : 2)" }.joined(separator: ";")
}

func wire(_ f: [Substring]) -> String {
    var m: [String: Any] = [:]
    for e in list(f[1]) { let p = parts(e, ":"); m[text(p[0])] = p[1] == "s" ? text(p[2]) as Any : 5 }
    return JoinProgress.parse(m).sorted { $0.key < $1.key }.map { "\($0.key):\(hx($0.value))" }.joined(separator: ",")
}

func roster(_ f: [Substring]) -> String {
    var r: [UInt8: Data] = [:]
    for e in list(f[1]) { let p = parts(e, ":"); r[UInt8(p[0])!] = pin(p[1]) }
    let id = UInt8(f[2])!, p = pin(f[3])
    let entry: String
    do { _ = try Repin.entry(r, id: id, pin: p); entry = "ok" } catch RefreshError.notThisVault { entry = "vault" } catch RefreshError.newKey { entry = "key" } catch { entry = "malformed" }
    #if NEW
    let again = Repin.toRefresh(r, id: id, pin: p)
    #else
    let again = Repin.changed(r, id: id, pin: p) && entry == "ok" // as in afterUnlock
    #endif
    let own = String(describing: IdentityCheck.compare(own: p, pinned: r[id])).lowercased()
    return "\(entry) \(Repin.changed(r, id: id, pin: p)) \(again) \(own) -"
}

func fields(_ f: Substring) -> [String: String] {
    Dictionary(uniqueKeysWithValues: list(f).map { let p = parts($0, ":"); return (text(p[0]), text(p[1])) })
}
func shown(_ e: Entry) -> String {
    let i = e.item!
    return hx(i.title) + "/" + hx(i.folder) + "/" + i.fields.sorted { $0.key < $1.key }.map { hx($0.key) + ":" + hx($0.value) }.joined(separator: ",")
}
func called(_ i: Item) -> String {
    #if NEW
    return Items.called(i)
    #else
    return Items.title(i)
    #endif
}

func item(_ f: [Substring]) -> String {
    let kind = text(f[1]), title = text(f[2]), folder = text(f[3]), notes = text(f[4])
    let old = Entry(id: "a", host: "", username: "", password: "", notes: "", quick: false, createdAt: 1, updatedAt: 1, deleted: false,
                    item: Item(kind: kind, title: text(f[8]), fields: fields(f[7]), folder: folder))
    let made = Items.new(kind: kind, title: title, fields: fields(f[6]), notes: notes, folder: folder)
    let edited = Items.edited(old, title: title, fields: fields(f[6]), notes: notes)
    return [shown(made), shown(edited), hx(called(made.item!)), hx(called(old.item!)), hx(Items.lastFour(text(f[5]))),
            String(Items.canSave(title: title, fields: fields(f[6]), notes: notes))].joined(separator: " ")
}

func card(_ f: [Substring]) -> String {
    let c = CardScan.read(list(f[1]).map(text))
    return [c.cardholder, c.number, c.expiry].map { $0.map(hx) ?? "-" }.joined(separator: " ")
}

func codes(_ f: [Substring]) async -> String {
    let m = AppModel()
    m.contents.entries = list(f[2]).map { e in
        let p = parts(e, ":")
        let t = p[5].isEmpty ? nil : Totp(secret: text(p[5]), issuer: text(p[3]), account: text(p[4]), digits: 6, period: 30, algorithm: .sha1)
        return Entry(id: String(p[0]), host: text(p[1]), username: text(p[2]), password: "p", notes: "", quick: false,
                     createdAt: 1, updatedAt: 1, deleted: p[6] == "1", totp: t)
    }
    m.codeImport = .init(source: "")
    let scans = list(f[1]).map { m.addImportCode(text($0)) == nil ? "o" : "x" }.joined()
    var choice: [Int: String] = [:]
    for c in list(f[3]) { let p = parts(c, ":"); choice[Int(p[0])!] = String(p[1]) }
    _ = await m.applyCodeImport(choice: choice)
    let d = m.device!
    return scans + " " + m.codeImport!.codes.map { hx($0.issuer) + ":" + hx($0.account) + ":" + hx($0.secret) }.joined(separator: ",") + " " +
        d.news.map { hx($0.host) + ":" + hx($0.username) + ":\($0.quick):" + hx($0.totp!.secret) + ":" + hx($0.loginUrl ?? "") }.joined(separator: ",") + " " +
        d.edits.map { $0.id + ":" + hx($0.totp!.secret) }.joined(separator: ",")
}

func answer(_ line: Substring) async -> String {
    let f = parts(line, "\t")
    switch f[0] {
    case "T": return limit(f)
    case "J": return steps(f)
    case "N": return wire(f)
    case "R": return roster(f)
    case "I": return item(f)
    case "S": return card(f)
    case "K": return await codes(f)
    default: fatalError("no such rule")
    }
}

let args = CommandLine.arguments
let lines = try! String(contentsOfFile: args[2], encoding: .utf8).split(separator: "\n")
if args[1] == "run" {
    var out = Data()
    for l in lines { out.append(contentsOf: (await answer(l) + "\n").utf8) }
    try! out.write(to: URL(fileURLWithPath: args[3]))
} else {
    for (rule, of) in Dictionary(grouping: lines, by: { $0.first! }).sorted(by: { $0.key < $1.key }) {
        let cases = of.prefix(2000)
        for l in cases { _ = await answer(l) }
        var runs: [UInt64] = []
        for _ in 0..<9 {
            let t = DispatchTime.now().uptimeNanoseconds
            for l in cases { _ = await answer(l) }
            runs.append((DispatchTime.now().uptimeNanoseconds - t) / UInt64(cases.count))
        }
        print(rule, runs.sorted()[4])
    }
    // One call each, as a row or a key press makes it.
    let item = Item(kind: "card", title: "", fields: ["cardholder": "A Smith", "number": "4111 1111 1111 1111", "expiry": "08/29", "cvv": "123"], folder: "")
    let own = { () -> Item in var i = item; i.title = "Visa"; return i }()
    let calls: [(String, () -> Int)] = [("title", { called(item).utf8.count }), ("own-title", { called(own).utf8.count }),
        ("lastFour", { Items.lastFour("4111 1111 1111 1111").utf8.count }),
        ("canSave", { Items.canSave(title: "", fields: item.fields, notes: "") ? 1 : 0 }), ("clean", { DeviceNames.clean(" Mac ")!.utf8.count })]
    for (name, call) in calls {
        var runs: [UInt64] = [], sum = 0
        for _ in 0..<10 {
            let t = DispatchTime.now().uptimeNanoseconds
            for _ in 0..<20_000 { sum += call() }
            runs.append((DispatchTime.now().uptimeNanoseconds - t) / 20_000)
        }
        print(name, runs.dropFirst().sorted()[4], sum > 0 ? "" : "?")
    }
}
