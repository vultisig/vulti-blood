// Added to the throwaway timing app only (build.sh): test folder, file-kept
// software keys, a clock on the main run loop, and the driver.
import AppKit
import CryptoKit
import Foundation
import Network
import SwiftUI

enum Baseline {
    static let env = ProcessInfo.processInfo.environment
    /// Everything this process keeps. No default: without a test folder it stops.
    static let root: URL = {
        guard let p = env["VULTI_BENCH_DIR"], p.contains("/baseline-time/vaults/") else { fatalError("baseline: no test folder") }
        return URL(fileURLWithPath: p, isDirectory: true)
    }()
    static let n = Int(env["VULTI_BENCH_N"] ?? "") ?? 1000
    static let mode = env["VULTI_BENCH_MODE"] ?? "run"
    static let vault = "bench"
    static let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Baseline"
    nonisolated(unsafe) static var port: UInt16 = 0

    static func log(_ s: String) { FileHandle.standardOutput.write(Data((s + "\n").utf8)) }
    static func result(_ what: String, _ ms: Double) { log(String(format: "RESULT\t%d\t%@\t%.2f", n, what, ms)) }

    /// Milliseconds since the kernel started this process.
    static func sinceStart() -> Double {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return -1 }
        let t = info.kp_proc.p_starttime
        return (Date().timeIntervalSince1970 - Double(t.tv_sec) - Double(t.tv_usec) / 1e6) * 1000
    }
}

/// Test secrets in a plain file of the test folder.
final class FileSecrets: SecretStore, @unchecked Sendable {
    private let dir: URL
    private let lock = NSLock()
    init(_ device: String) {
        dir = Baseline.root.appendingPathComponent("\(device)-secrets", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    private func file(_ a: String) -> URL { dir.appendingPathComponent(Data(a.utf8).map { String(format: "%02x", $0) }.joined()) }
    func get(_ account: String) -> Data? { lock.withLock { try? Data(contentsOf: file(account)) } }
    func set(_ account: String, _ data: Data) throws { try lock.withLock { try data.write(to: file(account), options: .atomic) } }
    func add(_ account: String, _ data: Data) throws {
        guard get(account) == nil else { throw StorageError(message: "already stored") }
        try set(account, data)
    }
    func delete(_ account: String) { lock.withLock { try? FileManager.default.removeItem(at: file(account)) } }

    func identity() -> SoftwareIdentity {
        if let k = get("bench.p256").flatMap({ try? P256.Signing.PrivateKey(rawRepresentation: $0) }), let pq = get("bench.pq") {
            return SoftwareIdentity(k, pq: pq)
        }
        let made = SoftwareIdentity()
        try! set("bench.p256", made.key.rawRepresentation)
        try! set("bench.pq", made.pq!)
        return made
    }
    func quickKey() -> SoftwareQuickKey {
        if let k = get("bench.quick").flatMap({ try? P256.KeyAgreement.PrivateKey(rawRepresentation: $0) }) { return SoftwareQuickKey(k) }
        let made = SoftwareQuickKey()
        try! set("bench.quick", made.key.rawRepresentation)
        return made
    }
}

/// What the list last worked out while drawing itself.
@MainActor enum ListProbe {
    static var query = "", letter: String?, count = -1
}
extension ListRows {
    @MainActor func noted(_ query: String, _ letter: String?) -> ListRows {
        ListProbe.query = query; ListProbe.letter = letter; ListProbe.count = visible.count
        return self
    }
}

/// When the main thread worked. The observer runs after Core Animation's own
/// (order 2,000,000) as the run loop goes to sleep: by then the SwiftUI
/// update, the layout and the commit to the window server of that turn are done.
@MainActor final class FrameClock {
    static let shared = FrameClock()
    private var woke = DispatchTime.now().uptimeNanoseconds
    private var turns: [(from: UInt64, to: UInt64)] = []
    private var waiting: [(cond: () -> Bool, done: (UInt64) -> Void)] = []
    private init() {
        let rl = CFRunLoopGetMain()
        CFRunLoopAddObserver(rl, CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue, true, Int.min) { [unowned self] _, _ in
            MainActor.assumeIsolated { self.woke = DispatchTime.now().uptimeNanoseconds }
        }, .commonModes)
        CFRunLoopAddObserver(rl, CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, Int.max) { [unowned self] _, _ in
            MainActor.assumeIsolated {
                let now = DispatchTime.now().uptimeNanoseconds
                self.turns.append((self.woke, now))
                if !self.placed { self.place() }
                self.woke = now
                let ready = self.waiting.filter { $0.cond() }
                if !ready.isEmpty { self.waiting.removeAll { $0.cond() }; ready.forEach { $0.done(now) } }
            }
        }, .commonModes)
    }
    private var placed = false
    /// On whatever space is in front, so that it is really drawn. An ordinary window: it can be covered, moved and closed.
    private func place() {
        for w in NSApp.windows where w.frame.height > 400 {
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            w.orderFrontRegardless()
            placed = true
        }
    }
    /// The end of the first turn in which `cond` held.
    func drawn(_ cond: @escaping () -> Bool) async -> UInt64 {
        await withCheckedContinuation { c in
            waiting.append((cond, { c.resume(returning: $0) }))
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
    }
    /// The end of the last turn of 8 ms or more since `t0`, once 0.4 s have passed without one.
    func settled(since t0: UInt64, atLeast first: UInt64) async -> UInt64 {
        while true {
            let last = max(first, turns.last { $0.to > t0 && $0.to - $0.from >= 8_000_000 }?.to ?? 0)
            if DispatchTime.now().uptimeNanoseconds > last + 400_000_000 { return last }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }
    func forget() { turns = [] }
}

/// Test logins: 26 letters, some sites with several accounts, the same every run.
enum BenchLogins {
    static let words = ["amber", "bridge", "copper", "delta", "ember", "falcon", "garnet", "harbor", "island", "juniper", "kettle", "lantern", "meadow",
                        "nickel", "orchid", "pepper", "quartz", "ribbon", "saddle", "timber", "umbra", "velvet", "walnut", "xenon", "yarrow", "zephyr"]
    static func make(_ n: Int) -> [Entry] {
        let now = VaultOps.now()
        return (0..<n).map { i in
            let site = i * 4 / 5
            return EntryList.new(site: "\(words[site % 26])\(site).example", username: "user\(i % 97)@mail.example",
                                 password: "Test-\(i)-\(words[i % 26])-\(words[(i / 26) % 26])!", now: now - UInt64(i))
        }
    }
}

extension AppModel {
    func runBaseline() {
        guard benchNav.isEmpty else { return }
        benchNav = "start"
        // The app's own limit, off the main thread: it ends whatever the main thread is doing, and with no launcher left.
        let limit = Double(Baseline.env["VULTI_BENCH_LIMIT"] ?? "") ?? 40
        DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + limit) {
            Baseline.log("FAILED: over the limit of \(limit) s, ended itself")
            _exit(3)
        }
        _ = FrameClock.shared
        Task { await baseline() }
    }

    private func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

    /// `change`, then the two times: first drawn, and the last piece of work it caused.
    private func timed(_ what: String, _ change: () -> Void, until cond: @escaping () -> Bool) async {
        FrameClock.shared.forget()
        let t0 = DispatchTime.now().uptimeNanoseconds
        change()
        let first = await FrameClock.shared.drawn(cond)
        Baseline.result(what + ", drawn", Double(first - t0) / 1e6)
        let last = await FrameClock.shared.settled(since: t0, atLeast: first)
        Baseline.result(what + ", settled", Double(last - t0) / 1e6)
    }

    private func baseline() async {
        let clock = FrameClock.shared
        _ = await clock.drawn { self.screen != .loading && NSApp.windows.contains { $0.isVisible && $0.frame.height > 400 } }
        Baseline.result("launch: home screen drawn (in process)", Baseline.sinceStart())
        do {
            switch Baseline.mode {
            case "prepare": try await prepare()
            case "launch": break
            default: try await run()
            }
            Baseline.log("DONE")
        } catch { Baseline.log("FAILED \(type(of: error)): \(error)") }
        await pause(0.3)
        NSApp.terminate(nil)
    }

    private func prepare() async throws {
        guard let identity, let key = quickKey else { return }
        let id = begin(), store = self.store
        let found = try store.find(name: Baseline.vault, key: key.provider(AuthGrant(context: nil)))
        let server = try HostServer(bonjourName: nil, loopbackOnly: true, tailcat: nil)
        let port = try await server.start()
        let shown = OneShot<String>()
        var hooks = SetupHostHooks()
        hooks.showQR = { _, qr in shown.resolve(qr) }
        let guest = Task.detached {
            let keys = FileSecrets("phone")
            let g = VaultStore(dir: Baseline.root.appendingPathComponent("phone"), secrets: keys)
            let scanned = try splitQr(text: try await shown.wait())
            let f = try g.find(name: scanned.vaultName, key: keys.quickKey().provider(AuthGrant(context: nil)))
            let hosts = FixedHosts(hosts: [("loop", .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!))])
            let r = try await SetupGuest.run(qr: scanned.qr, name: scanned.vaultName, slot: f.slot, decoySlot: f.decoySlot,
                                             deviceName: "Bench Phone", identity: keys.identity(), locator: hosts, hooks: SetupGuestHooks())
            try g.saveSetup(r.stored, decoy: r.decoy)
        }
        let r = try await SetupHost.run(server: server, identity: identity, store: store, name: Baseline.vault, slot: found.slot,
                                        decoySlot: found.decoySlot, deviceName: platform.deviceName, devices: 2, hooks: hooks)
        try await guest.value
        if !store.hasMain { try store.setMain(r.stored) }
        server.stop()
        try await enterUnlocked(r.stored, r.unlocked, outcome: nil, grant: AuthGrant(context: nil), id)
        let logins = BenchLogins.make(Baseline.n)
        try await device!.saveAll(logins)
        while contents.entries.count < Baseline.n || device!.state.quickBuilding { await pause(0.1) }
        await pause(1)
        lock()
        await pause(1)
        Baseline.log("prepared \(logins.count) test logins")
    }

    private func run() async throws {
        let clock = FrameClock.shared, n = Baseline.n
        NSApp.windows.first { $0.isVisible }?.setFrame(NSRect(x: 80, y: 80, width: 520, height: 720), display: true)
        await pause(0.7)
        if let w = NSApp.windows.first(where: { $0.isVisible }) {
            Baseline.log("window: on the active space \(w.isOnActiveSpace), shown \(w.occlusionState.contains(.visible)), app active \(NSApp.isActive)")
        }
        askUnlock()
        await pause(0.7)

        // Unlock, part 1: the name entered, until the code is on screen.
        clock.forget()
        var t0 = DispatchTime.now().uptimeNanoseconds
        submitVaultName(Baseline.vault, create: false)
        var code = ""
        let shown = await clock.drawn { if case .hosting(let qr) = self.screen { code = qr; return true }; return false }
        let first = Double(shown - t0) / 1e6
        await pause(1)

        // Part 2: the other device answers the code, until the list is on screen. No person in between.
        let port = Baseline.port
        clock.forget()
        t0 = DispatchTime.now().uptimeNanoseconds
        let phone = Task.detached { [code] in
            let keys = FileSecrets("phone")
            let g = VaultStore(dir: Baseline.root.appendingPathComponent("phone"), secrets: keys)
            let scanned = try splitQr(text: code)
            guard let st = try g.find(name: scanned.vaultName, key: keys.quickKey().provider(AuthGrant(context: nil))).vault else { throw VaultNameError.missing }
            let hosts = FixedHosts(hosts: [("loop", .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!))])
            let a = try await UnlockGuest.answer(qr: scanned.qr, identity: keys.identity(), stored: st, name: "Bench Phone", locator: hosts,
                                                 approve: { _ in true }, rename: nil)
            return a
        }
        let listed = await clock.drawn { self.screen == .unlocked && ListProbe.count == n }
        let second = Double(listed - t0) / 1e6
        Baseline.result("unlock 1: name entered to code shown, drawn", first)
        Baseline.result("unlock 2: code answered to list shown, drawn", second)
        Baseline.result("unlock 1+2", first + second)
        let end = await clock.settled(since: t0, atLeast: listed)
        Baseline.result("unlock 2: code answered to list shown, settled", Double(end - t0) / 1e6)
        // The other device answered only: it holds no list, does no more work, and hangs up.
        if case .unlocked(let o) = try await phone.value { o.channel.close() }
        while quickBuilding || device?.state.quickBuilding == true { await pause(0.2) }
        await pause(0.7)
        if let dir = Baseline.env["VULTI_BENCH_SHOT"] { shot(dir, "list") }

        func press(_ what: String, _ nav: String, _ cond: @escaping () -> Bool) async {
            await timed(what, { self.benchNav = nav }, until: cond)
        }
        await press("list: open one letter (A)", "letter:A") { ListProbe.letter == "A" }
        await press("list: close it", "letter:") { ListProbe.letter == nil }
        await press("search: first key (\"a\")", "query:a") { ListProbe.query == "a" }
        await press("search: \"am\"", "query:am") { ListProbe.query == "am" }
        await press("search: \"amber\"", "query:amber") { ListProbe.query == "amber" }
        if let dir = Baseline.env["VULTI_BENCH_SHOT"] { shot(dir, "search") }
        await press("search: matches every login (\"mail\")", "query:mail") { ListProbe.query == "mail" }
        await press("search: cleared", "query:") { ListProbe.query == "" }
        // Every row at once: minutes of work at 10,000 logins, so only the small vault.
        if n <= 1000 {
            await press("list: every row (All)", "letter:" + LetterTiles.all) { ListProbe.letter == LetterTiles.all }
            if let dir = Baseline.env["VULTI_BENCH_SHOT"] { shot(dir, "all") }
        }
        let t = DispatchTime.now().uptimeNanoseconds
        lock()
        let locked = await clock.drawn { self.screen == .locked }
        Baseline.result("lock, drawn", Double(locked - t) / 1e6)
    }

    /// This app's own window as the window server has it (as scripts/shots/patch.py), test data only.
    private func shot(_ dir: String, _ name: String) {
        guard let w = NSApp.windows.first(where: { $0.isVisible && $0.frame.height > 400 }) else { return }
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"),
              let img = unsafeBitCast(sym, to: Fn.self)(.null, 1 << 3, UInt32(w.windowNumber), 1 | (1 << 3))?.takeRetainedValue() else { return }
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name)-\(Baseline.n).png"))
    }
}
