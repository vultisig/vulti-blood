
// MARK: - The phone asks while this app is closed (Blood's addition: watch/notice)

/// What the iPhone's app says over WatchConnectivity when a person asks there and this app is not in front. It is not sealed, so nothing secret is in it and no name of a
/// login, and it allows nothing: it only makes the notice. What the watch gives, it gives in the sealed session, after the tap, with every check as before.
struct PhoneAsk: Sendable, Equatable {
    enum Thing: String, Sendable { case unlock, code }
    let id: String, thing: Thing
    /// What a press on the notice says yes to: that thing, for that one ask. The phone repeats the number in its sealed question.
    struct Press: Sendable, Equatable { let thing: Thing, id: String }
    var press: Press { Press(thing: thing, id: id) }
    /// So long the phone holds its ask. An older one shows nothing: nobody waits for it any more.
    static let holds = 30.0

    /// Nil: no ask, or one that is over. `now`: seconds since 1970, as `at`.
    static func read(_ m: [String: Any], now: Double) -> PhoneAsk? {
        guard m["t"] as? String == "asks", let id = id(m), let thing = (m["for"] as? String).flatMap(Thing.init), let at = m["at"] as? Double,
              at.isFinite, now - at <= holds, at - now <= 5 else { return nil }
        return PhoneAsk(id: id, thing: thing)
    }
    /// The phone's ask of that number was answered, cancelled, or given up.
    static func over(_ m: [String: Any]) -> String? { m["t"] as? String == "over" ? id(m) : nil }
    private static func id(_ m: [String: Any]) -> String? { (m["id"] as? String).flatMap { (1...64).contains($0.utf8.count) ? $0 : nil } }

    /// Who has the phone could ask until somebody taps to be left alone: after three that nobody answered there is none for five minutes. An answer sets it back, and the app opened by hand.
    struct Pace: Equatable {
        static let most = 3, within = 300.0
        /// When those were shown that nobody has answered.
        var shown: [Double] = []
        /// One more, at `now`? Counted if so.
        mutating func takes(_ now: Double) -> Bool {
            // A clock that was set back counts as now.
            shown = shown.map { min($0, now) }
            // Five minutes since the last one: from the beginning.
            if let last = shown.last, now - last >= Self.within { shown = [] }
            if shown.count >= Self.most { return false }
            shown.append(now)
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
