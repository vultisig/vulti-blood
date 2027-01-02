import Foundation

nonisolated(unsafe) var wrong = 0, checks = 0
func ok(_ what: String, _ yes: Bool) { checks += 1; if !yes { wrong += 1; print("WRONG: \(what)") } }
func ask(_ id: String = "a1", _ thing: Any = "unlock", ago: Double = 0, t: Any = "asks") -> [String: Any] { ["t": t, "id": id, "for": thing, "at": Date().timeIntervalSince1970 - ago] }

// ---- what is an ask
let now = 1_800_000_000.0
func read(_ m: [String: Any]) -> PhoneAsk? { PhoneAsk.read(m, now: now) }
var m: [String: Any] = ["t": "asks", "id": "a", "for": "code", "at": now]
ok("an ask", read(m) == PhoneAsk(id: "a", thing: .code))
for (k, v) in [("t", "over"), ("t", 1), ("for", "everything"), ("for", ""), ("id", ""), ("id", String(repeating: "x", count: 65)), ("id", 7), ("at", "now"), ("at", Double.nan), ("at", Double.infinity), ("at", -Double.infinity), ("at", now - 30.1), ("at", now + 5.1)] as [(String, Any)] {
    var x = m; x[k] = v; ok("none with \(k) \(v)", read(x) == nil); x[k] = nil; ok("none without \(k)", read(x) == nil)
}
m["at"] = now - 30; ok("one of thirty seconds", read(m) != nil); m["at"] = now + 5; ok("a clock a little ahead", read(m) != nil)
ok("its words", read(m)?.line("Ada's iPhone") == "Ada's iPhone is asking for a code" && PhoneAsk(id: "a", thing: .unlock).line("Ada's iPhone") == "Ada's iPhone is asking to unlock Vulti")
var p = PhoneAsk.Pace(); ok("three in five minutes", p.takes(now) && p.takes(now + 1) && p.takes(now + 299) && !p.takes(now + 299.5))
ok("and then none, however long", !p.takes(now + 1000) && !p.takes(now + 1e6))
p = PhoneAsk.Pace(); ok("no more than that is no matter", (0..<20).allSatisfy { p.takes(now + Double($0) * 151) } )
p = PhoneAsk.Pace(shown: [now + 9e9, now + 9e9, now + 9e9]); ok("a clock set back does not open it", !p.takes(now))
p = PhoneAsk.Pace(shown: [now + 9e9, now + 9e9]); ok("nor shut it for long", p.takes(now) && p.takes(now + 301) && p.takes(now + 302))
ok("over", PhoneAsk.over(["t": "over", "id": "a"]) == "a" && PhoneAsk.over(["t": "over"]) == nil && PhoneAsk.over(m) == nil)

// ---- what the watch does with it
@MainActor func settle() async { for _ in 0..<20 { await Task.yield() }; try? await Task.sleep(nanoseconds: 5_000_000) }
@MainActor func all() async {
    let c = UNUserNotificationCenter.current(), s = WCSession.default, link = SystemLink(), called = Called()
    func says(_ m: [String: Any]) async { link.session(s, didReceiveUserInfo: m); await settle() }
    func forget() { for k in ["helping", "notices", "noticesOver"] { UserDefaults.standard.removeObject(forKey: k) } }
    func fresh() { UserDefaults.standard.removeObject(forKey: "notices"); UserDefaults.standard.removeObject(forKey: "noticesOver") }
    func while_() async { try? await Task.sleep(nanoseconds: 2_300_000_000); await settle() }
    forget()
    called.applicationDidFinishLaunching()
    ok("the link is there without a window", WatchModel.made == 1 && c.delegate === called)
    await says(ask()); ok("one that helps nobody shows nothing", c.shown.isEmpty && c.questions == 0)
    Called.helping([]); ok("nobody is asked about notices before there is a phone", c.questions == 0)
    Called.helping(["Ada's iPhone"]); Called.helping(["Ada's iPhone"]); ok("asked once", c.questions == 1)

    let t = WKWatchConnectivityRefreshBackgroundTask(); s.hasContentPending = true; c.holds = true
    called.handle([t]); ok("awake while the link has something", t.back == 0)
    await says(ask()); ok("shown", c.shown.count == 1 && c.shown[0].content.title == "Ada's iPhone is asking to unlock Vulti" && c.shown[0].content.body == "Tap to approve" && c.shown[0].content.sound != nil)
    s.hasContentPending = false; await settle(); ok("awake until the system has the notice", t.back == 0)
    c.late.forEach { $0() }; c.late = []; c.holds = false; await settle(); ok("then the task goes back, once", t.back == 1)
    await says(["t": "over", "id": "other"]); ok("another's end takes nothing away", c.shown.count == 1)
    await says(ask("a2", "code")); ok("a new one takes the place of the old", c.shown.count == 1 && c.shown[0].content.title == "Ada's iPhone is asking for a code")
    await says(["t": "over", "id": "a1"]); ok("the old one's end leaves the new one", c.shown.count == 1)
    await says(["t": "over", "id": "a2"]); ok("its own end takes it away", c.shown.isEmpty)
    await says(ask(ago: 31)); ok("one that lay about", c.shown.isEmpty)
    await says(ask("a3", "everything")); await says([:]); await says(ask(t: "offer")); ok("nothing else shows anything", c.shown.isEmpty)

    // The fourth in five minutes, and who opened the app.
    fresh(); for i in 0..<3 { await says(ask("p\(i)")); ok("notice \(i + 1)", c.shown.first?.identifier == "p\(i)") }
    c.removeAllDeliveredNotifications(); await says(ask("p3")); ok("no fourth", c.shown.isEmpty)
    called.userNotificationCenter(c, didReceive: UNNotificationResponse()) {}; Called.helping(["Ada's iPhone"]); await while_()
    await says(ask("p4")); ok("a tap does not open it for more", c.shown.isEmpty)
    Called.helping(["Ada's iPhone"]); called.userNotificationCenter(c, didReceive: UNNotificationResponse()) {}; await while_()
    await says(ask("p5")); ok("nor one that is told after the app is in front", c.shown.isEmpty)
    try? await Task.sleep(nanoseconds: 2_000_000_000)
    Called.helping(["Ada's iPhone"]); await while_(); await says(ask("p6")); ok("opened by hand: again", c.shown.count == 1)
    c.removeAllDeliveredNotifications(); fresh()

    WKApplication.shared().applicationState = .active; await says(ask("a4")); ok("none while the app is in front", c.shown.isEmpty)
    WKApplication.shared().applicationState = .background; await says(ask("a5")); ok("again when it is not", c.shown.count == 1)
    Called.helping(["Ada's iPhone"]); ok("gone once the app is in front", c.shown.isEmpty)
    Called.helping([]); await says(ask("a6")); ok("none after the watch stopped helping", c.shown.isEmpty)

    let u = WKWatchConnectivityRefreshBackgroundTask(), other = WKRefreshBackgroundTask(); called.handle([u, other]); ok("a task with nothing to wait for goes back at once, another kind too", u.back == 1 && other.back == 1)
    s.activationState = .notActivated; let v = WKWatchConnectivityRefreshBackgroundTask(); called.handle([v]); ok("not before the link is up", v.back == 0)
    s.activationState = .activated; s.hasContentPending = false; await settle(); ok("and then", v.back == 1)
    var options = UNNotificationPresentationOptions.banner; called.userNotificationCenter(c, willPresent: UNNotification()) { options = $0 }; ok("in front no banner", options == [])
    forget()
}
await all()
print("notice: \(checks) checks, \(wrong) wrong"); exit(wrong == 0 ? 0 : 1)
