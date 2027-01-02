
// MARK: - The phone asks while this app is closed (Blood's addition: watch/notice)

/// What the iPhone's app says over WatchConnectivity when a person asks there and this app is not in front. It is not sealed, so nothing secret is in it and no name of a
/// login, and it allows nothing: it only makes the notice. What the watch gives, it gives in the sealed session, after the tap, with every check as before.
struct PhoneAsk: Sendable, Equatable {
    enum Thing: String, Sendable { case unlock, code }
    let id: String, thing: Thing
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

    /// `phone`: as the watch has its name.
    func line(_ phone: String) -> String {
        switch thing {
        case .unlock: return tr("{0} is asking to unlock Vulti", phone)
        case .code: return tr("{0} is asking for a code", phone)
        }
    }
}
