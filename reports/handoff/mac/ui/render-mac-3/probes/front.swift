// front <x> <y> <w> <h> <seconds>: a grey window of its own at that place (from the top left), active, for so long
import AppKit
let a = CommandLine.arguments.dropFirst().map { Double($0)! }
let app = NSApplication.shared; app.setActivationPolicy(.regular)
let H = NSScreen.screens[0].frame.height
let w = NSWindow(contentRect: NSRect(x: a[0], y: H - a[1] - a[3], width: a[2], height: a[3]), styleMask: [.titled], backing: .buffered, defer: false)
w.title = "front"; w.backgroundColor = .darkGray; w.level = .normal; w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
DispatchQueue.main.asyncAfter(deadline: .now() + a[4]) { exit(0) }
app.run()
