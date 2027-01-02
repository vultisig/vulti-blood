// The watch's half. The Live Activity needs nothing of it but one line in its Info.plist. A transfer wakes it, and it shows a notice of its own.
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
            .onChange(of: phase) { _, now in if now == .active { Seen.one.say("open") } }
    }
}

/// What happened here, kept over the app's end, and told to the iPhone.
final class Seen: ObservableObject, @unchecked Sendable {
    static let one = Seen()
    @Published var lines: [String] = UserDefaults.standard.stringArray(forKey: "lines") ?? []
    func say(_ s: String) {
        let line = "\(s), at \(Date().formatted(date: .omitted, time: .standard))"
        DispatchQueue.main.async {
            self.lines = Array(([line] + self.lines).prefix(30))
            UserDefaults.standard.set(self.lines, forKey: "lines")
        }
        guard WCSession.default.activationState == .activated else { return }
        if WCSession.default.isReachable { WCSession.default.sendMessage(["said": line], replyHandler: nil) } else { WCSession.default.transferUserInfo(["said": line]) }
    }
}

final class Hands: NSObject, WKApplicationDelegate, WCSessionDelegate, UNUserNotificationCenterDelegate {
    private var tasks: [(task: WKWatchConnectivityRefreshBackgroundTask, since: Date)] = []
    /// Notices that are being handed to the system.
    private var giving = 0
    private var pending: NSKeyValueObservation?

    func applicationDidFinishLaunching() {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in if !ok { Seen.one.say("NOTICES ARE NOT ALLOWED") } }
        WCSession.default.delegate = self
        pending = WCSession.default.observe(\.hasContentPending) { [weak self] _, _ in DispatchQueue.main.async { self?.finish() } }
        WCSession.default.activate()
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for t in backgroundTasks {
            if let w = t as? WKWatchConnectivityRefreshBackgroundTask { tasks.append((w, Date())) } else { t.setTaskCompletedWithSnapshot(false) }
        }
        finish()
    }
    /// The task goes back as soon as nothing more comes over the link and the notice is with the system. The first probe looked
    /// once and then kept it; its notice came 15 s after the press. That the one is the cause of the other is a guess: "awake for" and the next try show it.
    private func finish() {
        guard !tasks.isEmpty, giving == 0, WCSession.default.activationState == .activated, !WCSession.default.hasContentPending else { return }
        let all = tasks; tasks = []
        for t in all { Seen.one.say(String(format: "awake for %.1f s", Date().timeIntervalSince(t.since))); t.task.setTaskCompletedWithSnapshot(false) }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { DispatchQueue.main.async { self.finish() } }
    func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) {
        let late = Date().timeIntervalSince1970 - (info["at"] as? Double ?? 0), way = info["way"] as? Int ?? 0
        DispatchQueue.main.async {
            let open = WKApplication.shared().applicationState == .active
            Seen.one.say(String(format: "%d heard after %.1f s, app %@", way, late, open ? "open" : "closed"))
            // One that lay about is no ask any more.
            guard late < 60 else { self.finish(); return }
            let c = UNMutableNotificationContent()
            c.title = "Vulti Notice"; c.body = "Your iPhone asks to unlock. Tap to approve."; c.sound = .default
            self.giving += 1
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ask", content: c, trigger: nil)) { e in
                if let e { Seen.one.say("notice refused: \(e)") }
                DispatchQueue.main.async { self.giving -= 1; self.finish() }
            }
        }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async { Seen.one.say("the notice was tapped") }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
