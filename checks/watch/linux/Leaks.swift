// `WatchTalk --leaks <program> <core> [fault]`: the watch's engine as a process of its own (LeakWatch.swift, on either core), the phone in this one. After
// each step the whole writable memory of that process is read and every copy of each secret counted, in the forms it goes through: its bytes, base64, hex.
// Then its log and what it stored. A line for each: `<core> <tab> <step> <tab> <secret> <tab> <copies>`. The secrets come from the phone and from what the
// watch put in its keychain (a folder here), never from the watch's memory. Only counts are printed.
import CryptoKit
import Foundation
import RustPhone

private final class PipeLink: MessageLink, @unchecked Sendable {
    let maxMessage = 1500
    let to: FileHandle; private let lock = NSLock()
    init(_ to: FileHandle) { self.to = to }
    func say(_ kind: UInt8, _ body: Data) { lock.withLock { var n = UInt32(body.count + 1).bigEndian; to.write(Data(bytes: &n, count: 4) + Data([kind]) + body) } }
    func send(_ m: Data) async throws { say(0, m) }
}
/// The writable memory of `pid`, area by area.
private func memory(_ pid: Int32, _ body: (UnsafeRawBufferPointer) -> Void) -> Int {
    guard let maps = try? String(contentsOfFile: "/proc/\(pid)/maps", encoding: .utf8) else { return 0 }
    let fd = open("/proc/\(pid)/mem", O_RDONLY); defer { close(fd) }
    var all = 0
    for l in maps.split(separator: "\n") where l.contains(" rw") && !l.contains("[vv") {
        let r = l.split(separator: " ")[0].split(separator: "-").map { UInt64($0, radix: 16)! }, step = 16 << 20, over = 256
        let b = UnsafeMutableRawBufferPointer.allocate(byteCount: step + over, alignment: 16); defer { b.deallocate() }
        var at = r[0]
        while at < r[1] {
            let n = pread(fd, b.baseAddress, Int(min(UInt64(step + over), r[1] - at)), off_t(at)); if n <= 0 { break }
            all += min(n, step); body(UnsafeRawBufferPointer(rebasing: b[0..<n])); at += UInt64(step)
        }
    }
    return all
}
/// Places of `x` in `b`, the last `over` bytes of a part being the first of the next.
private func places(_ x: Data, in b: UnsafeRawBufferPointer, limit: Int) -> Set<Int> {
    var out: Set<Int> = []
    x.withUnsafeBytes { n in
        var p = b.baseAddress!, left = b.count
        while let hit = memmem(p, left, n.baseAddress!, n.count) {
            let at = b.baseAddress!.distance(to: hit); if at < limit { out.insert(at) }
            left = b.count - at - 1; p = UnsafeRawPointer(hit) + 1
        }
    }
    return out
}
struct Hidden { let name: String; var forms: [Data] }
/// 24 bytes of it at the least, so that nothing else is taken for it.
func hidden(_ name: String, _ d: Data) -> Hidden {
    precondition(d.count >= 24)
    // base64 of a part of it, by where it starts: three ways.
    let b64 = (0..<3).map { s -> Data in let p = d.dropFirst(s); return Data(Data(p.prefix(p.count / 3 * 3)).base64EncodedString().utf8) }
    let hex = Wire.hex(d)
    return Hidden(name: name, forms: [d] + b64 + [Data(hex.utf8), Data(hex.uppercased().utf8)])
}

func leaks() async throws {
    let a = CommandLine.arguments, i = a.firstIndex(of: "--leaks")!, program = a[i + 1], core = a[i + 2], fault = a.count > i + 3 ? a[i + 3] : ""
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("vulti-leaks-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: home) }
    let p = Process(), into = Pipe(), out = Pipe(), log = home.appendingPathComponent("log"), keychain = home.appendingPathComponent("keychain"), work = home.appendingPathComponent("home")
    for d in [keychain, work] { try FileManager.default.createDirectory(at: d, withIntermediateDirectories: false) }
    FileManager.default.createFile(atPath: log.path, contents: nil)
    p.executableURL = URL(fileURLWithPath: program); p.arguments = [keychain.path, fault]
    p.currentDirectoryURL = work; p.environment = ["HOME": work.path, "TMPDIR": work.path, "PATH": "/usr/bin"]
    p.standardInput = into; p.standardOutput = out; p.standardError = try FileHandle(forWritingTo: log)
    try p.run(); defer { p.terminate() }

    let pipe = PipeLink(into.fileHandleForWriting), link = WatchLink(pipe), marks = Mailbox()
    Thread.detachNewThread {
        while let h = try? out.fileHandleForReading.read(upToCount: 4), h.count == 4 {
            let n = h.reduce(0) { $0 << 8 | Int($1) }; var b = Data()
            while b.count < n { guard let x = try? out.fileHandleForReading.read(upToCount: n - b.count), !x.isEmpty else { return }; b += x }
            if b[0] == 0 { link.received(Data(b.dropFirst())) } else { marks.push(["t": "mark"]) }
        }
    }
    /// Everything it was told is done, and a moment for what runs beside it.
    func settled() async throws { pipe.say(1, Data()); _ = try await withTimeout(20) { try await marks.next("mark") }; try await Task.sleep(nanoseconds: 700_000_000) }

    let phone = Phone(link), vault = try RustVault()
    let bank = Wire.random(32), shop = Wire.random(32)
    /// A one-time code's secret as text, and the 20 bytes that it stands for.
    func secret(_ name: String, _ s: String) -> Hidden {
        var (bits, n, out) = (0, 0, Data())
        for c in s.utf8 { bits = (bits << 5 | Int(c >= 65 ? c - 65 : c - 24)) & 0xFFFF; n += 5; if n >= 8 { n -= 8; out.append(UInt8(bits >> n & 255)) } }
        var h = hidden(name, Data(s.utf8)); h.forms.append(out); return h
    }
    func base32(_ d: Data) -> String { let abc = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"); return String(d.map { abc[Int($0) % 32] }) }
    let (one, two) = (base32(bank), base32(shop))
    func enroll(_ key: Data) throws -> JSON {
        ["t": "cosign_enroll", "id": 6, "public": Wire.b64(vault.publicShares), "parts": try vault.parts(6, for: key).map(Wire.b64), "challenges": [Wire.b64(vault.challenge)],
         "owners": Wire.idMap([1: phone.core.identity]), "names": ["1": "Al's iPhone"], "vault_key": Wire.b64(vault.vaultKey), "pieces": [["entry": "bank", "totp": code(6, one)] as JSON]]
    }
    guard let j = try await phone.session(cosign: true, allowed: nil, raw: true) else { throw ProtocolError.closed }
    let pin = j.s.peer
    try j.send(try enroll(try await withTimeout(5) { try await j.box.next("cosign_hello") }.bytes("key")))
    _ = try await withTimeout(5) { try await j.box.next("cosign_saved") }

    // What it stored, and the secrets of it.
    func stored() -> [String: Data] { var o: [String: Data] = [:]; for f in (try? FileManager.default.contentsOfDirectory(atPath: keychain.path)) ?? [] { o[f] = try? Data(contentsOf: keychain.appendingPathComponent(f)) }; return o }
    let first = stored(), account = CosignerState.account(vault.vaultKey)
    guard let state = first[account].flatMap({ try? Wire.parse($0) }) else { throw ProtocolError.malformed("nothing stored") }
    let share = try state.bytes("share"), open = [vault.publicShares, vault.vaultKey, phone.core.identity, pin]
    // The share's secret part: its longest run that is in nothing public.
    var run: Range<Int> = 0..<0, from = 0
    for i in 0...(share.count - 8) { let w = share.dropFirst(i).prefix(8); if open.contains(where: { $0.range(of: w) != nil }) { from = i + 1 } else if i + 8 - from > run.count { run = from..<(i + 8) } }
    var secrets = [hidden("the share's secret part", Data(share[share.startIndex + run.lowerBound..<share.startIndex + run.upperBound].suffix(32))), hidden("the key its parts are sealed to", try state.bytes("part_key")), secret("a code's secret", one)]
    if let seed = first["identity.pq"] { secrets.append(hidden("the identity's ML-DSA seed", seed)) }

    var size = 0
    func count(_ step: String) {
        kill(p.processIdentifier, SIGSTOP); usleep(50_000); defer { kill(p.processIdentifier, SIGCONT) }
        var n = [Int](repeating: 0, count: secrets.count)
        size = memory(p.processIdentifier) { b in for (k, s) in secrets.enumerated() { for f in s.forms { n[k] += places(f, in: b, limit: b.count > 16 << 20 ? 16 << 20 : b.count).count } } }
        for (k, s) in secrets.enumerated() { print("\(core)\t\(step)\t\(s.name)\t\(n[k])") }
    }
    try await settled(); count("joined")
    guard let s = try await phone.session(cosign: false, allowed: [pin], raw: true) else { throw ProtocolError.closed }
    var last = Data()
    for _ in 0..<5 {
        let a = try await s.ask(["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": 0]); last = try a.bytes("partial")
        guard vault.opens(6, with: last), (try await s.ask(["t": "cosign_code", "entry": "bank"])["totp"] as? JSON)?["secret"] as? String == one else { throw ProtocolError.malformed("an answer") }
    }
    secrets.append(hidden("the last answer to an unlock", last.suffix(48)))
    try await settled(); count("after 5 unlocks and 5 codes")
    try s.send(["t": "cosign_pieces", "pieces": [["entry": "shop", "totp": code(6, two)] as JSON]])
    for _ in 0..<200 { if stored()[account] != first[account] { break }; try await Task.sleep(nanoseconds: 10_000_000) }
    try await settled(); count("other codes in the place of the first")
    let kept = stored()
    pipe.say(2, vault.vaultKey)
    _ = try await withTimeout(5) { try await s.box.next("cosign_left") }
    try await settled(); count("the vault is left")
    let after = stored()

    // The log: none of them in any form. What it stored: the released app's accounts alone, and after it left none of that vault.
    kill(p.processIdentifier, SIGKILL); p.waitUntilExit()
    secrets.append(secret("the other code's secret", two))
    let said = try Data(contentsOf: log)
    for x in secrets { print("\(core)\tthe log\t\(x.name)\t\(said.withUnsafeBytes { b in x.forms.reduce(0) { $0 + places($1, in: b, limit: b.count).count } })") }
    print("\(core)\tthe log\tlines\t\(said.filter { $0 == 10 }.count)")
    let its = after[account] == nil && !after.values.contains { v in secrets.contains { x in !x.name.contains("ML-DSA") && x.forms.contains { v.range(of: $0) != nil } } }
    print("\(core)\tstored\taccounts beside its identity, the list and the vault\t\(kept.keys.filter { !$0.hasPrefix("identity") && $0 != "cosigner.index" && $0 != account }.count)")
    print("\(core)\tstored\tsomething of a vault it left\t\(its ? 0 : 1)")
    print("\(core)\tstored\tthe first code after others took its place\t\(kept[account].map { v in hidden("", Data(one.utf8)).forms.contains { v.range(of: $0) != nil } } ?? true ? 1 : 0)")
    var other: [String] = []
    if let e = FileManager.default.enumerator(atPath: work.path) { for case let f as String in e { other.append(f) } }
    print("\(core)\tstored\tother files written\t\(other.count)")
    print("\(core)\tsize\tbytes of memory looked at\t\(size)")
}
