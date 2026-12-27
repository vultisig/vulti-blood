// unc2 <out folder> <act|quiet> <program> [args]: the program changes something every 3 s and says so. A window of mine lies over all of its window from
// 1.6 s after each change until the next is due, less or more by -60..20 ms. Stills of the program's window 0.3 and 1.2 s after each change, read by text recognition.
import AppKit
import ScreenCaptureKit
import Vision
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments, dir = a[1], act = a[2] == "act"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
let p = Process(); p.executableURL = URL(fileURLWithPath: a[3]); p.arguments = Array(a.dropFirst(4))
let pipe = Pipe(); p.standardOutput = pipe
let app = NSApplication.shared; app.setActivationPolicy(act ? .regular : .accessory)
let H = NSScreen.screens[0].frame.height
let cover = NSWindow(contentRect: NSRect(x: 560, y: H - 88 - 672, width: 660, height: 672), styleMask: [.titled], backing: .buffered, defer: false)
cover.backgroundColor = .darkGray; cover.isReleasedWhenClosed = false
let offs = [-60, -40, -30, -20, -10, 0, 10, 20].map { Double($0) / 1000 }
@MainActor func still(_ name: String) async {
    do {
        let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let w = c.windows.filter({ $0.owningApplication?.processID == p.processIdentifier && $0.windowLayer == 0 && $0.frame.width > 100 }).first else { print("I \(name) no window"); return }
        let k = SCStreamConfiguration(); k.width = Int(w.frame.width * 2); k.height = Int(w.frame.height * 2); k.showsCursor = false; k.ignoreShadowsSingleWindow = true
        let i = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: w), configuration: k)
        try NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
        let q = VNRecognizeTextRequest(); q.recognitionLevel = .accurate; q.usesLanguageCorrection = false; try? VNImageRequestHandler(cgImage: i).perform([q])
        print("I \(name) | " + ((q.results ?? []).sorted { $0.boundingBox.maxY > $1.boundingBox.maxY }.compactMap { $0.topCandidates(1).first?.string }).joined(separator: " | "))
    } catch { print("I \(name) failed \(error)") }
}
Task { @MainActor in
    try! p.run(); var n = 0
    for try await l in pipe.fileHandleForReading.bytes.lines {
        let s = l.replacingOccurrences(of: " ", with: "-"), t = CACurrentMediaTime(); n += 1
        let off = offs[n % offs.count]
        print(String(format: "# %.4f %@", t, s))
        func at(_ d: Double, _ f: @escaping @MainActor () async -> Void) { Task { @MainActor in try? await Task.sleep(nanoseconds: UInt64(max(0, t + d - CACurrentMediaTime()) * 1e9)); await f() } }
        at(0.3) { await still(s + "@0.3") }
        at(1.2) { await still(s + "@1.2") }
        at(1.6) { cover.orderFrontRegardless(); if act { app.activate(ignoringOtherApps: true) } }
        at(3.0 + off) { cover.orderOut(nil); if act { app.hide(nil) }; print(String(format: "U %.4f off %.0f", CACurrentMediaTime(), off * 1000)) }
    }
    p.waitUntilExit(); exit(0)
}
app.run()
