// shots <program> <folder>: runs it; for each line it prints, waits 0.75 s and takes a picture of that program's own window only.
import AppKit
import ScreenCaptureKit
let args = CommandLine.arguments
let p = Process(); p.executableURL = URL(fileURLWithPath: args[1]); p.arguments = Array(args.dropFirst(3))
let pipe = Pipe(); p.standardOutput = pipe
try! p.run()
func shot(_ pid: pid_t, _ to: String) async {
    do {
        let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let w = c.windows.filter({ $0.owningApplication?.processID == pid && $0.windowLayer == 0 && $0.frame.width > 100 }).first else { print("  no window on screen"); return }
        let f = SCContentFilter(desktopIndependentWindow: w), k = SCStreamConfiguration()
        k.width = Int(w.frame.width * 2); k.height = Int(w.frame.height * 2); k.showsCursor = false; k.ignoreShadowsSingleWindow = true
        let i = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: k)
        try NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: to))
        print("  \(Int(w.frame.width))x\(Int(w.frame.height))")
    } catch { print("  shot failed: \(error)") }
}
setvbuf(stdout, nil, _IOLBF, 0)
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task {
    for try await l in pipe.fileHandleForReading.bytes.lines {
        print(l); try await Task.sleep(nanoseconds: 750_000_000)
        await shot(p.processIdentifier, args[2] + "/" + l.replacingOccurrences(of: " ", with: "-") + ".png")
    }
    p.waitUntilExit(); print("exit", p.terminationStatus); exit(0)
}
app.run()
