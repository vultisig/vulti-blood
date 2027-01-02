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
}
await all()
print("notice, the model: \(checks) checks, \(wrong) wrong"); exit(wrong == 0 ? 0 : 1)
