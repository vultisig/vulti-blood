// The released watch app's engine (CosignWatch.swift and what it needs, as they are) with the phone's engine in Blood.
import CryptoKit
import Foundation
import BloodPhone

setvbuf(stdout, nil, _IOLBF, 0)
nonisolated(unsafe) var good = 0, bad = 0
let verbose = CommandLine.arguments.contains("-v")
private let counting = NSLock()
func check(_ ok: Bool, _ what: String) { counting.lock(); defer { counting.unlock() }; if ok { good += 1 } else { bad += 1 }; if !ok || verbose { print(ok ? "ok    \(what)" : "WRONG \(what)") } }
func eventually(_ seconds: Double = 5, _ ok: () -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end { if ok() { return true }; try? await Task.sleep(nanoseconds: 3_000_000) }
    return ok()
}

/// The watch's messages to the phone; and which of the phone's get lost.
final class Line: MessageLink, @unchecked Sendable {
    let maxMessage: Int
    weak var phone: BloodPhone?, watch: WatchLink?
    private let lock = NSLock(); private var _up = true, _lose = 0, _kinds: [UInt8] = []
    init(_ most: Int) { maxMessage = most }
    var up: Bool { get { lock.withLock { _up } } set { lock.withLock { _up = newValue } } }
    /// The next offers that go missing, with nothing said of it.
    var lose: Int { get { lock.withLock { _lose } } set { lock.withLock { _lose = newValue } } }
    var kinds: [UInt8] { get { lock.withLock { _kinds } } set { lock.withLock { _kinds = newValue } } }
    func send(_ m: Data) async throws {
        guard up, let phone, m.count <= maxMessage else { throw ProtocolError.closed }
        phone.heard(m)
    }
    func toWatch(_ m: Data) throws {
        guard up, let watch, m.count <= maxMessage else { throw ProtocolError.closed }
        let gone = lock.withLock { () -> Bool in _kinds.append(m[m.startIndex]); if _lose > 0, m.first == 1 { _lose -= 1; return true }; return false }
        if !gone { watch.received(m) }
    }
}

final class Room: @unchecked Sendable {
    private let lock = NSLock(); private var _near = true, _front = true, _uwb = false, _asked: [String] = [], _events: [CosignerServe.Event] = [], _air: Set<Data> = [], _name: String? = "Al's watch", _joined: [String] = []
    private func get<T>(_ f: () -> T) -> T { lock.withLock(f) }
    var near: Bool { get { get { _near } } set { get { _near = newValue } } }
    var front: Bool { get { get { _front } } set { get { _front = newValue } } }
    var uwb: Bool { get { get { _uwb } } set { get { _uwb = newValue } } }
    var name: String? { get { get { _name } } set { get { _name = newValue } } }
    var asked: [String] { get { _asked } }
    var joined: [String] { get { get { _joined } } set { get { _joined = newValue } } }
    var events: [CosignerServe.Event] { get { _events } }
    func ask(_ s: String) { get { _asked.append(s) } }
    func join(_ s: String) { get { _joined.append(s) } }
    func event(_ e: CosignerServe.Event) { get { _events.append(e) } }
    func say(_ t: Data) { get { _ = _air.insert(t) } }
    func heard(_ t: Data) -> Bool { get { _near && _air.contains(t) } }
}
struct Radio: NearRadio {
    let room: Room
    struct Ranging: NearRanging {
        let token = Wire.random(32), room: Room
        func comes(within metres: Double, of peer: Data, for seconds: Double) async -> Bool { room.heard(peer) }
    }
    func ranging() async -> NearRanging? { room.uwb ? Ranging(room: room) : nil }
    func hears(_ token: Data, within seconds: Double) async -> Bool {
        for _ in 0..<60 { if room.heard(token) { return true }; if !room.near { return false }; try? await Task.sleep(nanoseconds: 5_000_000) }
        return false
    }
    func advertise(_ token: Data, for seconds: Double) async -> Bool { true }
}

/// The vault's other device, by its identity.
let mac = try! ownIdentity(identity: SoftwareIdentity())

/// The two in one room: what the app does with the engine's news of the radios is done here.
final class Pair: @unchecked Sendable {
    let line: Line, room = Room(), phone: BloodPhone, watchLink: WatchLink, watch: CosignWatch, store = CosignerStore(secrets: MemorySecrets()), me = SoftwareIdentity(), pin: Data
    /// The phone has UWB too.
    var phoneRanges = true
    private var radio: Task<Void, Never>?
    init(most: Int) throws {
        line = Line(most); phone = try BloodPhone(name: "Al's iPhone", most: most); watchLink = WatchLink(line)
        let room = room, me = me
        pin = try ownIdentity(identity: me)
        watch = CosignWatch(link: watchLink, identity: { me }, store: store, radio: Radio(room: room), hooks: .init(
            ask: { room.ask($0); return room.name }, joined: { room.join($0.map { "\($0)" } ?? "") }, changed: {}, event: { room.event($0) }, foreground: { room.front }))
        line.phone = phone; line.watch = watchLink
        phone.send = { [line] in try line.toWatch($0) }
        phone.air = { room.say($0) }
        radio = Task.detached { [weak self] in
            while !Task.isCancelled, let self {
                if case .range(let ask, _)? = self.phone.take({ if case .range = $0 { true } else { false } }) {
                    let t = self.phoneRanges ? Wire.random(32) : Data()
                    if !t.isEmpty { self.room.say(t) }
                    self.phone.ranged(ask, token: t)
                }
                self.phone.tick()
                try? await Task.sleep(nanoseconds: 3_000_000)
            }
        }
    }
    func end() { radio?.cancel(); watch.close() }
    /// The first news that `f` wants, of those to come.
    func news(_ f: @escaping (News) -> Bool) async -> News? {
        var got: News?
        _ = await eventually { got = phone.take(f); return got != nil }
        return got
    }
    /// The watch joins the vault, as "Al's watch". What the phone keeps of it, or nil.
    func join(_ v: BloodVault, mark: String, taken: [UInt8] = []) async throws -> Known? {
        phone.active(true)
        guard let new = phone.add(v, owners: [1: phone.pin, 2: mac], names: [1: "Al's iPhone", 2: "Al's Mac"], mark: mark, taken: taken) else { check(false, "an id for the watch"); return nil }
        secretBytes(new.seed, "the enrolment's seed")
        phone.offerWatch(other: 2)
        guard case .part(let id, let seed, let key, let pin, let name)? = await news({ if case .part = $0 { true } else { false } }) else { check(false, "the watch answers the offer"); return nil }
        check(id == new.id && seed == new.seed && pin == self.pin && name == "Al's watch" && key.count == 65, "the other member is asked: id, seed, the watch's key, who it is")
        phone.part(id % 2 == 0 ? try v.otherPart(id, seed: seed, key: key) : phone.enginePart(v, id, seed: seed, key: key))
        guard case .added(let aid, let apin, let akey, let aname, let epoch)? = await news({ if case .added = $0 { true } else { false } }) else { check(false, "the watch joins"); return nil }
        check(aid == id && apin == pin && akey == key && aname == name && epoch == v.epoch, "added: what the phone keeps of it")
        check(await eventually { !room.joined.isEmpty } && room.joined.last == "", "the watch says it joined")
        room.joined = []
        let kept = store.find(vaultKey: v.vaultKey)
        check(kept?.id == id && kept?.epoch == v.epoch && kept?.partPublic == key && kept?.owners.count == 2 && kept?.challenges.count == 2 && kept?.names[1] == "Al's iPhone", "the watch's store")
        if let t = kept?.pieces["entry-0"] { secret(Data(t.secret.utf8), "the watch's piece") }
        check(kept?.marks == [mark] && kept?.pieces.count == 1 && kept?.pieces["entry-0"]?.piece == id, "with the mark, and its piece of the code")
        return Known(id: id, pin: pin, name: name, epoch: epoch)
    }
    func open(_ id: UInt8) async -> Bool { await eventually { phone.connected == id && watch.connected } }
    func unlock(_ v: BloodVault, mark: String, decoy: Bool = false) async -> News? {
        phone.unlock(v, decoy: decoy, mark: mark)
        return await news { switch $0 { case .unlocked, .noUnlock: true; default: false } }
    }
    func code(_ v: BloodVault, _ n: Int = 0) async -> News? {
        let mine = BloodPhone.Mine(v, n); secret(Data(mine.text.utf8), "the phone's piece")
        phone.code(mine)
        return await news { switch $0 { case .code, .noCode: true; default: false } }
    }
}

func whole(_ n: Int) async throws {
    let p = try Pair(most: n % 2 == 0 ? 1500 : 60_000), v = try BloodVault()
    defer { p.end() }
    try secrets(v)
    p.phone.home("home", []); p.phone.active(true); p.watchLink.here()
    try await Task.sleep(nanoseconds: 20_000_000)
    check(p.phone.connected == nil && p.phone.sent == 0 && p.room.asked.isEmpty, "with no co-signer the phone says nothing")
    // Joining, by an id that nobody had.
    let taken = (6..<(6 + UInt8(n % 10))).map { $0 }
    guard var k = try await p.join(v, mark: "home", taken: taken) else { return }
    check(k.id == 6 + UInt8(n % 10) && p.room.asked == ["Al's iPhone"], "the first id that was never used, and the watch asked once")

    // The session, and unlocks over it.
    p.phone.home("home", [k])
    guard await p.open(k.id) else { check(false, "a session"); return }
    let first = await p.unlock(v, mark: "home")
    check(first == .unlocked(id: k.id, name: "Al's watch", near: "ble", opens: true), "unlocked with the watch: \(first as Any)")
    p.room.uwb = true
    var got = await p.unlock(v, mark: "home")
    check(got == .unlocked(id: k.id, name: "Al's watch", near: "uwb", opens: true), "and by UWB: \(got as Any)")
    // The watch has UWB and the phone has none.
    p.phoneRanges = false; got = await p.unlock(v, mark: "home")
    check(got == .unlocked(id: k.id, name: "Al's watch", near: "ble", opens: true), "by Bluetooth when the phone has no UWB: \(got as Any)")
    p.phoneRanges = true; p.room.uwb = false
    if case .unlocked(_, _, _, let opens)? = await p.unlock(v, mark: "home", decoy: true) { check(!opens, "the second vault opens the same way, and is not the first") } else { check(false, "the second vault") }
    p.room.near = false; got = await p.unlock(v, mark: "home"); check(got == .noUnlock, "too far: no"); p.room.near = true
    p.room.front = false; got = await p.unlock(v, mark: "home"); check(got == .noUnlock, "not in front: no"); p.room.front = true
    got = await p.unlock(try BloodVault(), mark: "home"); check(got == .noUnlock, "another vault: no")
    got = await p.unlock(v, mark: "work"); check(got == first, "a mark that the watch does not know: it goes by the challenge")
    check(await p.unlock(v, mark: "home") == first, "and it still helps")

    // A code.
    got = await p.code(v); check(got == .code(secret: BloodVault.secret, whole: true, id: k.id, name: "Al's watch"), "a code: \(got as Any)")
    /// All that is on its way has gone.
    func settled() async -> Int { var n = -1; while n != p.phone.sent { n = p.phone.sent; try? await Task.sleep(nanoseconds: 60_000_000) }; return n }
    let had = await settled()
    p.phone.givePieces(v, mark: "home")
    let sent = await settled()
    check(sent > had, "the pieces are sent"); p.phone.givePieces(v, mark: "home")
    let again = await settled()
    check(again == sent, "the same pieces are not sent again")
    let more = try BloodVault(codes: 3)
    p.phone.givePieces(more, mark: "work")
    let other = await settled()
    check(other == sent, "nor those of a vault that is not in front")
    check(await p.code(v) == .code(secret: BloodVault.secret, whole: true, id: k.id, name: "Al's watch"), "the code again, from the pieces sent since")
    p.room.near = false; got = await p.code(v); p.room.near = true
    check(got == .noCode, "too far: no code")

    // Added again under another number while its session is open (after a key change; or its old number was just taken out).
    if n % 2 == 0 {
        let old = k
        guard let new = try await p.join(v, mark: "home", taken: Array(6...old.id)) else { return }
        check(new.id == old.id + 1 && p.phone.connected == old.id, "added again: a new number, and the session from before is still open")
        p.phone.home("home", [new])
        check(p.phone.connected == new.id && p.watch.connected, "added again: the session is the new number's")
        p.phone.givePieces(v, mark: "home"); _ = await settled()
        check(await p.unlock(v, mark: "home") == .unlocked(id: new.id, name: "Al's watch", near: "ble", opens: true), "added again: it unlocks over that session")
        check(await p.code(v) == .code(secret: BloodVault.secret, whole: true, id: new.id, name: "Al's watch"), "added again: and gives its piece")
        // Both numbers in the records, till they are put together: the session's own stays, or it changes at each look and the pieces go again.
        for all in [[new, old], [old, new], [new, old]] { p.phone.home("home", all); check(p.phone.connected == new.id, "two records of one watch: the session keeps its number") }
        p.phone.home("home", [new]); k = new
    }

    // The key changes: the watch's share is of the old one.
    try v.newKeys()
    let before = p.phone.sent
    got = await p.unlock(v, mark: "home"); check(got == .noUnlock && p.phone.sent == before, "after a key change its share is not asked")
    p.phone.home("home", [k, Known(id: k.id == 15 ? 6 : k.id + 1, pin: mac, name: "Another", epoch: v.epoch)])
    got = await p.unlock(v, mark: "home"); check(got == .noUnlock && p.phone.sent == before, "nor when another co-signer has a new one, which is not here")
    p.phone.home("home", [k])

    // Set up again after that, under its own number, over the session there is: the watch asks nobody.
    guard let key = p.store.find(vaultKey: v.vaultKey)?.partPublic else { check(false, "the watch's key"); return }
    func anew(_ pin: Data, id: UInt8, from: UInt32) -> (id: UInt8, seed: Data)? {
        let kept = "{\"id\":\(id),\"pin\":\"\(pin.base64EncodedString())\",\"key\":\"\(key.base64EncodedString())\",\"name\":\"Al's watch\",\"at\":1,\"epoch\":\(from)}"
        return p.phone.add(v, owners: [1: p.phone.pin, 2: mac], names: [1: "Al's iPhone", 2: "Al's Mac"], mark: "home", again: kept)
    }
    func given(_ wrong: Bool = false) async -> News? {
        p.phone.offerWatch(other: 2)
        guard case .part(let id, let seed, let to, _, _)? = await p.news({ if case .part = $0 { true } else { false } }) else { return nil }
        p.phone.part(wrong ? Wire.random(200) : (try? v.otherPart(id, seed: seed, key: to)) ?? Data())
        return await p.news { switch $0 { case .added, .notAdded: true; default: false } }
    }
    let asked = p.room.asked.count
    check(anew(mac, id: k.id, from: k.epoch) == nil && anew(p.pin, id: k.id == 15 ? 6 : k.id + 1, from: k.epoch) == nil, "set up again: not another's record, nor another number")
    check(anew(p.pin, id: k.id, from: v.epoch) == nil, "set up again: not for an epoch that is no greater")
    _ = anew(p.pin, id: k.id, from: k.epoch)
    got = await given(true); check(got == .notAdded("Refused") && p.phone.connected == k.id, "set up again: a bad part is refused, and the session stays: \(got as Any)")
    check(anew(p.pin, id: k.id, from: k.epoch)?.id == k.id, "set up again: under its own number")
    got = await given()
    check(got == .added(id: k.id, pin: p.pin, key: key, name: "Al's watch", epoch: v.epoch), "set up again: the watch has it: \(got as Any)")
    let held = p.store.find(vaultKey: v.vaultKey)
    check(held?.epoch == v.epoch && held?.id == k.id && held?.partPublic == key && p.room.asked.count == asked, "set up again: the watch's store, and nobody was asked there")
    // The same once more, as after an answer that was lost: it holds that epoch, and says no.
    _ = anew(p.pin, id: k.id, from: k.epoch)
    got = await given(); check(got == .notAdded("Refused"), "set up again: twice for one epoch is refused: \(got as Any)")
    k.epoch = v.epoch
    p.phone.home("home", [k])
    got = await p.unlock(v, mark: "home"); check(got == .unlocked(id: k.id, name: "Al's watch", near: "ble", opens: true), "set up again: and it opens the vault: \(got as Any)")
    p.phone.givePieces(v, mark: "home"); _ = await settled()
    got = await p.code(v); check(got == .code(secret: BloodVault.secret, whole: true, id: k.id, name: "Al's watch"), "set up again: and gives the code's piece: \(got as Any)")

    // The app away and back.
    p.phone.active(false)
    check(await eventually { p.phone.connected == nil && !p.watch.connected }, "the app away: the session ends on both")
    p.phone.active(true)
    check(await p.open(k.id), "and opens again")
    p.watch.close()
    check(await eventually { p.phone.connected == nil }, "the watch app away: the phone sees it")
    p.phone.wait(1100)
    check(await p.open(k.id), "a second later there is a session again")
    // Offers that get lost: another after 8 s and 1 s.
    p.phone.active(false); _ = await eventually { !p.watch.connected }
    p.line.lose = 1; p.phone.active(true)
    try await Task.sleep(nanoseconds: 30_000_000)
    check(p.phone.connected == nil, "an offer that got lost")
    p.phone.wait(8000); p.phone.wait(1100)
    check(await p.open(k.id), "is made again")

    // Another vault in front.
    p.phone.home("work", [])
    check(await eventually { p.phone.connected == nil && !p.watch.connected }, "another vault in front: the session ends")
    p.phone.home("home", [k])
    check(await p.open(k.id), "and back")
    k.name = "Wrist"
    p.phone.home("home", [])
    check(await eventually { p.phone.connected == nil && !p.watch.connected }, "removed here: nothing more goes over its session")
    // Removed, and heard for its Stop alone: a session with nothing in it, and no watch of this phone's. Then its Stop.
    p.phone.listen([k])
    check(await eventually { p.watch.connected } && p.phone.connected == nil, "removed: it is listened to, and is no watch")
    p.phone.forget()
    got = await p.unlock(v, mark: "home"); check(got == .noUnlock, "removed: it is not asked")
    if n % 2 == 1 {
        p.watch.stop(vaultKey: v.vaultKey)
        let gone = await p.news { if case .erased = $0 { true } else { false } }
        check(gone == .erased(id: k.id, pin: p.pin) && p.store.all().isEmpty, "removed: its Stop is heard: \(gone as Any)")
        check(await eventually { !p.watch.connected }, "removed: and then nobody is listened to")
        return
    }
    p.phone.listen([])
    check(await eventually { !p.watch.connected }, "removed: locked, nobody is listened to")
    p.phone.home("home", [k]); _ = await p.open(k.id)
    p.phone.forget()
    p.watch.stop(vaultKey: v.vaultKey)
    let left = await p.news { if case .left = $0 { true } else { false } }
    check(left == .left(id: k.id, pin: p.pin, marks: ["home", "home"]) , "stopped at the watch: \(left as Any)")
    check(await eventually { p.store.all().isEmpty && p.phone.connected == nil }, "and its share is gone")
}

/// Two vaults of one phone with one watch.
func two(_ n: Int) async throws {
    let p = try Pair(most: 1500), home = try BloodVault(), work = try BloodVault()
    defer { p.end() }
    p.phone.home("home", [])
    guard let a = try await p.join(home, mark: "home") else { return }
    p.phone.home("work", [])
    guard let b = try await p.join(work, mark: "work", taken: [6, 7]) else { return }
    check(a.id == 6 && b.id == 8, "two vaults: an id in each")
    for (v, k, m) in [(home, a, "home"), (work, b, "work"), (home, a, "home")] {
        p.phone.home(m, [k])
        guard await p.open(k.id) else { check(false, "two vaults: a session for \(m)"); return }
        check(await p.unlock(v, mark: m) == .unlocked(id: k.id, name: "Al's watch", near: "ble", opens: true), "two vaults: \(m) opens")
        check(await p.code(v) == .code(secret: BloodVault.secret, whole: true, id: k.id, name: "Al's watch"), "two vaults: a code of \(m)")
    }
    p.watch.stop(vaultKey: work.vaultKey)
    let left = await p.news { if case .left = $0 { true } else { false } }
    if case .left(_, _, let marks)? = left { check(Set(marks) == ["work"], "two vaults: it says which one it left: \(marks)") } else { check(false, "two vaults: left") }
    check(p.store.all().count == 1, "two vaults: and keeps the other")
}

/// Adding that comes to nothing.
func refused(_ n: Int) async throws {
    let p = try Pair(most: 1500), v = try BloodVault(), owners: [UInt8: Data] = [1: p.phone.pin, 2: mac], names: [UInt8: String] = [1: "a", 2: "b"]
    defer { p.end() }
    /// The watch's side of the one before is over: until then it takes no offer.
    func over(_ what: String) async { check(await eventually { !p.room.joined.isEmpty } && p.room.joined.first != "", what + ": the watch's own end: \(p.room.joined)"); p.room.joined = []; try? await Task.sleep(nanoseconds: 20_000_000); p.phone.forget() }
    func isEnd(_ m: News) -> Bool { switch m { case .added, .notAdded, .declined: true; default: false } }
    p.phone.active(true)
    // Cancel on the watch; and Cancel is not the last word.
    p.room.name = nil
    _ = p.phone.add(v, owners: owners, names: names, mark: "home"); p.phone.offerWatch(other: 2)
    check(await p.news(isEnd) == .declined && p.store.all().isEmpty, "Cancel on the watch")
    p.room.name = "Al's watch"; p.watchLink.here()
    var part = await p.news { if case .part = $0 { true } else { false } }
    check(part != nil, "the same offer again when the watch app comes to the front")
    // Cancelled on the phone, while the watch waits.
    p.phone.cancel()
    await over("cancelled on the phone")
    check(p.store.all().isEmpty, "and the watch keeps nothing")
    // The other member says no.
    _ = p.phone.add(v, owners: owners, names: names, mark: "home"); p.phone.offerWatch(other: 2)
    part = await p.news { if case .part = $0 { true } else { false } }
    p.phone.part(Data())
    check(await p.news(isEnd) == .notAdded("Denied"), "the other member says no: the phone's own end")
    await over("the other member says no")
    // A part that is not one.
    _ = p.phone.add(v, owners: owners, names: names, mark: "home"); p.phone.offerWatch(other: 2)
    part = await p.news { if case .part = $0 { true } else { false } }
    p.phone.part(Wire.random(200))
    let end = await p.news(isEnd)
    if case .notAdded? = end { check(p.store.all().isEmpty, "a bad part: \(end as Any)") } else { check(false, "a bad part: \(end as Any)") }
    await over("a bad part")
    // The watch goes away in the middle; and nobody answers at all.
    _ = p.phone.add(v, owners: owners, names: names, mark: "home"); p.phone.offerWatch(other: 2)
    part = await p.news { if case .part = $0 { true } else { false } }
    p.watch.close()
    check(await p.news(isEnd) == .notAdded("Connection closed"), "the watch goes away")
    await over("the watch goes away")
    _ = p.phone.add(v, owners: owners, names: names, mark: "home"); p.phone.offerWatch(other: 2)
    part = await p.news { if case .part = $0 { true } else { false } }
    p.phone.wait(61_000)
    check(await p.news(isEnd) == .notAdded("Timed out"), "nobody answers for a minute")
    await over("nobody answers")
    // Every id was used.
    check(p.phone.add(v, owners: owners, names: names, mark: "home", taken: Array(6...15)) == nil, "no id is left")
    // A data message whose count is not the next: that stream is closed at once, whatever is in it.
    let id = Wire.random(16); p.line.kinds = []
    p.phone.heard(Data([3]) + id); p.phone.heard(Data([4]) + id + Data([0, 0, 0, 0, 9])); try await Task.sleep(nanoseconds: 20_000_000)
    check(p.line.kinds.isEmpty, "a message in its order is taken")
    p.phone.heard(Data([4]) + id + Data([0, 0, 0, 2, 9]))
    check(await eventually { p.line.kinds == [5] }, "one out of order closes the stream: \(p.line.kinds)")
    // Anything at all from the other side: it is refused, and the engine goes on.
    var g = SystemRandomNumberGenerator()
    for i in 0..<2000 {
        var m = Data([UInt8(i % 8)]) + Wire.random(16) + Wire.random(Int.random(in: 0..<80, using: &g))
        if i % 5 == 0 { m = Data([3]) + Data(count: 16) } else if i % 5 == 1 { m = Data([4]) + Data(count: 16) + Data([0, 0, 0, UInt8(i % 3)]) + Wire.random(40) } else if i % 7 == 0 { m = Data(m.prefix(i % 18)) }
        p.phone.heard(m)
    }
    p.phone.wait(16_000)
    check(p.phone.connected == nil, "2,000 bad messages")
    let v2 = try BloodVault()
    check(try await p.join(v2, mark: "home") != nil, "and a watch joins after them")
}

let rounds = CommandLine.arguments.dropFirst().compactMap { Int($0) }.first ?? 10
Log.enabled = CommandLine.arguments.contains("--log")
if CommandLine.arguments.contains("--speed") { do { try await speed(rounds) } catch { print("speed stopped: \(error)"); exit(1) }; exit(0) }
if let at = CommandLine.arguments.firstIndex(of: "--other") {
    do { try await other(Array(CommandLine.arguments[(at + 1)...])) } catch { check(false, "other stopped: \(error)") }
    print("phone, and the watch as a program: \(good + bad) checks, \(bad) wrong"); exit(bad == 0 ? 0 : 1)
}
secret(Data(BloodVault.secret.utf8), "the whole code")
let from = Date()
// Alone, since the watch's messages are looked at one by one.
for n in 0..<max(1, rounds / 4) { do { try await messages(n); try await helping(n) } catch { check(false, "messages stopped: \(error)") } }
await withTaskGroup(of: Void.self) { g in
    for n in 0..<rounds {
        if n % 4 == 3 { await g.next() }
        g.addTask { do { try await whole(n); try await two(n); try await refused(n) } catch { check(false, "round \(n) stopped: \(error)") } }
    }
}
if looking { let (n, all) = found(); check(n == 0, "blocks freed by the library with a secret in them: \(n)"); print("freed: \(all) blocks looked at, \(n) with a secret; the stack after \(onStack().times) calls, \(onStack().deep) bytes deep in the mean: \(onStack().found). In registers after a call, which is said and not counted as wrong: \(onStack().registers)"); check(onStack().found == 0 && onStack().deep > 1000, "secrets on the stack") }
print("phone: \(rounds) rounds, \(good + bad) checks, \(bad) wrong; \(String(format: "%.1f", Date().timeIntervalSince(from))) s")
exit(bad == 0 ? 0 : 1)
