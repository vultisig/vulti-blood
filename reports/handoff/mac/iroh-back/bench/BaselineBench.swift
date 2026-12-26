// Core-level times (added to a copy of apple/Harness by build.sh): the apps'
// engines with no screens, two test devices in this process.
//   --baseline core N      unlock, reading the vault, the list, a search
//   --baseline bonjour N   automatic sync found over Bonjour
//   --baseline tailcat N   automatic sync over tailcat (relay on this Mac)
import Foundation
import Network

enum BaselineBench {
    static let words = ["amber", "bridge", "copper", "delta", "ember", "falcon", "garnet", "harbor", "island", "juniper", "kettle", "lantern", "meadow",
                        "nickel", "orchid", "pepper", "quartz", "ribbon", "saddle", "timber", "umbra", "velvet", "walnut", "xenon", "yarrow", "zephyr"]
    /// The same logins as the timing app's (BaselineDriver.swift).
    static func logins(_ n: Int) -> [Entry] {
        let now = VaultOps.now()
        return (0..<n).map { i in
            let site = i * 4 / 5
            return EntryList.new(site: "\(words[site % 26])\(site).example", username: "user\(i % 97)@mail.example",
                                 password: "Test-\(i)-\(words[i % 26])-\(words[(i / 26) % 26])!", now: now - UInt64(i))
        }
    }

    static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
    static func ms(_ t: UInt64) -> Double { Double(now() - t) / 1e6 }
    static func result(_ n: Int, _ what: String, _ ms: Double) { print(String(format: "RESULT\t%d\t%@\t%.2f", n, what, ms)) }
    /// Polls every millisecond.
    static func until(_ seconds: Double, _ what: String, _ cond: () -> Bool) async {
        let t = now()
        while !cond() {
            if ms(t) > seconds * 1000 { check(false, "\(what): not within \(Int(seconds)) s") }
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
    }
    static func quiet(_ p: Pair) async { await until(600, "the quick store") { !p.host.state.quickBuilding && !p.guest.state.quickBuilding } }

    static func run(_ what: String, _ n: Int) async throws {
        switch what {
        case "core": try await core(n)
        case "bonjour": try await sync(n, tailcat: false)
        case "tailcat": try await sync(n, tailcat: true)
        case "iroh": try await sync(n, tailcat: true, iroh: true)
        default: check(false, "core, bonjour or tailcat")
        }
    }

    static func core(_ n: Int) async throws {
        let m = Device("Bench Mac"), p = Device("Bench Phone")
        _ = try await setUp("bench", host: m, guests: [p], devices: 2)
        var pair = try await unlock(host: m, guest: p, vault: "bench")
        var t = now()
        try await pair.host.saveAll(logins(n))
        result(n, "core: save all logins at once", ms(t))
        await until(600, "the first sync") { pair.guest.state.contents.entries.count >= n }
        await quiet(pair)
        pair.lock()

        t = now()
        pair = try await unlock(host: m, guest: p, vault: "bench")
        result(n, "core: unlock, both devices, code to both lists held", ms(t))
        check(pair.host.state.contents.entries.count == n && pair.guest.state.contents.entries.count == n, "both hold \(n) logins at once")
        await quiet(pair)

        // One device alone: every record of the vault read and put together.
        let session = pair.host.session, stored = await session.stored
        t = now()
        let read = try session.unlocked.reconcile(vault: stored.vault, log: stored.log, now: VaultOps.now())
        result(n, "core: read the whole vault (reconcile)", ms(t))
        check(read.entries.count == n, "it holds \(n)")

        // The list, by the code in the core and by the Swift the Release app uses (RustCore.list off).
        func median(_ f: () -> Int) -> Double {
            for _ in 0..<2 { _ = f() }
            return (0..<9).map { _ in let t = now(); let k = f(); let d = ms(t); precondition(k >= 0); return d }.sorted()[4]
        }
        func byCore(_ l: HeldList, _ q: String) -> Int { l.byCore(query: q, sort: .name, filter: .all, factor: nil, only: nil, shared: false, used: [:]).visible.count }
        func bySwift(_ l: HeldList, _ q: String) -> Int { ListBefore.view(l, query: q, sort: .name, filter: .all, factor: nil, only: nil, shared: false, used: [:]).visible.count }
        check(byCore(HeldList(read), "") == n && bySwift(HeldList(read), "") == n, "both lists show \(n)")
        result(n, "list: built and first shown, core", median { byCore(HeldList(read), "") })
        result(n, "list: built and first shown, Swift", median { bySwift(HeldList(read), "") })
        let held = HeldList(read)
        for q in ["a", "amber", "mail"] {
            check(byCore(held, q) == bySwift(held, q), "\"\(q)\": the same \(bySwift(held, q)) logins from both")
            // Another search before each, so neither answers from the last one.
            let blank = median { byCore(held, "\u{1}") }
            result(n, "search \"\(q)\", core", max(0, median { byCore(held, "\u{1}") + byCore(held, q) } - blank))
            result(n, "search \"\(q)\", Swift", median { bySwift(held, q) })
        }
        pair.lock()
    }

    /// Two unlocked devices of one vault that have no link: the phone hosts
    /// automatic sync, the Mac finds it and links, as the apps do.
    static func sync(_ n: Int, tailcat: Bool, iroh: Bool = false) async throws {
        let way = iroh ? "iroh" : tailcat ? "tailcat" : "Bonjour"
        let m = Device("Bench Mac"), p = Device("Bench Phone")
        _ = try await setUp("bench", host: m, guests: [p], devices: 2)
        let pair = try await unlock(host: m, guest: p, vault: "bench")
        let mac = pair.host, phone = pair.guest
        check(await settled(pair), "(both unlocked)")
        phone.currentLink?.close()
        await until(10, "the unlock's link closed") { !mac.isLinked(to: 2) && !phone.isLinked(to: 1) }
        // What the Mac has and the phone does not.
        try await mac.saveAll(logins(n))
        await quiet(pair)
        check(phone.state.contents.entries.isEmpty, "(the phone has none of them)")

        var nodes: [TailcatNode] = []
        if tailcat {
            let a = TailcatNode(secrets: m.store.secrets, iroh: iroh, tailcat: !iroh), b = TailcatNode(secrets: p.store.secrets, iroh: iroh, tailcat: !iroh)
            var t = now()
            let aa = await a.start()
            result(n, "\(way): a device's node started, first time", ms(t))
            t = now()
            let ab = await b.start()
            result(n, "\(way): the other device's", ms(t))
            guard aa != nil, let ab else { check(false, "both nodes start (is relay.sh's map there?)"); return }
            check(m.store.main.mainRoster() != nil, "(the Mac has its roster)")
            m.store.main.rememberTailcat(ab, for: 2)
            nodes = [a, b]
        }
        let events = AutoSyncTest.Events()
        let mKey = try m.key.publicKey()
        let node = nodes.first
        let guest = AutoSyncGuest(context: {
            AutoSyncContext(identity: m.identity, name: m.name, main: m.store.main, ownKey: mKey, unlocked: mac, tailcat: node?.address)
        }, events: { events.add($0) })
        // Bonjour: advertised and on every interface, as the app's; tailcat: this Mac's loopback only, not advertised.
        let host = try AutoSyncHost(device: phone, identity: p.identity, from: p.name, advertise: !tailcat, loopbackOnly: tailcat,
                                    tailcat: tailcat ? nodes[1] : nil)
        let browser = AutoSyncBrowser { e in Task.detached { _ = await guest.connect(e) } }
        let t0 = now()
        _ = try await host.start()
        if tailcat {
            let dialer = AutoSyncDialer(node: nodes[0], guest: guest, main: m.store.main, connected: { mac.isLinked(to: $0) })
            dialer.round()
        } else { browser.start() }
        await until(60, "linked over \(way)") { mac.isLinked(to: 2) && phone.isLinked(to: 1) }
        result(n, "\(way): host starts to linked", ms(t0))
        await until(600, "all \(n) logins over") { phone.state.contents.entries.count >= n }
        result(n, "\(way): host starts to all logins on the other device", ms(t0))
        await quiet(pair)
        try await Task.sleep(nanoseconds: 1_000_000_000)

        // One save, on the open link; the median of five.
        var ones: [Double] = []
        for i in 0..<5 {
            let e = EntryList.new(site: "one-more-\(i).example", username: "u", password: "Test-one-\(i)")
            let t = now()
            try await mac.save(e)
            await until(60, "one save over") { phone.state.contents.entries.count >= n + 1 + i }
            ones.append(ms(t))
            await quiet(pair)
            try await Task.sleep(nanoseconds: 300_000_000)
        }
        result(n, "\(way): one save to the other device, link open", ones.sorted()[2])
        print("route: \(mac.state.linkedLine ?? "-")")
        browser.stop(); guest.closeAll(); host.stop()
        pair.lock()
        nodes.forEach { $0.stop() }
    }
}
