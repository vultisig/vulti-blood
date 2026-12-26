// The SwiftUI control for memory.sh: twenty rows and a counter, redrawn like the others.
import SwiftUI

func option(_ name: String, _ otherwise: String) -> String {
    for a in CommandLine.arguments where a.hasPrefix(name + "=") { return String(a.dropFirst(name.count + 1)) }
    return otherwise
}
let size = option("size", "700x560").split(separator: "x").map { CGFloat(Double($0) ?? 700) }
let tick = (Double(option("tick", "1000")) ?? 1000) / 1000
let stop = Date().addingTimeInterval(Double(option("for", "7")) ?? 7)

struct Page: View {
    @State var ticks = 0
    var body: some View {
        VStack(alignment: .leading) {
            Text("ticks \(ticks)")
            ScrollView { VStack(alignment: .leading) { ForEach(0..<20, id: \.self) { Text("Login \($0)") } } }
        }
        .padding().frame(width: size[0], height: size[1])
        .onAppear {
            guard tick > 0 else { return }
            Timer.scheduledTimer(withTimeInterval: tick, repeats: true) { t in
                if Date() > stop { t.invalidate() } else { ticks += 1 }
            }
        }
    }
}
@main struct Bare: App {
    init() { NSApplication.shared.setActivationPolicy(.regular) }
    var body: some Scene { WindowGroup { Page() } }
}
