#!/usr/bin/env python3
"""put.py CHECKOUT      the watch app of a checkout of vultisig/vulti at v26.9 shows its phone's ask while it is closed (decision 114). After watch/project.py and before
words-watch-local.py --apply; changes text only, and stops when a place is not as it knows it.

The iPhone sends it as for the watch's face: at once, some fifty times a day, where our complication is on the face, else as an ordinary transfer (watch/face).

What it sends, and nothing else:
    {"t": "asks", "id": <a new random text, at most 64 bytes>, "for": "unlock" | "code", "at": <seconds since 1970>}      a person asks here, and the watch app is not reachable
    {"t": "over", "id": <the same>}                                                                                       it is answered, cancelled or given up
The sealed question repeats the number as "of": a press on the notice is a yes to that question alone.
It waits for 40 s from the press; an ask older than 30 s (PhoneAsk.holds) shows nothing, and it asks over the sealed session once the watch app says that it is in front, as it does today.

No file is added, so neither project needs to hear of one: the two parts go to the end of VultiWatchApp.swift."""
import json, sys
from pathlib import Path
here = Path(__file__).resolve().parent
die = lambda s: sys.exit(f"notice: {s}")
if len(sys.argv) != 2: sys.exit(__doc__)
at = Path(sys.argv[1]); watch = at / "apple/Watch"
app, model, home = (watch / f for f in ("VultiWatchApp.swift", "WatchModel.swift", "WatchHome.swift"))
if "PhoneAsk" in app.read_text(): die("this checkout has it already")


def change(f, pairs):
    t = f.read_text()
    for a, b in pairs:
        if t.count(a) != 1: die(f"{f.name}: {t.count(a)} places, not one: {a.strip()[:70]!r}")
        t = t.replace(a, b)
    return t


shared = at / "apple/Shared/Core"; signer, engine = shared / "Cosigner.swift", shared / "CosignWatch.swift"
LOCKED = 'guard conditions.foreground else { return none("locked") }'
if signer.read_text().count(LOCKED) != 4: die("CosignAnswer does not ask four times whether the app is in front")
new = {
    # The engine, held to one thing after a tap: asked before the store is read, and again after the nearby check, which takes a while.
    signer: change(signer, [
        ("    var foreground: Bool { get }\n", "    var foreground: Bool { get }\n    /// Whether a message of that name is answered now (Blood's addition: watch/notice).\n    func allows(_ ask: String, _ call: String?) -> Bool\n"),
        ("/// What a co-signer answers on a session with owner device `asker`.\n", "extension CosignConditions { func allows(_ ask: String, _ call: String?) -> Bool { true } }\n\n/// What a co-signer answers on a session with owner device `asker`.\n"),
        ("            // Read at each message: a vault may have joined or left since.\n", """            // Held to one thing: nothing is read for another.
            if m.t != "bye", !conditions.allows(m.t, m["of"] as? String) {
                // But for the codes that the phone gives as its vault opens: one message, after the yes that opened it (`AfterYes`). Any other ends that.
                let after = yes; yes = nil
                if m.t == "cosign_pieces", let after, conditions.foreground, after.takes(m["vault_key"], at: .now) {
                    guard var s = vaults(of: peer, in: store).first(where: { $0.state.vaultKey == after.vault })?.state else { continue }
                    if CosignAnswer.takePieces(m, into: &s) { try? store.save(s) }
                    continue
                }
                if m.t == "cosign_enroll" { try? ch.send(["t": "cosign_refused", "reason": "locked"]) }
                else if m.t != "cosign_pieces", let id = m["id"] as? String { try? ch.send(["t": "cosign_none", "id": id, "reason": "locked"]) }
                continue
            }
            // Read at each message: a vault may have joined or left since.
"""),
        ("        let peer = ch.session.peerIdentity()\n        while true {\n", "        let peer = ch.session.peerIdentity()\n        var yes: AfterYes?\n        while true {\n"),
        ("                    case \"cosign_partial\": event(.unlocked(asker: from))\n", "                    case \"cosign_partial\": yes = AfterYes(vault: s.vaultKey); event(.unlocked(asker: from))\n"),
        ("// MARK: - What the co-signer keeps\n", """/// A watch app that a notice opened gives one unlock, and then nothing. Who always opens the vault that way would never have the watch's half of a code that was added
/// since: so it takes one `cosign_pieces` after its yes, on the session of the yes (this lives in its loop), for the vault of the yes, for thirty seconds. Nothing is
/// answered to it, no session is opened for it, and only that vault's pieces are changed.
struct AfterYes {
    let vault: Data
    var since = ContinuousClock.now
    func takes(_ key: Any?, at now: ContinuousClock.Instant) -> Bool {
        guard let key = key as? String, Data(base64Encoded: key) == vault else { return false }
        return now - since < .seconds(30)
    }
}

// MARK: - What the co-signer keeps
""")]).replace(LOCKED, 'guard conditions.foreground, conditions.allows(m.t, m["of"] as? String) else { return none("locked") }'),
    engine: change(engine, [
        ("        let foreground: @Sendable () -> Bool\n", "        let foreground: @Sendable () -> Bool\n        /// What it answers now.\n        var allows: @Sendable (_ ask: String, _ call: String?) -> Bool = { _, _ in true }\n"),
        ("        let front: @Sendable () -> Bool\n", "        let front: @Sendable () -> Bool\n        let may: @Sendable (String, String?) -> Bool\n"),
        ("        var foreground: Bool { front() }\n", "        var foreground: Bool { front() }\n        func allows(_ ask: String, _ call: String?) -> Bool { may(ask, call) }\n"),
        ("Conditions(front: hooks.foreground, radio: radio)", "Conditions(front: hooks.foreground, may: hooks.allows, radio: radio)")]),
    app: change(app, [("import WatchKit\n", "import UserNotifications\nimport WatchConnectivity\nimport WatchKit\n"),
                      ("    @StateObject private var model = WatchModel()\n", "    @WKApplicationDelegateAdaptor(Called.self) private var called\n    @StateObject private var model = WatchModel.one\n")])
         + (here / "PhoneAsk.swift").read_text() + (here / "Called.swift").read_text(),
    home: change(home, [("            Line(model.status)\n", "            Line(model.status)\n            if model.silent { Text(tr(\"Notifications are off\")).font(.system(size: 10)).foregroundStyle(.secondary) }\n")]),
    model: change(model, [
        ("    @Published private(set) var helps: [Helps] = []\n", "    /// One for the app, with its window or without.\n    static let one = WatchModel()\n\n    @Published private(set) var helps: [Helps] = []\n"),
        # Woken without its window it reads no share and opens no session: an offer finds no identity (`offered` in CosignWatch.swift ends there; one that is under way
        # has taken its own), and only what is in front looks at the shares, or is just leaving it. Both stand where every later caller passes.
        ("identity: { identity.value }, store: store", "identity: { front.value && may.value.open(at: Self.now) ? identity.value : nil }, store: store"),
        ("        let front = self.front, identity = self.identity\n", "        let front = self.front, identity = self.identity, may = self.may\n"),
        ("            foreground: { front.value }))\n", "            foreground: { front.value }, allows: { may.value.allows($0, $1, at: Self.now) }))\n"),
        # Said at once, so that no second ask slips in before the screen has heard of it.
        ("            event: { [weak self] e in Task", "            event: { [weak self] e in\n                switch e { case .unlocked, .code: may.value = may.value.answered; case .refused: break }\n                Task"),
        ("self?.event(e) } },\n", "self?.event(e) }\n            },\n"),
        ("    private let identity = Shared<IdentityKeyProvider?>(nil)\n", """    private let identity = Shared<IdentityKeyProvider?>(nil)
    /// What is answered now, by how the app was opened (PhoneAsk.swift, `Held`).
    private let may = Shared(Held.nothing)
    /// Opened by a notice, and that is over: nothing more is answered.
    @Published private(set) var ended = false
    /// The person allowed no notices: the page says it.
    @Published var silent = false
    private var openings = 0
    private nonisolated static var now: Double { Date().timeIntervalSince1970 }

    private func opening() {
        openings += 1; ended = false
        switch Called.opening() {
        case .hand: may.value = .all
        case .notice(let thing): hold(thing)
        case .unsaid:
            may.value = .nothing
            let n = openings
            Task {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if openings == n, may.value == .nothing, !ended { may.value = .all; reach() }
            }
        }
    }
    /// A notice was tapped. One that does not say what for allows nothing.
    func tapped(_ thing: PhoneAsk.Press?) {
        openings += 1; ended = false
        if let thing { hold(thing) } else { may.value = .nothing; ended = true }
        reach()
    }
    private var saying: Task<Void, Never>?
    private func again() {
        if saying != nil { return }
        saying = Task {
            for _ in 0..<Self.words {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard front.value, !engine.connected, system.reachable, may.value.open(at: Self.now) else { break }
                system.link.here()
            }
            saying = nil
        }
    }
    private nonisolated static let words = 8
    private func hold(_ thing: PhoneAsk.Press) {
        may.value = .tapped(thing, Self.now)
        let n = openings
        Task {
            try? await Task.sleep(nanoseconds: UInt64(PhoneAsk.holds * 1e9))
            if openings == n, may.value != .all { may.value = .nothing; ended = true }
        }
    }
"""),
        ("        else if front.value, identity.value != nil, !engine.connected {", "        else if front.value, identity.value != nil, may.value.open(at: Self.now), !engine.connected {"),
        # Its phone sends nothing to an app that may only be awake: this word is what it waits for, and it may be lost.
        ("!engine.connected { system.link.here() }\n", "!engine.connected { system.link.here(); again() }\n"),
        ("    private func event(_ e: CosignerServe.Event) {\n", "    private func event(_ e: CosignerServe.Event) {\n        ended = may.value == .nothing\n        if case .refused = e {} else { Called.answered() }\n"),
        ("        return trouble ?? helped ?? (connected", "        return trouble ?? helped ?? (ended ? tr(\"Request ended. Open Vulti again\") : connected"),
        ("connected && !noPasscode && trouble == nil }", "connected && !noPasscode && trouble == nil && !ended }"),
        # Joining is for an app that was opened by hand.
        ("    private func ask(_ phone: String) async -> String? {\n", "    private func ask(_ phone: String) async -> String? {\n        guard may.value == .all else { return nil }\n"),
        ("    private func refresh() {\n", "    private func refresh(leaving: Bool = false) {\n        guard front.value || leaving else { connected = engine.connected; return }\n"),
        ("        front.value = p != .background\n", "        let was = front.value\n        if !was, p != .background { opening() }\n        front.value = p != .background\n"),
        ("            engine.close()\n            refresh()\n", "            engine.close()\n            refresh(leaving: was)\n"),
        ("        if now != helps { helps = now }\n", "        if now != helps { helps = now }\n        if front.value { Called.helping(now.map(\\.phone)) }\n")]),
}
words = json.loads((here / "words.json").read_text()); lists = at / "i18n/words"
if {f.stem for f in lists.glob("*.json")} != {"en", *words}: die("the languages are not those of words.json")
for f in sorted(lists.glob("*.json")):
    t = f.read_text(); w = json.loads(t); texts = {k: k for k in next(iter(words.values()))} if f.stem == "en" else words[f.stem]
    write = lambda w: json.dumps(w, ensure_ascii=False, indent=1) + "\n"
    if write(w) != t: die(f"{f.name} is not written as the app's tool writes it")
    if set(texts) & set(w): die(f"{f.name} has one of the texts already")
    new[f] = write(w | texts)
for f, t in new.items(): f.write_text(t)
print(f"notice: the watch app shows its phone's ask; {len(words) + 1} languages, {len(texts)} texts each")
