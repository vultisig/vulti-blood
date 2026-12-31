// `WatchTalk --rough <program> <core> [rounds] [seed] [fault]`: the watch app killed at any moment and started again, and a link that loses, doubles and turns
// round messages, while its phone asks for unlocks and codes and sends new pieces. The watch is a process of its own (LeakWatch.swift); what it stored
// outlives it. After each fault the phone offers a session anew, as the app does when the watch is there again, and the watch has to open the vault with
// its share and give the code it was last given or the one before. Never: another answer, a state that is not whole, a session that hangs.
import Foundation
import RustPhone

private final class RoughLink: MessageLink, @unchecked Sendable {
    let maxMessage = 1500
    private let lock = NSLock(); private var to: FileHandle?, _fault = "", since = 0, held: Data?
    /// What happens to the next message but `after`.
    func fault(_ f: String, after: Int) { lock.withLock { _fault = f; since = -after; held = nil } }
    func set(_ t: FileHandle?) { lock.withLock { to = t; _fault = ""; held = nil } }
    private func write(_ kind: UInt8, _ body: Data) throws {
        guard let to else { throw ProtocolError.closed }
        var n = UInt32(body.count + 1).bigEndian; try to.write(contentsOf: Data(bytes: &n, count: 4) + Data([kind]) + body)
    }
    func say(_ kind: UInt8) throws { try lock.withLock { try write(kind, Data()) } }
    func send(_ m: Data) async throws {
        try lock.withLock {
            defer { since += 1 }
            guard since == 0, !_fault.isEmpty else { try write(0, m); if let h = held { held = nil; try write(0, h) }; return }
            switch _fault {
            case "lost": return
            case "twice": try write(0, m); try write(0, m)
            case "turned": held = m
            default: throw ProtocolError.closed
            }
        }
    }
}

private final class Watch: @unchecked Sendable {
    let program: String, fault: String, home: URL, link = RoughLink(); private(set) var process: Process?
    lazy var engine = WatchLink(link)
    private let lock = NSLock(); private var run = 0
    init(_ program: String, _ fault: String) throws {
        self.program = program; self.fault = fault; home = FileManager.default.temporaryDirectory.appendingPathComponent("vulti-rough-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }
    var stored: [String: Data] { var o: [String: Data] = [:]; for f in (try? FileManager.default.contentsOfDirectory(atPath: home.path)) ?? [] where !f.hasPrefix(".") { o[f] = try? Data(contentsOf: home.appendingPathComponent(f)) }; return o }
    func start() throws {
        let p = Process(), into = Pipe(), out = Pipe(), n = lock.withLock { () -> Int in run += 1; return run }
        p.executableURL = URL(fileURLWithPath: program); p.arguments = [home.path, fault]; p.standardInput = into; p.standardOutput = out; p.standardError = FileHandle.nullDevice
        try p.run(); process = p; link.set(into.fileHandleForWriting)
        Thread.detachNewThread { [weak self] in
            while let h = try? out.fileHandleForReading.read(upToCount: 4), h.count == 4 {
                let n1 = h.reduce(0) { $0 << 8 | Int($1) }; var b = Data()
                while b.count < n1 { guard let x = try? out.fileHandleForReading.read(upToCount: n1 - b.count), !x.isEmpty else { return }; b += x }
                guard let self, self.lock.withLock({ self.run == n }) else { return }
                if b[0] == 0 { self.engine.received(Data(b.dropFirst())) }
            }
        }
    }
    func kill9() { lock.withLock { run += 1 }; if let p = process { kill(p.processIdentifier, SIGKILL); p.waitUntilExit() }; link.set(nil); engine.closeAll() }
    func end() { kill9(); try? FileManager.default.removeItem(at: home) }
}
struct Dice { var s: UInt64; mutating func roll(_ n: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(n)) } }

func rough() async throws {
    signal(SIGPIPE, SIG_IGN)
    let a = CommandLine.arguments, i = a.firstIndex(of: "--rough")!, rounds = a.count > i + 3 ? Int(a[i + 3])! : 10; var dice = Dice(s: a.count > i + 4 ? UInt64(a[i + 4])! : 7)
    var did: [String: Int] = [:], hurt = 0, slowest = 0.0
    for n in 0..<rounds {
        let w = try Watch(a[i + 1], a.count > i + 5 ? a[i + 5] : ""); defer { w.end() }
        try w.start()
        let phone = Phone(w.engine), vault = try RustVault(), account = CosignerState.account(vault.vaultKey)
        func secret(_ k: Int) -> String { let abc = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"); return String((0..<32).map { abc[(k * 7 + $0 * $0 + n) % 32] }) }
        func enroll(_ key: Data) throws -> JSON {
            ["t": "cosign_enroll", "id": 6, "public": Wire.b64(vault.publicShares), "parts": try vault.parts(6, for: key).map(Wire.b64), "challenges": [Wire.b64(vault.challenge)], "owners": Wire.idMap([1: phone.core.identity]),
             "names": ["1": "Al's iPhone"], "vault_key": Wire.b64(vault.vaultKey), "pieces": [["entry": "bank", "totp": code(6, secret(0))] as JSON]]
        }
        // Killed while it joins: all of the vault is stored, or nothing. Then it joins.
        for t in 0..<3 {
            async let went: Void = { guard let j = try await phone.session(cosign: true, allowed: nil, raw: true) else { return }; try j.send(try enroll(try await withTimeout(2) { try await j.box.next("cosign_hello") }.bytes("key"))); _ = try await withTimeout(2) { try await j.box.next("cosign_saved") } }()
            try await Task.sleep(nanoseconds: UInt64(5 + dice.roll(60)) * 1_000_000); w.kill9(); _ = try? await went
            let s = w.stored[account]; check(s == nil || (try? CosignerState.parse(s!))?.vaultKey == vault.vaultKey, "killed while joining, \(t): whole or nothing"); did["killed while joining", default: 0] += 1
            try w.start()
        }
        var pin = Data()
        for _ in 0..<3 where pin.isEmpty {
            guard let j = try? await phone.session(cosign: true, allowed: nil, raw: true) else { continue }
            pin = j.s.peer; try j.send(try enroll(try await withTimeout(5) { try await j.box.next("cosign_hello") }.bytes("key"))); _ = try await withTimeout(5) { try await j.box.next("cosign_saved") }
        }
        check(!pin.isEmpty, "it joins after that"); if pin.isEmpty { continue }
        check(await eventually { (w.stored["cosigner.index"].flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String] }) == [account] }, "one vault is on its list")
        var now = 0, before = 0
        var s: PhoneSession?
        /// The watch is there again: a session, an unlock and the code.
        func helps(_ what: String) async {
            let from = Date(); var ok = false
            for _ in 0..<4 where !ok {
                if s == nil { s = try? await phone.session(cosign: false, allowed: [pin], raw: true) }
                guard let x = s else { continue }
                guard let r = try? await withTimeout(3, { try await x.ask(["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": 0]) }) else { s = nil; continue }
                guard r.t == "cosign_partial", let part = try? r.bytes("partial") else { check(false, "\(what): refused: \(r["reason"] ?? "")"); return }
                check(vault.opens(6, with: part), "\(what): its answer opens the vault")
                guard let c = try? await withTimeout(3, { try await x.ask(["t": "cosign_code", "entry": "bank"]) }) else { s = nil; continue }
                let got = (c["totp"] as? JSON)?["secret"] as? String
                check(got == secret(now) || got == secret(before), "\(what): the code is the last it was given, or the one before"); if got == secret(before) { now = before }
                ok = true
            }
            check(ok, "\(what): it helps again"); slowest = max(slowest, Date().timeIntervalSince(from))
        }
        await helps("at first")
        for _ in 0..<12 {
            let what = ["killed at an unlock", "killed as pieces come", "a message lost", "a message twice", "two messages turned round", "the link down for a message", "the app away and back"][dice.roll(7)], pause = UInt64(dice.roll(12)) * 1_000_000, after = dice.roll(3)
            did[what, default: 0] += 1
            guard let x = s else { await helps("before \(what)"); continue }
            func ask() async { _ = try? await withTimeout(1.0) { try await x.ask(["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": 0]) } }
            switch what {
            case "killed at an unlock": async let r: Void = ask(); try await Task.sleep(nanoseconds: pause); w.kill9(); await r; try w.start(); s = nil
            case "killed as pieces come":
                before = now; now += 1; try? x.send(["t": "cosign_pieces", "pieces": [["entry": "bank", "totp": code(6, secret(now))] as JSON]])
                try await Task.sleep(nanoseconds: pause); w.kill9(); hurt += (try? CosignerState.parse(w.stored[account] ?? Data())) == nil ? 1 : 0; try w.start(); s = nil
            case "the app away and back": try w.link.say(3); await ask(); s = nil
            default: w.link.fault(["a message lost": "lost", "a message twice": "twice", "two messages turned round": "turned"][what] ?? "down", after: after); await ask(); await ask(); w.link.fault("", after: 0)
                // The phone's end does not know: it finds out at the next ask, or does not.
                if (try? await withTimeout(1.0, { try await x.ask(["t": "cosign_unlock", "challenge": Wire.b64(vault.challenge), "epoch": 0]) }))?.t != "cosign_partial" { s = nil }
            }
            await helps("after \(what)")
        }
    }
    check(hurt == 0, "what it stored was whole after every kill (\(hurt) were not)")
    print("rough: \(a[i + 2]): \(rounds) rounds, \(good + bad) checks, \(bad) wrong; the slowest to help again \(String(format: "%.1f", slowest)) s")
    for (k, v) in did.sorted(by: { $0.key < $1.key }) { print("  \(k): \(v)") }
    exit(bad == 0 ? 0 : 1)
}
