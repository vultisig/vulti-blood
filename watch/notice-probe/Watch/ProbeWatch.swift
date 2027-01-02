// The watch's half. Road A needs nothing of it but one line in its Info.plist (WKSupportsLiveActivityLaunchAttributeTypes). Road B wakes it, and it shows a notice.
import SwiftUI
import UserNotifications
import WatchConnectivity
import WatchKit

@main struct ProbeWatch: App {
    @WKApplicationDelegateAdaptor(Hands.self) private var hands
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var seen = Seen.one
    var body: some Scene {
        WindowGroup { List(Array(seen.lines.enumerated()), id: \.offset) { Text($0.element).font(.caption2) } }
            .onChange(of: phase) { _, now in if now == .active { Seen.one.say("opened") } }
    }
}

/// What happened here, kept over the app's end, and told to the iPhone.
final class Seen: ObservableObject, @unchecked Sendable {
    static let one = Seen()
    @Published var lines: [String] = UserDefaults.standard.stringArray(forKey: "lines") ?? []
    func say(_ s: String) {
        let line = "\(s) at \(Date().formatted(date: .omitted, time: .standard))"
        DispatchQueue.main.async {
            self.lines = Array(([line] + self.lines).prefix(30))
            UserDefaults.standard.set(self.lines, forKey: "lines")
        }
        guard WCSession.default.activationState == .activated else { return }
        // At once where the iPhone's app is there; a simulator takes no transfers.
        if WCSession.default.isReachable { WCSession.default.sendMessage(["said": line], replyHandler: nil) } else { WCSession.default.transferUserInfo(["said": line]) }
    }
}

final class Hands: NSObject, WKApplicationDelegate, WCSessionDelegate, UNUserNotificationCenterDelegate {
    private var tasks: [WKWatchConnectivityRefreshBackgroundTask] = []

    func applicationDidFinishLaunching() {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in Seen.one.say("notices allowed: \(ok)") }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for t in backgroundTasks {
            if let w = t as? WKWatchConnectivityRefreshBackgroundTask { Seen.one.say("woken by the link"); tasks.append(w) } else { t.setTaskCompletedWithSnapshot(false) }
        }
        finish()
    }
    /// A task is given back once the link has nothing more: before, the system would end the app in the middle of it.
    private func finish() {
        guard WCSession.default.activationState == .activated, !WCSession.default.hasContentPending else { return }
        let all = tasks; tasks = []
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { all.forEach { $0.setTaskCompletedWithSnapshot(false) } }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { DispatchQueue.main.async { self.finish() } }
    func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) {
        let late = Date().timeIntervalSince1970 - (info["at"] as? Double ?? 0)
        DispatchQueue.main.async {
            Seen.one.say(String(format: "B heard after %.1f s, in front: %@", late, WKApplication.shared().applicationState == .active ? "yes" : "no"))
            let c = UNMutableNotificationContent()
            c.title = "Vulti Notice"; c.body = "Your iPhone asks to unlock. Tap to approve."; c.sound = .default
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ask", content: c, trigger: nil)) { e in Seen.one.say(e.map { "notice refused: \($0)" } ?? "notice given") }
            self.finish()
        }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async { Seen.one.say("B tapped") }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
