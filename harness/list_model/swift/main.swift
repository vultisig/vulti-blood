// Runs the app's own list model (Shared/Core/EntryList.swift, Items.swift
// and Words.swift, unmodified, with the real core) over a file of cases,
// calling its functions as VaultViews.swift `list` does. What is not in
// those files is cut from the app's sources by build-refs.sh (cut.swift).
import Foundation

struct In {
    let b: [UInt8]; var at = 0
    init(_ d: [UInt8]) { b = d }
    mutating func u8() -> UInt8 { defer { at += 1 }; return b[at] }
    mutating func u32() -> Int { var v = 0; for i in 0..<4 { v |= Int(b[at + i]) << (8 * i) }; at += 4; return v }
    mutating func u64() -> UInt64 { var v: UInt64 = 0; for i in 0..<8 { v |= UInt64(b[at + i]) << UInt64(8 * i) }; at += 8; return v }
    mutating func bytes() -> [UInt8] { let n = u32(); defer { at += n }; return Array(b[at..<at + n]) }
    mutating func str() -> String { String(decoding: bytes(), as: UTF8.self) }
    mutating func list<T>(_ f: (inout In) -> T) -> [T] { let n = u32(); return (0..<n).map { _ in f(&self) } }
    mutating func used() -> [String: UInt64] { Dictionary(list { ($0.str(), $0.u64()) }) { $1 } }
}

struct Out {
    var b: [UInt8] = []
    mutating func u8(_ v: UInt8) { b.append(v) }
    mutating func u32(_ v: Int) { for i in 0..<4 { b.append(UInt8(truncatingIfNeeded: v >> (8 * i))) } }
    mutating func u64(_ v: UInt64) { for i in 0..<8 { b.append(UInt8(truncatingIfNeeded: v >> UInt64(8 * i))) } }
    mutating func bytes(_ v: [UInt8]) { u32(v.count); b += v }
    mutating func str(_ v: String) { bytes(Array(v.utf8)) }
    mutating func strs(_ v: [String]) { u32(v.count); v.forEach { str($0) } }
    mutating func ids(_ v: [Entry]) { u32(v.count); v.forEach { u32(place[$0.id]!) } }
    mutating func used(_ v: [String: UInt64]) {
        u32(v.count)
        for k in v.keys.sorted(by: bytewise) { str(k); u64(v[k]!) }
    }
}
func bytewise(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }

let code = try! parseOtpauth(uri: "otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&issuer=Shop")
let sorts: [EntrySort] = [.name, .newest, .changed, .label, .username, .retired]
let filters: [EntryFilter] = [.passwords, .files, .codes, .cards, .ids, .wifi, .notes, .secrets, .all]
nonisolated(unsafe) var place: [String: Int] = [:]

func entry(_ i: inout In) -> Entry {
    let id = i.str(), host = i.str(), user = i.str(), pass = i.str(), notes = i.str(), label = i.str()
    let c = i.u64(), u = i.u64(), r = i.u64(), deleted = i.u8() == 1, totp = i.u8() == 1
    var e = Entry(id: id, host: host, username: user, password: pass, notes: notes, quick: false, createdAt: c, updatedAt: u, deleted: deleted)
    e.retiredAt = r; e.label = label
    if totp { e.totp = code }
    if i.u8() == 1 { let m = i.str(); e.secondFactor = SecondFactor(method: m, detail: i.str()) }
    if i.u8() == 1 { let l = i.str(), n = i.str(); e.file = FileRef(label: l, name: n, mime: "", size: 1, blob: "", key: "", folder: i.str()) }
    if i.u8() == 1 {
        let k = i.str(), t = i.str(), f = i.str()
        e.item = Item(kind: k, title: t, fields: Dictionary(i.list { ($0.str(), $0.str()) }) { $1 }, folder: f)
    }
    return e
}

struct Shown {
    let visible: [Entry], groups: [(String, String, [Entry])], recent: [Entry], flat: [Entry], long: Bool, sections: [ListSection], rows: Int
    let sorts: [EntrySort], filters: [EntryFilter], offered: Bool, factors: [TwoFactor]
}

func view(_ v: [Entry], _ q: String, _ sort: EntrySort, _ filter: EntryFilter, _ factor: TwoFactor?, _ only: Set<String>?, _ used: [String: UInt64]) -> Shown {
    let visible = EntryList.visible(v, query: q, sort: sort, filter: filter, factor: factor, only: only)
    // VaultViews.swift `sectioned`.
    let long = sort == .name && Sites.trim(q).isEmpty && only == nil
    let secs = long ? EntryList.sections(visible) : []
    let recent = EntryList.recent(visible, used: used)
    let groups: [(String, String, [Entry])] = sort == .label ? EntryList.labelGroups(visible).map { ($0.label, $0.label, $0.entries) }
        : sort == .username ? EntryList.usernameGroups(visible).map { ($0.key, $0.key == "user:" ? "" : $0.name, $0.entries) } : []
    return Shown(visible: visible, groups: groups, recent: recent, flat: EntryList.recentFirst(visible, recent), long: long, sections: secs,
                 rows: secs.reduce(0) { $0 + $1.rows.count }, sorts: EntrySort.shown(v, current: sort), filters: EntryFilter.shown(v, current: filter),
                 offered: EntryFilter.offered(v), factors: TwoFactor.shown(v))
}

/// The question, read once; asking it is what is timed.
func question(_ op: UInt8, _ v: [Entry], _ i: inout In) -> () -> (inout Out) -> Void {
    switch op {
    case 0:
        let q = i.str(), sort = sorts[Int(i.u8())], filter = filters[Int(i.u8())], tag = i.u8(), key = i.str()
        let some = i.u8() == 1, ids = Set(i.list { $0.str() }), used = i.used()
        let factor: TwoFactor? = switch tag {
        case 1: .vulti
        case 2: .email(key)
        case 3: .number(digits: key, shown: "")
        case 4: .other
        case 5: TwoFactor.none
        default: Optional.none
        }
        return {
            let r = view(v, q, sort, filter, factor, some ? ids : nil, used)
            return { o in
                o.ids(r.visible)
                o.u8(sort == .label ? 1 : sort == .username ? 2 : 0)
                o.u32(r.groups.count)
                for g in r.groups { o.str(g.0); o.str(g.1); o.ids(g.2) }
                o.ids(r.recent); o.ids(r.flat)
                o.u8(r.long ? 1 : 0); o.u32(r.sections.count)
                for s in r.sections {
                    o.u8(s.letter.utf8.first!); o.u32(s.rows.count)
                    for w in s.rows {
                        switch w {
                        case .entry(let e): o.u8(0); o.u32(place[e.id]!)
                        case .site(let h, let l): o.u8(1); o.str(h); o.ids(l)
                        }
                    }
                }
                o.u32(r.rows)
                o.bytes(r.sorts.map { UInt8(sorts.firstIndex(of: $0)!) })
                o.bytes(r.filters.map { UInt8(filters.firstIndex(of: $0)!) })
                o.u8(r.offered ? 1 : 0); o.u32(r.factors.count)
                for f in r.factors {
                    switch f {
                    case .vulti: o.u8(1); o.str(""); o.str("")
                    case .email(let a): o.u8(2); o.str(a); o.str(a)
                    case .number(let d, let s): o.u8(3); o.str(d); o.str(s)
                    case .other: o.u8(4); o.str(""); o.str("")
                    case .none: o.u8(5); o.str(""); o.str("")
                    }
                }
            }
        }
    case 1:
        let host = i.str(); _ = i.str(); let used = i.used()
        return { let r = EntryList.siteLogins(v, site: EntryList.rootKey(host), used: used); return { $0.ids(r) } }
    case 2:
        let folder = i.str(), q = i.str(), extra = Set(i.list { $0.str() }), from = i.str(), to = i.str(), parent = i.str(), name = i.str()
        let some = i.u8() == 1, same = i.str()
        return {
            let all = FileTree.folders(v, extra: extra)
            let sub = FileTree.subfolders(of: folder, in: all), inside = FileTree.files(in: folder, v), n = FileTree.count(in: folder, v)
            let found = FileTree.search(v, q), moved = FileTree.movedFiles(v, from: from, to: to)
            // The view model's own (AppModel.swift `moveTargets`, `newFolder`, `renameFolder`).
            let targets = [""] + all.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            let path = FileTree.join(parent, name.replacingOccurrences(of: "/", with: "-"))
            let named: String? = path.isEmpty || FileTree.parent(path) != parent ? nil : some && path == same ? path : all.contains(path) ? nil : path
            return { o in
                o.strs(all.sorted(by: bytewise)); o.strs(sub); o.ids(inside); o.u32(n); o.ids(found); o.strs(targets)
                o.u32(moved.count)
                for e in moved { o.u32(place[e.id]!); o.str(FileTree.folder(e)!) }
                o.u8(named == nil ? 0 : 1); o.str(named ?? "")
            }
        }
    case 3:
        let used = i.used(), id = i.str(), t = i.u64()
        return {
            let noted = EntryList.noting(used, id, at: t), by = EntryList.byRecent(v, used: used)
            return { $0.used(noted); $0.u32(0xffff_ffff); $0.ids(by) } // merging is the core's here
        }
    default:
        let title = i.str(), file = i.str(), size = i.u64(); _ = i.str() // the decimal mark: the app asks its language
        return {
            let r = [EntryList.fileKind(file), EntryList.fileSize(size), Sites.fold(title), Sites.trim(title)]
            let l = EntryList.letter(title)
            return { o in o.u8(l.utf8.first!); r.forEach { o.str($0) } }
        }
    }
}

let env = ProcessInfo.processInfo.environment
var input = In([UInt8](try! Data(contentsOf: URL(fileURLWithPath: env["VB_IN"]!))))
let time = (env["VB_TIME"] ?? "").split(separator: " ").map { Int($0)! }
var all = Out(), v: [Entry] = []
for _ in 0..<input.u32() {
    let op = input.u8()
    if input.u8() == 1 {
        var vi = In(input.bytes())
        v = vi.list { entry(&$0) }
        place = Dictionary(uniqueKeysWithValues: v.enumerated().map { ($1.id, $0) })
    }
    var ai = In(input.bytes())
    let ask = question(op, v, &ai)
    var o = Out()
    if time.isEmpty { o.u8(1); ask()(&o) } else {
        for _ in 0..<time[0] { _ = ask() }
        var ns = (0..<time[1]).map { _ in
            let t = DispatchTime.now().uptimeNanoseconds
            let r = ask()
            let d = DispatchTime.now().uptimeNanoseconds - t
            withExtendedLifetime(r) {}
            return d
        }
        ns.sort()
        o.u64(ns[ns.count / 2]); o.u64(ns[0])
    }
    all.bytes(o.b)
}
try! Data(all.b).write(to: URL(fileURLWithPath: env["VB_OUT"]!))
