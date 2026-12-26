import SwiftUI
import AppKit
// Samples Animation.default beside known springs at the same moments, inside a real animation.
nonisolated(unsafe) var seen: [(Double, [Double?])] = []
let known: [(String, Animation)] = [("default", .default), ("smooth(0.5)", .smooth(duration: 0.5)), ("spring(0.55,1.0)", .spring(response: 0.55, dampingFraction: 1.0)),
    ("spring(0.55,0.825)", .spring(response: 0.55, dampingFraction: 0.825)), ("easeInOut(0.35)", .easeInOut(duration: 0.35))]
struct Tap: CustomAnimation {
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let whole = value.magnitudeSquared.squareRoot()
        seen.append((time, known.map { k in var c = context; return k.1.animate(value: value, time: time, context: &c).map { whole > 0 ? $0.magnitudeSquared.squareRoot() / whole : 0 } }))
        return time > 1.2 ? nil : value.scaled(by: min(time / 1.2, 1))
    }
}
struct P: View { @State var on = false
    var body: some View { Color.gray.frame(width: 50, height: 50).offset(x: on ? 100 : 0).frame(width: 300, height: 100).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation(Animation(Tap())) { on = true } } } } }
@main struct M { @MainActor static func main() {
    let a = NSApplication.shared; a.setActivationPolicy(.regular)
    let w = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 300, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
    w.contentView = NSHostingView(rootView: P()); w.makeKeyAndOrderFront(nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
        print("time", known.map(\.0).joined(separator: " | "))
        var next = 0.0
        for (t, v) in seen where t >= next { print(String(format: "%.3f", t), v.map { $0.map { String(format: "%.4f", $0) } ?? "done" }.joined(separator: " | ")); next = t + 0.045 }
        exit(0) }
    a.run() } }
