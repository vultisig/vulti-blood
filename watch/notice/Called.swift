
/// Wakes with the phone's ask and shows it as a notice; the tap opens the app, and the rest is as when it is opened by hand. Before the tap no share is read, no session
/// opened and no radio used.
@MainActor
final class Called: NSObject, WKApplicationDelegate, UNUserNotificationCenterDelegate {
    private static weak var one: Called?
    private static let helps = "helping", times = "notices", quiet = "noticesOver"
    /// A notice was tapped, or the app came to the front, a moment ago: which of the two opened it is known once both could have been said.
    private var tapped = Date.distantPast
    private static let moment = 2.0
    private var tasks: [WKWatchConnectivityRefreshBackgroundTask] = []
    private var giving = 0
    private var pending: NSKeyValueObservation?
    private static var asked = false

    func applicationDidFinishLaunching() {
        Self.one = self
        UNUserNotificationCenter.current().delegate = self
        // The link is the model's: it is made here, as the system may start the app without its window.
        _ = WatchModel.one
        pending = WCSession.default.observe(\.hasContentPending) { _, _ in Task { @MainActor in Called.one?.finish() } }
    }

    /// The app is in front and helps these phones (none: it helps nobody). Kept, so that a notice needs no look at the shares. The first time the person is asked whether notices may be shown.
    static func helping(_ phones: [String]) {
        if UserDefaults.standard.stringArray(forKey: helps) != phones { UserDefaults.standard.set(phones, forKey: helps) }
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        one?.opened()
        if phones.isEmpty || asked { return }
        asked = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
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
        get { PhoneAsk.Pace(shown: UserDefaults.standard.array(forKey: Self.times) as? [Double] ?? [], quiet: UserDefaults.standard.bool(forKey: Self.quiet)) }
        set { UserDefaults.standard.set(newValue.shown, forKey: Self.times); UserDefaults.standard.set(newValue.quiet, forKey: Self.quiet) }
    }
    private func may() -> Bool { var p = pace; defer { pace = p }; return p.takes(Date().timeIntervalSince1970) }

    nonisolated static func heard(_ m: [String: Any]) {
        let ask = PhoneAsk.read(m, now: Date().timeIntervalSince1970), over = PhoneAsk.over(m)
        Task { @MainActor in one?.heard(ask, over) }
    }
    private func heard(_ ask: PhoneAsk?, _ over: String?) {
        let center = UNUserNotificationCenter.current()
        if let over { center.removeDeliveredNotifications(withIdentifiers: [over]) }
        // In front it answers as always. One that helps nobody has nothing to show.
        if let ask, WKApplication.shared().applicationState != .active, let phone = UserDefaults.standard.stringArray(forKey: Self.helps)?.first, may() {
            let c = UNMutableNotificationContent()
            c.title = ask.line(DeviceNames.display(phone)); c.body = tr("Tap to approve"); c.sound = .default
            // One at a time.
            center.removeAllDeliveredNotifications()
            giving += 1
            center.add(UNNotificationRequest(identifier: ask.id, content: c, trigger: nil)) { _ in Task { @MainActor in Called.one?.given() } }
        }
        finish()
    }
    private func given() { giving -= 1; finish() }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for t in backgroundTasks {
            if let w = t as? WKWatchConnectivityRefreshBackgroundTask { tasks.append(w) } else { t.setTaskCompletedWithSnapshot(false) }
        }
        finish()
    }
    /// Given back once the link has nothing more and the notice is with the system.
    private func finish() {
        guard giving == 0, WCSession.default.activationState == .activated, !WCSession.default.hasContentPending else { return }
        let all = tasks; tasks = []
        all.forEach { $0.setTaskCompletedWithSnapshot(false) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([]) }
    /// The tap has opened the app: that is all it does.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        Task { @MainActor in Called.one?.tapped = Date() }
        done()
    }
}

extension SystemLink {
    @objc(session:didReceiveUserInfo:)
    func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) { Called.heard(info) }
}
