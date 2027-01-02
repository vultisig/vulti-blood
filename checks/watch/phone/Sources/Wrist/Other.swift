// The phone's engine with a watch that is another program: messages over its stdin and stdout, each with its length before it (../../KotlinWatch.kt).
// It is added, opens the vault, is left out by a change of the keys, and is set up again under its own number with nothing asked there.
import BloodPhone
import Foundation

final class Program: @unchecked Sendable {
    let process = Process(), to = Pipe(), from = Pipe(), lock = NSLock()
    private var _notes: [String] = []
    var notes: [String] { lock.withLock { _notes } }
    func note(_ start: String) -> String? { notes.last { $0.hasPrefix(start) } }
    func send(_ m: Data) { var n = UInt32(m.count).bigEndian; lock.withLock { to.fileHandleForWriting.write(Data(bytes: &n, count: 4) + m) } }
    init(_ command: [String], _ heard: @escaping @Sendable (Data) -> Void) throws {
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env"); process.arguments = command
        process.standardInput = to; process.standardOutput = from
        try process.run()
        Thread.detachNewThread { [self] in
            func read(_ n: Int) -> Data? { var d = Data(); while d.count < n { let x = from.fileHandleForReading.readData(ofLength: n - d.count); if x.isEmpty { return nil }; d += x }; return d }
            while let h = read(4), let m = read(h.reduce(0) { $0 << 8 | Int($1) }) {
                if m.first == 200 { lock.withLock { _notes.append(String(decoding: m.dropFirst(), as: UTF8.self)) } } else { heard(Data(m)) }
            }
        }
    }
}

func other(_ command: [String]) async throws {
    let phone = try BloodPhone(name: "Al's Pixel", most: 1500), v = try BloodVault()
    let watch = try Program(command) { phone.heard($0) }
    defer { watch.to.fileHandleForWriting.closeFile(); watch.process.waitUntilExit() }
    phone.send = { watch.send($0) }
    let clock = Task.detached { while !Task.isCancelled { phone.tick(); try? await Task.sleep(nanoseconds: 3_000_000) } }
    defer { clock.cancel() }
    // As the app makes it, of the vault: this watch takes no other.
    let home = "0123456789abcdef"
    func news(_ f: @escaping (News) -> Bool) async -> News? { var got: News?; _ = await eventually(20) { got = phone.take(f); return got != nil }; return got }
    func given(_ wrong: Bool = false) async -> News? {
        phone.offerWatch(other: 2)
        guard case .part(let id, let seed, let key, _, _)? = await news({ if case .part = $0 { true } else { false } }) else { return nil }
        phone.part(wrong ? Wire.random(200) : (try? v.otherPart(id, seed: seed, key: key)) ?? Data())
        return await news { switch $0 { case .added, .notAdded: true; default: false } }
    }
    func add(_ kept: String? = nil) -> UInt8? { phone.add(v, owners: [1: phone.pin, 2: mac], names: [1: "Al's Pixel", 2: "Al's Mac"], mark: home, again: kept)?.id }
    func stored() async -> String { let n = watch.notes.count; watch.send(Data([200])); _ = await eventually { watch.notes.count > n && watch.notes.last!.hasPrefix("store") }; return watch.notes.last ?? "" }
    func unlocked() async -> News? { phone.unlock(v, mark: home); return await news { switch $0 { case .unlocked, .noUnlock: true; default: false } } }

    phone.home(home, []); phone.active(true)
    _ = await eventually(20) { phone.take { _ in false } != nil || watch.process.isRunning }
    check(add() == 6, "other: an id")
    guard case .added(let id, let pin, let key, let name, let epoch)? = await given() else { check(false, "other: it joins"); return }
    check(await eventually { watch.note("joined") == "joined " } && watch.notes.filter { $0 == "asked" }.count == 1, "other: it joined, asked once")
    var k = Known(id: id, pin: pin, name: name, epoch: epoch)
    let opened = News.unlocked(id: id, name: name, near: "ble", opens: true)
    phone.home(home, [k])
    check(await eventually(20) { phone.connected == id }, "other: a session")
    var got = await unlocked(); check(got == opened, "other: it opens the vault: \(got as Any)")
    func code() async -> News? {
        phone.givePieces(v, mark: home); try? await Task.sleep(nanoseconds: 300_000_000)
        phone.code(BloodPhone.Mine(v))
        return await news { switch $0 { case .code, .noCode: true; default: false } }
    }
    let whole = News.code(secret: BloodVault.secret, whole: true, id: id, name: name)
    got = await code(); check(got == whole, "other: and gives the code's piece: \(got as Any)")
    try v.newKeys()
    got = await unlocked(); check(got == .noUnlock, "other: after new keys it does not")
    let kept = "{\"id\":\(id),\"pin\":\"\(pin.base64EncodedString())\",\"key\":\"\(key.base64EncodedString())\",\"name\":\"\(name)\",\"at\":1,\"epoch\":\(epoch)}"
    _ = add(kept); got = await given(true)
    check(got == .notAdded("Refused") && phone.connected == id, "other: a bad part is refused, and the session stays: \(got as Any)")
    var store = await stored(); check(store == "store \(id) \(epoch)", "other: and it keeps what it had: \(store)")
    check(add(kept) == id, "other: again, under its number")
    got = await given(); check(got == .added(id: id, pin: pin, key: key, name: name, epoch: v.epoch), "other: it has the new share: \(got as Any)")
    store = await stored(); check(store == "store \(id) \(v.epoch)" && watch.notes.filter { $0 == "asked" }.count == 1, "other: its store, and nobody was asked again: \(store)")
    _ = add(kept); got = await given(); check(got == .notAdded("Refused"), "other: twice for one epoch is refused: \(got as Any)")
    k.epoch = v.epoch; phone.home(home, [k])
    got = await unlocked(); check(got == opened, "other: and it opens the vault: \(got as Any)")
    got = await code(); check(got == whole, "other: and the code's piece: \(got as Any)")
    // Removed, and heard for its Stop alone.
    phone.home(home, [])
    check(await eventually { phone.connected == nil }, "other: removed, its session ends")
    phone.forget(); phone.listen([k])
    try await Task.sleep(nanoseconds: 1_500_000_000)
    got = await unlocked(); check(got == .noUnlock && phone.connected == nil, "other: it is no watch, and is not asked")
    watch.send(Data([201]))
    got = await news { if case .erased = $0 { true } else { false } }
    check(got == .erased(id: id, pin: pin), "other: its Stop is heard: \(got as Any)")
}
