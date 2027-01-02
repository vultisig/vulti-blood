import Foundation

nonisolated(unsafe) var wrong = 0, checks = 0
func ok(_ what: String, _ yes: Bool) { checks += 1; if !yes { wrong += 1; print("WRONG: \(what)") } }
func ask(_ id: String = "a1", _ thing: Any = "unlock", ago: Double = 0, t: Any = "asks") -> [String: Any] { ["t": t, "id": id, "for": thing, "at": Date().timeIntervalSince1970 - ago] }

// ---- what is an ask
let now = 1_800_000_000.0
func read(_ m: [String: Any]) -> PhoneAsk? { PhoneAsk.read(m, now: now) }
var m: [String: Any] = ["t": "asks", "id": "a", "for": "code", "at": now]
ok("an ask", read(m) == PhoneAsk(id: "a", thing: .code, left: 40)); m["for"] = "unlock"; m["at"] = now - 20; ok("what is left of two minutes", read(m)?.left == 100); m["for"] = "code"; m["at"] = now
for (k, v) in [("t", "over"), ("t", 1), ("for", "everything"), ("for", ""), ("id", ""), ("id", String(repeating: "x", count: 65)), ("id", 7), ("at", "now"), ("at", Double.nan), ("at", Double.infinity), ("at", -Double.infinity), ("at", now - 45.1), ("at", now + 5.1)] as [(String, Any)] {
    var x = m; x[k] = v; ok("none with \(k) \(v)", read(x) == nil); x[k] = nil; ok("none without \(k)", read(x) == nil)
}
m["at"] = now - 30; ok("one of thirty seconds", read(m) != nil); m["at"] = now + 5; ok("a clock a little ahead", read(m) != nil)
ok("its words", read(m)?.line("Ada's iPhone") == "Ada's iPhone is asking for a code" && PhoneAsk(id: "a", thing: .unlock).line("Ada's iPhone") == "Ada's iPhone is asking to unlock")
var p = PhoneAsk.Pace(); ok("three within ten minutes, and none for five", p.takes(now) && p.takes(now + 1) && p.takes(now + 599) && !p.takes(now + 599.5) && !p.takes(now + 898.9))
ok("three more, and none for an hour", p.takes(now + 899) && p.takes(now + 900) && p.takes(now + 901) && !p.takes(now + 902) && !p.takes(now + 901 + 3599))
ok("an hour each time", p.takes(now + 4501) && p.takes(now + 4502) && p.takes(now + 4503) && !p.takes(now + 4503 + 3599) && p.takes(now + 4503 + 3600))
p = PhoneAsk.Pace(); ok("one in five minutes is no matter", (0..<20).allSatisfy { p.takes(now + Double($0) * 301) } )
p = PhoneAsk.Pace(shown: [], until: now + 9e9, silences: 1); ok("a clock set back: five minutes, and no more", !p.takes(now) && !p.takes(now + 299) && p.takes(now + 300))
p = PhoneAsk.Pace(shown: [], until: now + 9e9, silences: 2); ok("or an hour", !p.takes(now) && !p.takes(now + 3599) && p.takes(now + 3600))
p = PhoneAsk.Pace(shown: [now + 9e9, now + 9e9]); ok("what was counted in the future counts as now", p.takes(now) && !p.takes(now + 1))
p = PhoneAsk.Pace(shown: [], until: now, silences: 2); ok("a day later a silence is short again", p.takes(now + 86400) && p.takes(now + 86401) && p.takes(now + 86402) && !p.takes(now + 86402 + 299) && p.takes(now + 86402 + 300))
p = PhoneAsk.Pace(shown: [], until: now, silences: 2); ok("and not before", p.takes(now + 86399) && p.takes(now + 86399) && p.takes(now + 86399) && !p.takes(now + 86399 + 3599))
func quick(_ t: Double) -> Bool { defer { p.tookBack() }; return p.takes(t) }
p = PhoneAsk.Pace(); ok("taken back: each third counts", (0..<9).allSatisfy { quick(now + Double($0)) } && !quick(now + 9))
p = PhoneAsk.Pace(); _ = p.takes(now); _ = p.takes(now + 1); ok("the silence that one brought goes with it", quick(now + 2) && p.takes(now + 3) && !p.takes(now + 4))
p = PhoneAsk.Pace(); _ = quick(now); let back = p; p.tookBack(); ok("once for one", p.shown == back.shown && p.silences == back.silences)
// ---- held to one thing
let pu = PhoneAsk.Press(thing: .unlock, id: "a"), pc = PhoneAsk.Press(thing: .code, id: "a"), u = Held.tapped(pu, now), cd = Held.tapped(pc, now), names = ["cosign_unlock", "cosign_code", "cosign_pieces", "cosign_enroll", "", "anything"]
func may(_ h: Held, _ t: Double) -> [String] { names.filter { h.allows($0, "a", at: t) } }
ok("a press is for its own ask alone", ["b", "", nil].allSatisfy { !u.allows("cosign_unlock", $0, at: now) && !cd.allows("cosign_code", $0, at: now) && Held.all.allows("cosign_unlock", $0, at: now) })
ok("by hand, all", may(.all, now) == names && Held.all.open(at: now) && Held.all.answered == .all)
ok("an unlock alone", may(u, now + 29.9) == ["cosign_unlock"] && u.open(at: now + 29.9)); ok("a code alone", may(cd, now + 29.9) == ["cosign_code"])
ok("for its time", may(u, now + 30).isEmpty && !u.open(at: now + 30)); ok("once", may(u.answered, now).isEmpty && !cd.answered.open(at: now) && Held.nothing.answered == .nothing)
ok("over", PhoneAsk.over(["t": "over", "id": "a"]) == "a" && PhoneAsk.over(["t": "over"]) == nil && PhoneAsk.over(m) == nil)

// ---- what the watch does with it
@MainActor func settle() async { for _ in 0..<20 { await Task.yield() }; try? await Task.sleep(nanoseconds: 5_000_000) }
@MainActor func all() async {
    let c = UNUserNotificationCenter.current(), s = WCSession.default, link = SystemLink(), called = Called()
    // The count of notices is looked at in its own part alone.
    var counts = false
    func says(_ m: [String: Any]) async { if !counts { Called.answered() }; link.session(s, didReceiveUserInfo: m); await settle() }
    func forget() { for k in ["helping", "notices", "noticesUntil", "noticesSilences", "noticeGiven", "notice"] { UserDefaults.standard.removeObject(forKey: k) } }
    func fresh() { UserDefaults.standard.removeObject(forKey: "notices"); UserDefaults.standard.removeObject(forKey: "noticesOver") }
    func while_() async { try? await Task.sleep(nanoseconds: 2_300_000_000); await settle() }
    forget()
    UserDefaults.standard.set(true, forKey: "noticesOver")
    called.applicationDidFinishLaunching()
    ok("an older word for silence is gone", UserDefaults.standard.object(forKey: "noticesOver") == nil); ok("the link is there without a window", WatchModel.made == 1 && c.delegate === called)
    await says(ask()); ok("one that helps nobody shows nothing", c.shown.isEmpty && c.questions == 0)
    Called.helping([]); ok("nobody is asked about notices before there is a phone", c.questions == 0)
    Called.helping(["Ada's iPhone"]); await settle(); ok("asked with a phone, and allowed: nothing to say", c.questions == 1 && !WatchModel.one.silent)
    c.yes = false; Called.helping(["Ada's iPhone"]); await settle(); ok("not allowed: the page says it", WatchModel.one.silent)
    Called.helping([]); ok("nobody to be told of", !WatchModel.one.silent); c.yes = true; Called.helping(["Ada's iPhone"]); await settle(); ok("allowed since", !WatchModel.one.silent)

    let t = WKWatchConnectivityRefreshBackgroundTask(); s.hasContentPending = true; c.holds = true
    called.handle([t]); ok("awake while the link has something", t.back == 0)
    await says(ask()); ok("shown", c.shown.count == 1 && c.shown[0].content.title == "Ada's iPhone is asking to unlock" && c.shown[0].content.body.isEmpty && c.shown[0].content.sound != nil)
    Called.longest = 0.2; let long = WKWatchConnectivityRefreshBackgroundTask(); called.handle([long]); await settle(); ok("held", long.back == 0)
    try? await Task.sleep(nanoseconds: 300_000_000); ok("but not for long, and given back once", long.back == 1 && t.back == 0); Called.longest = 5
    s.hasContentPending = false; await settle(); ok("awake until the system has the notice", t.back == 0)
    c.late.forEach { $0() }; c.late = []; c.holds = false; await settle(); ok("then the task goes back, once", t.back == 1)
    for (k, title) in [("unlock", "Unlock"), ("code", "Send code")] { let b = c.categories.first { $0.identifier == k }?.actions ?? []; ok("one button, which opens the app: \(k)", b.count == 1 && b[0].title == title && b[0].options == [.foreground, .authenticationRequired] && c.categories.count == 2) }
    ok("the notice has its button", c.shown[0].content.categoryIdentifier == "unlock")
    c.removeAllDeliveredNotifications(); await says(ask()); ok("said again it is not given again", c.shown.isEmpty); UserDefaults.standard.removeObject(forKey: "noticeGiven"); await says(ask())
    await says(["t": "over", "id": "other"]); ok("another's end takes nothing away", c.shown.count == 1)
    c.said = []; await says(ask("a2", "code")); ok("the old one is gone, and known to be, before the new one is given", c.said == ["which", "remove a1", "which", "add a2"]); ok("a new one takes the place of the old", c.shown.count == 1 && c.shown[0].content.categoryIdentifier == "code" && c.shown[0].content.title == "Ada's iPhone is asking for a code")
    await says(["t": "over", "id": "a1"]); ok("the old one's end leaves the new one", c.shown.count == 1)
    await says(["t": "over", "id": "a2"]); ok("its own end takes it away", c.shown.isEmpty)
    await says(ask(ago: 31)); ok("one that lay about", c.shown.isEmpty)
    await says(ask("a3", "everything")); await says([:]); await says(ask(t: "offer")); ok("nothing else shows anything", c.shown.isEmpty)

    // Who opened the app?
    func is_(_ o: Called.Opening, _ t: PhoneAsk.Thing?, _ id: String = "o1") -> Bool { switch o { case .hand: return false; case .notice(let x): return x.thing == t && x.id == id; case .unsaid: return t == nil } }
    func hand(_ o: Called.Opening) -> Bool { if case .hand = o { return true }; return false }
    func aged(_ s: Double) { var r = UserDefaults.standard.dictionary(forKey: "notice")!; r["at"] = Date().timeIntervalSince1970 - s; r["end"] = (r["end"] as! Double) - s; UserDefaults.standard.set(r, forKey: "notice") }
    fresh(); _ = Called.opening(); ok("by hand", hand(Called.opening()))
    await says(ask("o1", "code")); ok("beside a notice of now it is held to it", is_(Called.opening(), .code)); ok("once", hand(Called.opening()))
    await says(ask("o2")); await says(["t": "over", "id": "o2"]); ok("one that was ended holds nobody", hand(Called.opening()))
    await says(ask("o3")); aged(61); ok("one that still stands holds to it", !is_(Called.opening(), nil)); await says(ask("o3b")); aged(141); ok("an old one: not known yet", is_(Called.opening(), nil)); fresh()
    await says(ask("o4", "code")); called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!)) {}; await settle()
    ok("a tap is told to the model, with its thing", WatchModel.one.taps == [PhoneAsk.Press(thing: .code, id: "o4")]); ok("and before the app is in front too", is_(Called.opening(), .code, "o4")); ok("for one opening", hand(Called.opening()))
    await says(ask("o5", "code")); _ = Called.opening(); WKApplication.shared().applicationState = .active; called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!)) {}; await settle()
    WKApplication.shared().applicationState = .background; ok("a tap told when the app was in front already is for that opening", hand(Called.opening()) && WatchModel.one.taps == ["o4", "o5"].map { PhoneAsk.Press(thing: .code, id: $0) })
    await says(ask("o6")); called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!, UNNotificationDismissActionIdentifier)) {}; await settle(); ok("wiped away is never a yes", WatchModel.one.taps.count == 2)
    called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!, "later")) {}; called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!, "code")) {}; await settle(); ok("nor anything else, nor another's button", WatchModel.one.taps.count == 2)
    called.userNotificationCenter(c, didReceive: UNNotificationResponse(c.shown.first!, "unlock")) {}; await settle(); ok("the button is", WatchModel.one.taps.count == 3)
    await says(["t": "over", "id": "o6"]); ok("the phone's call ends after the press, before the app is in front: held to it all the same, and not as by hand", is_(Called.opening(), .unlock, "o6")); WatchModel.one.taps.removeLast(); fresh()
    called.userNotificationCenter(c, didReceive: UNNotificationResponse()) {}; await settle(); ok("one that says nothing, as nothing", WatchModel.one.taps.count == 3 && WatchModel.one.taps.last! == nil)
    c.removeAllDeliveredNotifications(); try? await Task.sleep(nanoseconds: 4_100_000_000)

    // The fourth in five minutes, and who opened the app.
    fresh(); counts = true; for i in 0..<3 { await says(ask("p\(i)")); ok("notice \(i + 1)", c.shown.first?.identifier == "p\(i)") }
    c.removeAllDeliveredNotifications(); await says(ask("p3")); ok("no fourth", c.shown.isEmpty)
    called.userNotificationCenter(c, didReceive: UNNotificationResponse()) {}; Called.helping(["Ada's iPhone"]); await while_()
    await says(ask("p4")); ok("a tap does not open it for more", c.shown.isEmpty)
    Called.helping(["Ada's iPhone"]); called.userNotificationCenter(c, didReceive: UNNotificationResponse()) {}; await while_()
    await says(ask("p5")); ok("nor one that is told after the app is in front", c.shown.isEmpty)
    try? await Task.sleep(nanoseconds: 2_000_000_000)
    Called.helping(["Ada's iPhone"]); await while_(); await says(ask("p6")); ok("opened by hand: again", c.shown.count == 1)
    c.removeAllDeliveredNotifications(); fresh()

    // Ten asks, each answered: ten notices. Three that nobody answers, and silence.
    for i in 0..<10 { await says(ask("t\(i)")); ok("ten answered, notice \(i + 1)", c.shown.first?.identifier == "t\(i)"); c.removeAllDeliveredNotifications(); Called.answered() }
    for i in 0..<9 { await says(ask("b\(i)")); ok("taken back, notice \(i + 1)", c.shown.count == 1); await says(["t": "over", "id": i == 4 ? "another" : "b\(i)"]); if i == 4 { await says(["t": "over", "id": "b4"]) } }
    await says(ask("b9")); ok("each third counted: three are silence", c.shown.isEmpty); Called.answered()
    for i in 0..<4 { await says(ask("r\(i)")); ok("run out, \(i + 1)", c.shown.isEmpty == (i == 3)); if i < 3 { aged(119); await says(["t": "over", "id": "r\(i)"]) } }; Called.answered()
    for i in 0..<4 { await says(ask("n\(i)")); ok("nobody answers, \(i + 1)", c.shown.isEmpty == (i == 3)); c.removeAllDeliveredNotifications() }
    counts = false
    // The two tries, each by itself; and one that is on its way is taken back as one that is there.
    ok("as it ships: at once, and the task back after it", Called.later == 0 && !Called.handsBackFirst)
    for (later, first) in [(0.0, false), (1, false), (0, true)] {
        Called.later = later; Called.handsBackFirst = first; c.holds = true; s.hasContentPending = true
        let w = WKWatchConnectivityRefreshBackgroundTask(); called.handle([w]); await says(ask("k\(later)\(first)"))
        ok("given \(later) s later, the task back first: \(first)", c.shown.count == 1 && c.shown[0].when == (later > 0 ? later : nil) && (w.back == 1) == first)
        s.hasContentPending = false; c.late.forEach { $0() }; c.late = []; c.holds = false; await settle(); ok("and back once", w.back == 1)
    }
    Called.later = 1; Called.handsBackFirst = false; fresh(); c.removeAllDeliveredNotifications()
    c.waits = true; await says(ask("w1")); await says(["t": "over", "id": "w1"]); ok("over before it is shown: it does not come", c.coming.isEmpty)
    await says(ask("w2")); await says(ask("w3")); ok("the next one takes its place", c.coming.map(\.identifier) == ["w3"]); c.coming = []; c.waits = false; Called.later = 0
    // At its end it goes by itself: a wake is asked for, and nothing goes before that.
    let wakes = WKApplication.shared().wakes.count; await says(ask("e1")); ok("a wake is asked for its end", WKApplication.shared().wakes.count == wakes + 1 && abs(WKApplication.shared().wakes.last!.timeIntervalSinceNow - 120) < 1)
    let soon = WKApplicationRefreshBackgroundTask(); called.handle([soon]); await settle(); ok("too early: it stands", soon.back == 1 && c.shown.count == 1)
    aged(100); let late = WKApplicationRefreshBackgroundTask(); called.handle([late]); await settle(); ok("it stands as long as the phone asks", c.shown.count == 1)
    aged(121); let end = WKApplicationRefreshBackgroundTask(); called.handle([end]); await settle(); ok("at its end it is gone", end.back == 1 && c.shown.isEmpty)
    fresh()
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
