// The iPhone's half of the notice probe (README.md). Two roads by which an iPhone in use might reach a watch whose app is closed, each behind a button.
import ActivityKit
import SwiftUI
import UIKit
import WatchConnectivity

@main struct ProbeApp: App {
    @StateObject private var probe = Probe()
    var body: some Scene { WindowGroup { ProbeScreen(probe: probe) } }
}

@MainActor final class Probe: NSObject, ObservableObject {
    @Published var lines: [String] = []
    private var activity: Activity<Ask>?
    private var pressed = Date.distantPast

    override init() {
        super.init()
        // One left from before would take the new one's place on the watch.
        Task { for a in Activity<Ask>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func say(_ s: String) { lines.insert("\(Date().formatted(date: .omitted, time: .standard))  \(s)", at: 0) }

    /// Road A: a Live Activity that this app starts itself, then one update with an alert.
    func live() {
        pressed = Date()
        Task {
            await end()
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { say("A: Live Activities are switched off for this app"); return }
            let state = Ask.ContentState(at: Date())
            do {
                let a = try Activity.request(attributes: Ask(phone: UIDevice.current.name), content: ActivityContent(state: state, staleDate: nil, relevanceScore: 100), pushType: nil)
                activity = a
                say("A: started")
                try await Task.sleep(for: .seconds(1))
                await a.update(ActivityContent(state: state, staleDate: nil, relevanceScore: 100),
                               alertConfiguration: AlertConfiguration(title: "Vulti Notice", body: "Your iPhone asks to unlock. Tap to approve.", sound: .default))
                say("A: updated with an alert")
                try await Task.sleep(for: .seconds(45))
                if activity?.id == a.id { await end(); say("A: over after 45 s") }
            } catch { say("A: \(error)") }
        }
    }

    func end() async {
        guard let a = activity else { return }
        activity = nil
        await a.end(nil, dismissalPolicy: .immediate)
    }

    /// Road B: to the watch's complication; the watch app is woken, and shows a notice of its own.
    func complication() {
        pressed = Date()
        let s = WCSession.default
        say("B: paired \(s.isPaired), app \(s.isWatchAppInstalled), on the face \(s.isComplicationEnabled), left today \(s.remainingComplicationUserInfoTransfers), reachable \(s.isReachable)")
        s.transferCurrentComplicationUserInfo(["at": Date().timeIntervalSince1970])
    }
}

extension Probe: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { Task { @MainActor in say("link: \(state.rawValue) \(error.map { "\($0)" } ?? "")") } }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
    nonisolated func session(_ session: WCSession, didFinish transfer: WCSessionUserInfoTransfer, error: Error?) {
        let s = error.map { "\($0)" } ?? "delivered", current = transfer.isCurrentComplicationInfo
        Task { @MainActor in say("B: \(s), as a complication's \(current)") }
    }
    /// The watch app is open and takes messages: from here on Vulti could ask it. The time since the last press is what a person waits.
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let there = session.isReachable
        Task { @MainActor in say(there ? String(format: "the watch app is there, %.1f s after the press", Date().timeIntervalSince(pressed)) : "the watch app is gone") }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { self.session(session, didReceiveUserInfo: message) }
    /// What the watch saw.
    nonisolated func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) {
        let s = info["said"] as? String ?? "?"
        Task { @MainActor in
            say("watch: \(s)")
            if s.hasPrefix("opened") { await end() }
        }
    }
}

struct ProbeScreen: View {
    @ObservedObject var probe: Probe
    var body: some View {
        VStack(spacing: 16) {
            Text("Vulti Notice: a probe. No vault, nothing secret.").font(.footnote)
            Button("A: Live Activity") { probe.live() }.buttonStyle(.borderedProminent)
            Button("B: complication") { probe.complication() }.buttonStyle(.borderedProminent)
            List(Array(probe.lines.enumerated()), id: \.offset) { Text($0.element).font(.caption.monospaced()) }
        }.padding()
    }
}
