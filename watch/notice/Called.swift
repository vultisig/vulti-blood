
/// Wakes with the phone's ask and shows it as a notice; the tap opens the app, and the rest is as when it is opened by hand. Before the tap no share is read, no session
/// opened and no radio used.
@MainActor
final class Called: NSObject, WKApplicationDelegate, UNUserNotificationCenterDelegate {
    private static weak var one: Called?
    private static let helps = "helping", times = "notices", last = "notice", given = "noticeGiven", until = "noticesUntil", silences = "noticesSilences", before = "noticesBefore", back = "noticesBack"
    /// A notice was tapped, or the app came to the front, a moment ago: which of the two opened it is known once both could have been said.
    private var tapped = Date.distantPast, tappedFor: PhoneAsk.Press?
    private static let moment = 2.0
    /// No task of the system's is held for longer, whatever the link says of more to come: it shows notices once its apps are quiet.
    static var longest = 5.0
    /// Two tries at the notice that watchOS holds back until the watch is touched, each by itself (a pair of simulators says which one helps): the notice comes so many
    /// seconds after it was given, when this app is asleep again, 0: at once; and the system's task is given back before the notice is given, and not after it.
    static var later = 0.0, handsBackFirst = false
    private var tasks: [WKWatchConnectivityRefreshBackgroundTask] = []
    private var giving = 0
    private var pending: NSKeyValueObservation?

    func applicationDidFinishLaunching() {
        Self.one = self
        // 27.16's word for "none until the app is opened by hand".
        UserDefaults.standard.removeObject(forKey: "noticesOver")
        UNUserNotificationCenter.current().delegate = self
        // One button, and it opens the app as the tap does. Apple's double tap of two fingers presses a notice's first such button: no touch of the screen (Series 9, Ultra 2 and later).
        func one(_ thing: PhoneAsk.Thing, _ title: String) -> UNNotificationCategory {
            UNNotificationCategory(identifier: thing.rawValue, actions: [UNNotificationAction(identifier: thing.rawValue, title: title, options: [.foreground, .authenticationRequired])], intentIdentifiers: [], options: [])
        }
        UNUserNotificationCenter.current().setNotificationCategories([one(.unlock, tr("Unlock")), one(.code, tr("Send code"))])
        // The link is the model's: it is made here, as the system may start the app without its window.
        _ = WatchModel.one
        pending = WCSession.default.observe(\.hasContentPending) { _, _ in Task { @MainActor in Called.one?.finish() } }
    }

    /// The app is in front and helps these phones (none: it helps nobody). Kept, so that a notice needs no look at the shares. The first time the person is asked whether notices may be shown.
    static func helping(_ phones: [String]) {
        if UserDefaults.standard.stringArray(forKey: helps) != phones { UserDefaults.standard.set(phones, forKey: helps) }
        clear { _ in true }
        one?.opened()
        if phones.isEmpty { WatchModel.one.silent = false; return }
        // Asks the first time; after that it only says what was chosen, also in the watch's Settings since.
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { yes, _ in Task { @MainActor in if WatchModel.one.silent == yes { WatchModel.one.silent = !yes } } }
    }

    enum Opening { case hand, notice(PhoneAsk.Press), unsaid }
    /// The app comes to the front: who opened it? A notice that stands, or ended just now, holds it to its thing, whether it was tapped or the app was opened beside it. Where an older one
    /// was never ended, the system's word of a tap is waited for (`WatchModel.tapped`).
    static func opening() -> Opening {
        if let one, let thing = one.tappedFor, Date().timeIntervalSince(one.tapped) < 2 * moment { one.tappedFor = nil; return .notice(thing) }
        guard let r = UserDefaults.standard.dictionary(forKey: last) else { return .hand }
        UserDefaults.standard.removeObject(forKey: last)
        guard let thing = (r["for"] as? String).flatMap(PhoneAsk.Thing.init), let id = r["id"] as? String, let at = r["at"] as? Double else { return .hand }
        let now = Date().timeIntervalSince1970, end = r["end"] as? Double ?? at + 40
        return at <= now && now < end + 20 ? .notice(PhoneAsk.Press(thing: thing, id: id)) : .unsaid
    }
    private func opened(by thing: PhoneAsk.Press?) {
        // For the opening that is still to come; one that has been is told here. A tap counts for one opening alone.
        tapped = Date(); tappedFor = WKApplication.shared().applicationState == .active ? nil : thing
        UserDefaults.standard.removeObject(forKey: Self.last)
        WatchModel.one.tapped(thing)
    }

    /// By hand, and not by a notice: then the phone may be heard again.
    private func opened() {
        guard pace != PhoneAsk.Pace() else { return }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(Self.moment * 1e9))
            if Date().timeIntervalSince(tapped) > 2 * Self.moment { pace = PhoneAsk.Pace() }
        }
    }
    private var pace: PhoneAsk.Pace {
        get {
            let d = UserDefaults.standard, b = d.dictionary(forKey: Self.before)
            let was = b.flatMap { b in (b["shown"] as? [Double]).map { PhoneAsk.Pace.Before(shown: $0, until: b["until"] as? Double ?? 0, silences: b["silences"] as? Int ?? 0) } }
            return PhoneAsk.Pace(shown: d.array(forKey: Self.times) as? [Double] ?? [], until: d.double(forKey: Self.until), silences: d.integer(forKey: Self.silences), before: was, back: d.integer(forKey: Self.back))
        }
        set {
            let d = UserDefaults.standard
            d.set(newValue.shown, forKey: Self.times); d.set(newValue.until, forKey: Self.until); d.set(newValue.silences, forKey: Self.silences); d.set(newValue.back, forKey: Self.back)
            if let b = newValue.before { d.set(["shown": b.shown, "until": b.until, "silences": b.silences] as [String: Any], forKey: Self.before) } else { d.removeObject(forKey: Self.before) }
        }
    }
    /// The phone got what it asked for.
    static func answered() { one?.pace = PhoneAsk.Pace() }
    private func may() -> Bool { var p = pace; defer { pace = p }; return p.takes(Date().timeIntervalSince1970) }

    nonisolated static func heard(_ m: [String: Any]) {
        let ask = PhoneAsk.read(m, now: Date().timeIntervalSince1970), over = PhoneAsk.over(m)
        Task { @MainActor in one?.heard(ask, over) }
    }
    private func heard(_ ask: PhoneAsk?, _ over: String?) {
        let center = UNUserNotificationCenter.current()
        if let over {
            Self.clear { $0 == over }
            // A press stays: the phone says this too as the tapped app comes to the front, before its question. It is for that question alone, once, for 30 s.
            if let r = UserDefaults.standard.dictionary(forKey: Self.last), r["id"] as? String == over {
                // Not tapped. Two seconds before its end or later it ran out, and counts.
                if let end = r["end"] as? Double, Date().timeIntervalSince1970 < end - 2 { pace.tookBack() }
                UserDefaults.standard.removeObject(forKey: Self.last)
            }
        }
        // In front it answers as always. One that helps nobody has nothing to show. One ask has one notice: said again it is not given again, for the system lets each wait in turn.
        if let ask, UserDefaults.standard.string(forKey: Self.given) != ask.id, WKApplication.shared().applicationState != .active, let phone = UserDefaults.standard.stringArray(forKey: Self.helps)?.first, may() {
            let c = UNMutableNotificationContent()
            c.title = ask.line(DeviceNames.display(phone)); c.sound = .default
            c.userInfo = ["for": ask.thing.rawValue]; c.categoryIdentifier = ask.thing.rawValue
            UserDefaults.standard.set(["id": ask.id, "for": ask.thing.rawValue, "at": Date().timeIntervalSince1970, "end": Date().timeIntervalSince1970 + ask.left] as [String: Any], forKey: Self.last)
            UserDefaults.standard.set(ask.id, forKey: Self.given)
            giving += 1
            // One at a time: the one before is gone before this one is given, or the system may take the wrong one away.
            Self.clear({ $0 != ask.id }) {
                Task { @MainActor in
                    if Called.handsBackFirst { Called.one?.handBack() }
                    let when = Called.later > 0 ? UNTimeIntervalNotificationTrigger(timeInterval: Called.later, repeats: false) : nil
                    center.add(UNNotificationRequest(identifier: ask.id, content: c, trigger: when)) { _ in Task { @MainActor in Called.one?.given() } }
                }
            }
            // It goes by itself at its end, if the system grants a wake then; the phone says it too.
            WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: Date(timeIntervalSinceNow: ask.left), userInfo: nil) { _ in }
        }
        finish()
    }
    private func given() { giving -= 1; finish() }

    /// The notices with those numbers go; `then` comes once the system has it so. Nothing is asked of it where there is none.
    private static func clear(_ which: @escaping @Sendable (String) -> Bool, then: @escaping @Sendable () -> Void = {}) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { coming in
            let soon = coming.map(\.identifier).filter(which)
            if !soon.isEmpty { center.removePendingNotificationRequests(withIdentifiers: soon) }
            center.getDeliveredNotifications { all in
                let old = all.map(\.request.identifier).filter(which)
                if old.isEmpty { then(); return }
                center.removeDeliveredNotifications(withIdentifiers: old)
                // Its removals have no word of their own. What is asked after them is answered after them.
                center.getDeliveredNotifications { _ in then() }
            }
        }
    }
    /// A notice that has had its time goes.
    private static func expire(then: @escaping @Sendable () -> Void = {}) {
        let d = UserDefaults.standard, r = d.dictionary(forKey: last)
        let now = Date().timeIntervalSince1970
        if let at = r?["at"] as? Double, let end = r?["end"] as? Double, at <= now, now < end - 1 { then(); return }
        clear({ _ in true }, then: then)
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for t in backgroundTasks {
            guard let w = t as? WKWatchConnectivityRefreshBackgroundTask else {
                if t is WKApplicationRefreshBackgroundTask { Self.expire { Task { @MainActor in t.setTaskCompletedWithSnapshot(false) } } } else { t.setTaskCompletedWithSnapshot(false) }
                continue
            }
            tasks.append(w)
            Task { try? await Task.sleep(nanoseconds: UInt64(Self.longest * 1e9)); if let i = tasks.firstIndex(where: { $0 === w }) { tasks.remove(at: i).setTaskCompletedWithSnapshot(false) } }
        }
        finish()
    }
    /// Given back once the link has nothing more and the notice is with the system.
    private func finish() {
        guard giving == 0, WCSession.default.activationState == .activated, !WCSession.default.hasContentPending else { return }
        handBack()
    }
    private func handBack() { let all = tasks; tasks = []; all.forEach { $0.setTaskCompletedWithSnapshot(false) } }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([]) }
    /// The tap has opened the app, and the app answers the one thing (`Held`).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let r = response.notification.request, thing = (r.content.userInfo["for"] as? String).flatMap(PhoneAsk.Thing.init).map { PhoneAsk.Press(thing: $0, id: r.identifier) }
        // The tap and the button, and nothing else: a notice that is wiped away is never a yes, whatever the system may say of it one day.
        guard [UNNotificationDefaultActionIdentifier, thing?.thing.rawValue].contains(response.actionIdentifier) else { done(); return }
        // Given back once the press is taken in, and in every case.
        Task { @MainActor in Called.one?.opened(by: thing); done() }
    }
}

extension SystemLink {
    @objc(session:didReceiveUserInfo:)
    func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) { Called.heard(info) }
}
