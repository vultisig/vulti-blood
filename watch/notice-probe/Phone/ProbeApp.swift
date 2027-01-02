// The iPhone's half of the notice probe (README.md): three ways by which an iPhone in use might reach a watch whose app is closed, each behind a button.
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
    /// The button pressed last, and when. What is said of the watch is counted from there.
    @Published var way = 0
    @Published var pressed = Date.distantPast
    private var activity: Activity<Ask>?

    override init() {
        super.init()
        // One left from before would take the new one's place on the watch.
        Task { for a in Activity<Ask>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func say(_ s: String) {
        let since = Date().timeIntervalSince(pressed)
        lines.append("\(Date().formatted(date: .omitted, time: .standard))  " + (since < 600 ? String(format: "%d +%.1f s  ", way, since) : "") + s)
    }

    func press(_ n: Int) {
        way = n; pressed = Date()
        say("PRESSED. \(link)")
        Task {
            await end()
            switch n {
            case 1: await live()
            case 2: WCSession.default.transferUserInfo(["at": pressed.timeIntervalSince1970, "way": n])
            default: WCSession.default.transferCurrentComplicationUserInfo(["at": pressed.timeIntervalSince1970, "way": n])
            }
        }
    }

    /// What iOS says of the watch now.
    private var link: String {
        let s = WCSession.default
        return "watch app \(s.isWatchAppInstalled ? "there" : "NOT there"), on the face: \(s.isComplicationEnabled ? "yes" : "no"), left today: \(s.remainingComplicationUserInfoTransfers), watch app open: \(s.isReachable ? "yes" : "no")"
    }

    /// A Live Activity that this app starts itself, then one update with an alert.
    private func live() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { say("Live Activities are switched off for this app"); return }
        let state = Ask.ContentState(at: pressed)
        do {
            let a = try Activity.request(attributes: Ask(phone: UIDevice.current.name), content: ActivityContent(state: state, staleDate: nil, relevanceScore: 100), pushType: nil)
            activity = a
            try await Task.sleep(for: .seconds(1))
            await a.update(ActivityContent(state: state, staleDate: nil, relevanceScore: 100),
                           alertConfiguration: AlertConfiguration(title: "Vulti Notice", body: "Your iPhone asks to unlock. Tap to approve.", sound: .default))
            say("shown, with an alert")
            try await Task.sleep(for: .seconds(60))
            if activity?.id == a.id { await end(); say("taken away after 60 s") }
        } catch { say("\(error)") }
    }

    private func end() async {
        guard let a = activity else { return }
        activity = nil
        await a.end(nil, dismissalPolicy: .immediate)
    }
}

extension Probe: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { Task { @MainActor in say(error.map { "link: \($0)" } ?? link) } }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
    /// The complication put on the face or taken off is told here.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in say(link) } }
    nonisolated func session(_ session: WCSession, didFinish transfer: WCSessionUserInfoTransfer, error: Error?) {
        let s = error.map { "\($0)" } ?? "sent", kind = transfer.isCurrentComplicationInfo ? "a complication's" : "an ordinary one"
        Task { @MainActor in say("transfer \(s), as \(kind)") }
    }
    /// The watch app is open and takes messages: from here on Vulti could ask it. This is what a person waits.
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let there = session.isReachable
        Task { @MainActor in
            say(there ? "THE WATCH APP IS OPEN" : "the watch app is closed")
            if there { await end() }
        }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { told(message) }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo info: [String: Any]) { told(info) }
    nonisolated private func told(_ m: [String: Any]) {
        let s = m["said"] as? String ?? "?"
        Task { @MainActor in say("watch: \(s)") }
    }
}

struct ProbeScreen: View {
    @ObservedObject var probe: Probe
    private let names = [1: "1  Live Activity", 2: "2  Message", 3: "3  Complication"]
    var body: some View {
        VStack(spacing: 12) {
            Text("Vulti Notice: a test. No vault, nothing secret.").font(.footnote)
            ForEach([1, 2, 3], id: \.self) { n in
                Button(names[n]!) { probe.press(n) }.buttonStyle(.borderedProminent).disabled(probe.way == n && Date().timeIntervalSince(probe.pressed) < 2)
            }
            TimelineView(.periodic(from: .now, by: 1)) { t in
                let s = Int(t.date.timeIntervalSince(probe.pressed))
                Text(s > 3600 ? "Press 1, then look at your watch." : s < 60 ? "Look at your watch. If something comes, tap it.  \(s) s" : "A minute is over. Go on with the next one.").font(.headline)
            }
            ScrollViewReader { to in
                List(Array(probe.lines.enumerated()), id: \.offset) { Text($0.element).font(.caption2.monospaced()).listRowInsets(EdgeInsets(top: 1, leading: 6, bottom: 1, trailing: 6)) }
                    .environment(\.defaultMinListRowHeight, 10)
                    .onChange(of: probe.lines.count) { _, n in to.scrollTo(n - 1) }
            }
            ShareLink("Send the list", item: probe.lines.joined(separator: "\n"))
        }.padding(8)
    }
}
