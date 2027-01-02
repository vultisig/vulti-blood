// The released app's WatchModel.swift as put.py leaves it: woken without its window it looks at no share and gives the engine no identity, without which an offer ends
// before the store is asked (run.sh looks that the engine still has it so).
import Foundation

nonisolated(unsafe) var wrong = 0, checks = 0
func ok(_ what: String, _ yes: Bool) { checks += 1; if !yes { wrong += 1; print("WRONG: \(what)") } }
@MainActor func settle() async { for _ in 0..<20 { await Task.yield() }; try? await Task.sleep(nanoseconds: 5_000_000) }
@MainActor func all() async {
    let m = WatchModel.one, e = CosignWatch.one!
    func looks(_ f: () -> Void) async -> Int { let n = CosignerStore.looks; f(); await settle(); return CosignerStore.looks - n }
    // Started by a transfer: the link changes, the system says "background", a session that never was ends.
    ok("the link's change, woken", await looks { SystemLink.changed?() } == 0)
    SystemLink.there = true; ok("the phone in reach, woken", await looks { SystemLink.changed?() } == 0 && WatchLink.heres == 0)
    ok("the system's word that it is behind", await looks { m.phase(.background) } == 0)
    ok("the engine's word of a change", await looks { e.hooks.changed() } == 0)
    ok("no identity for an offer, nor the front", e.identity() == nil && !e.hooks.foreground() && Called.told.isEmpty)
    // In front: as ever.
    ok("in front it looks", await looks { m.phase(.active) } > 0 && m.helps.count == 1 && WatchLink.heres == 1 && e.identity() != nil && e.hooks.foreground())
    ok("and says whom it helps", Called.told.last == ["Ada's iPhone"])
    ok("the wrist down", await looks { m.phase(.inactive) } == 0 && e.identity() != nil)
    ok("a change in front", await looks { e.hooks.changed() } > 0)
    // Left, and not ended: the identity is still there, and an offer gets none.
    ok("once at leaving", await looks { m.phase(.background) } == 1)
    let n = Called.told.count
    ok("woken again with an identity there", await looks { SystemLink.changed?(); e.hooks.changed(); m.phase(.background) } == 0 && e.identity() == nil && Called.told.count == n)
    ok("in front again", await looks { m.phase(.active) } > 0 && e.identity() != nil)
    // Held to what a notice named.
    func may() -> [String] { ["cosign_unlock", "cosign_code", "cosign_pieces", "cosign_enroll"].filter { e.hooks.allows($0, "n") } }
    func press(_ t: PhoneAsk.Thing) -> PhoneAsk.Press { PhoneAsk.Press(thing: t, id: "n") }
    func again(_ o: Called.Opening) async { m.phase(.background); Called.next = o; m.phase(.active); await settle() }
    ok("by hand, all", may().count == 4 && !m.ended)
    await again(.notice(press(.code))); ok("by a notice, its ask alone", !e.hooks.allows("cosign_code", "m") && !e.hooks.allows("cosign_code", nil)); ok("by a notice, its thing", may() == ["cosign_code"] && e.identity() != nil && !m.ended)
    let joins = await e.hooks.ask("Another"); ok("nobody joins by it, or is asked", joins == nil && m.joining == nil)
    let was = Called.answers; e.hooks.event(.refused(asker: 1, reason: "far")); await settle(); ok("a no is no answer", may() == ["cosign_code"] && Called.answers == was)
    e.hooks.event(.code(asker: 1)); ok("once, at once", may().isEmpty && e.identity() == nil); await settle(); ok("and the page says so", m.ended && !m.ready && Called.answers == was + 1)
    m.phase(.inactive); m.phase(.active); await settle(); ok("the wrist up again is no new opening", may().isEmpty && m.ended)
    await again(.hand); ok("by hand again", may().count == 4 && !m.ended && e.identity() != nil)
    e.hooks.event(.unlocked(asker: 1)); await settle(); ok("by hand an answer ends nothing", may().count == 4 && !m.ended)
    // Not known at first.
    let h = WatchLink.heres; await again(.unsaid); ok("until it is known, nothing", may().isEmpty && e.identity() == nil && WatchLink.heres == h)
    m.tapped(press(.unlock)); ok("a tap after all", may() == ["cosign_unlock"]); try? await Task.sleep(nanoseconds: 1_200_000_000); ok("stays one", may() == ["cosign_unlock"] && WatchLink.heres == h + 1)
    await again(.unsaid); try? await Task.sleep(nanoseconds: 1_200_000_000); await settle(); ok("no tap in a second: by hand", may().count == 4 && WatchLink.heres == h + 2)
    // The press itself tells the phone, before the app is in front; and an offer that came meanwhile is answered in place of a word more.
    m.phase(.background); let q = WatchLink.heres; m.tapped(press(.unlock)); ok("the press says it at once", WatchLink.heres == q + 1)
    CosignWatch.early = true; Called.next = .notice(press(.unlock)); m.phase(.active); await settle(); ok("the early offer is answered", WatchLink.heres == q + 1 && !CosignWatch.early && may() == ["cosign_unlock"])
    // Three words for one press took the link for six seconds, and the second one brought a second offer.
    await again(.hand); let once = WatchLink.heres; for _ in 0..<4 { SystemLink.changed?(); m.phase(.inactive); m.phase(.active); await settle() }; ok("its word once", WatchLink.heres == once)
    m.phase(.background); WatchLink.loses = true; Called.next = .hand; m.phase(.active); await settle(); let lost = WatchLink.heres; try? await Task.sleep(nanoseconds: 500_000_000); await settle(); ok("a lost one is said again", lost == once + 1 && WatchLink.heres == once + 2)
    m.tapped(nil); ok("a notice that names nothing allows nothing", may().isEmpty && m.ended)
    await again(.unsaid); await again(.notice(press(.unlock))); try? await Task.sleep(nanoseconds: 1_200_000_000); ok("an opening before this one decides nothing", may() == ["cosign_unlock"])
    // The phone sends nothing to an app that may only be awake: this one says that it is in front until there is a session, and only while it is.
    let said = WatchLink.heres; try? await Task.sleep(nanoseconds: 8_500_000_000); ok("its word is said again", WatchLink.heres > said && WatchLink.heres <= said + 3)
    m.phase(.background); await settle(); let quiet = WatchLink.heres; try? await Task.sleep(nanoseconds: 4_500_000_000); ok("and not from behind", WatchLink.heres == quiet)
}
await all()
print("notice, the model: \(checks) checks, \(wrong) wrong"); exit(wrong == 0 ? 0 : 1)
