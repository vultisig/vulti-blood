
// MARK: - The phone asks while this app is closed (Blood's addition: watch/notice)

/// What the iPhone's app says over WatchConnectivity when a person asks there and this app is not in front. It is not sealed, so nothing secret is in it and no name of a
/// login, and it allows nothing: it only makes the notice. What the watch gives, it gives in the sealed session, after the tap, with every check as before.
struct PhoneAsk: Sendable, Equatable {
    enum Thing: String, Sendable {
        case unlock, code
        /// So long the phone asks for it from its press (SEEK and CALLED_APPLE, d_watch.blood), and so long its one notice stands.
        var stands: Double { self == .unlock ? 120 : 40 }
    }
    let id: String, thing: Thing
    /// What is left of that.
    var left = 0.0
    /// What a press on the notice says yes to: that thing, for that one ask. The phone repeats the number in its sealed question.
    struct Press: Sendable, Equatable { let thing: Thing, id: String }
    var press: Press { Press(thing: thing, id: id) }
    /// An ask that was so long on its way shows nothing; and so long a press is good for its question.
    static let holds = 30.0

    /// Nil: no ask, or one that is over. `now`: seconds since 1970, as `at`.
    static func read(_ m: [String: Any], now: Double) -> PhoneAsk? {
        guard m["t"] as? String == "asks", let id = id(m), let thing = (m["for"] as? String).flatMap(Thing.init), let at = m["at"] as? Double,
              at.isFinite, now - at <= holds, at - now <= 5 else { return nil }
        return PhoneAsk(id: id, thing: thing, left: thing.stands - max(0, now - at))
    }
    /// The phone's ask of that number was answered, cancelled, or given up.
    static func over(_ m: [String: Any]) -> String? { m["t"] as? String == "over" ? id(m) : nil }
    private static func id(_ m: [String: Any]) -> String? { (m["id"] as? String).flatMap { (1...64).contains($0.utf8.count) ? $0 : nil } }

    /// Who has the phone could ask until somebody taps to be left alone. Three notices within ten minutes: none for five minutes. Three more after that: none for an hour,
    /// and so each time, until the watch has given an answer, the app was opened by hand, or a day went by. Never for good.
    struct Pace: Equatable {
        static let most = 3, within = 600.0, short = 300.0, long = 3600.0
        /// When the last ones were shown; until when there is none, 0: there may be; and how often that was so.
        var shown: [Double] = [], until = 0.0, silences = 0
        /// The same before the last one, and how many in a row the phone took back.
        struct Before: Equatable { var shown: [Double], until: Double, silences: Int }
        var before: Before?, back = 0
        /// The phone took the last one back within its time, and nobody had tapped it: that is nobody's silence. Each third in a row counts.
        mutating func tookBack() {
            back += 1
            if back % Self.most != 0, let b = before { shown = b.shown; until = b.until; silences = b.silences }
            before = nil
        }
        /// One more, at `now`? Counted if so, whatever becomes of it.
        mutating func takes(_ now: Double) -> Bool {
            // A clock that was set back makes no silence longer than it is.
            until = min(until, now + (silences > 1 ? Self.long : Self.short))
            if now < until { return false }
            // A day after the last silence the next one is short again.
            if until > 0, now - until >= 86400 { silences = 0 }
            before = Before(shown: shown, until: until, silences: silences)
            shown = shown.map { min($0, now) }.filter { now - $0 < Self.within } + [now]
            if shown.count >= Self.most { shown = []; silences += 1; until = now + (silences > 1 ? Self.long : Self.short) }
            return true
        }
    }

    /// `phone`: as the watch has its name.
    func line(_ phone: String) -> String {
        switch thing {
        case .unlock: return tr("{0} is asking to unlock", phone)
        case .code: return tr("{0} is asking for a code", phone)
        }
    }
}

/// What the watch answers, by how its app came to the front. By hand: everything, as ever. By a notice: the one thing that it named, once, within the time that the phone
/// holds its ask; then nothing, until the app is opened again.
enum Held: Sendable, Equatable {
    case all, only(PhoneAsk.Press, until: Double), nothing

    /// `ask`: what the phone's message is called (`CosignerServe.asks`); `call`: the notice that it says it gave. Joining again and the pieces belong to an app that was opened by hand.
    func allows(_ ask: String, _ call: String?, at now: Double) -> Bool {
        switch self {
        case .all: return true
        case .only(let press, let until): return ask == (press.thing == .unlock ? "cosign_unlock" : "cosign_code") && call == press.id && now < until
        case .nothing: return false
        }
    }
    /// Whether a session may be opened at all.
    func open(at now: Double) -> Bool {
        switch self {
        case .all: return true
        case .only(_, let until): return now < until
        case .nothing: return false
        }
    }
    /// It has answered.
    var answered: Held { self == .all ? .all : .nothing }
    static func tapped(_ press: PhoneAsk.Press, _ now: Double) -> Held { .only(press, until: now + PhoneAsk.holds) }
}
