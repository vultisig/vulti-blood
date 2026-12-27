import SwiftUI
import AppKit
struct Form: View {
    @State var name = ""; @State var pw = ""; @State var last = ""
    @FocusState var at: Int?
    var body: some View {
        VStack(spacing: 10) {
            TextField("Name", text: $name).focused($at, equals: 0)
            SecureField("Password", text: $pw).focused($at, equals: 1)
            TextField("Last", text: $last).focused($at, equals: 2)
        }.padding(20).frame(width: 420, height: 220).onAppear { at = 0 }
        .onChange(of: name) { _, n in if n.count == 300 { print("held: plain 300 secret \(pw.count)"); fflush(stdout) } }
        .onChange(of: pw) { _, n in if n.count == 300 { print("held: plain \(name.count) secret 300"); fflush(stdout) } }
    }
}
@main struct P { @MainActor static func main() {
    let app = NSApplication.shared; app.setActivationPolicy(.regular)
    let w = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 420, height: 220), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    w.title = "typing probe (SwiftUI)"; w.contentView = NSHostingView(rootView: Form()); w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    typep_start(0); app.run()
} }
