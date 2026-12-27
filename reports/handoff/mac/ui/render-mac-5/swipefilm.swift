// swipefilm <program> <case>: films the probe's window while trackpad-like scroll events (with phases, in points) are posted to that program only.
// Prints each sent event and, for each picture, where red (page 2), green (page 1) and blue (page 0) begin and end on one row.
import AppKit
import ScreenCaptureKit
setvbuf(stdout, nil, _IOFBF, 1 << 16)
let a = CommandLine.arguments, kind = a[2]
let p = Process(); p.executableURL = URL(fileURLWithPath: a[1]); p.standardOutput = FileHandle.nullDevice; try! p.run()
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); let tick = Double(tb.numer) / Double(tb.denom) / 1e9
nonisolated(unsafe) var letgo = false, kept: [CGImage] = []
let lock = NSLock()
func say(_ s: String) { lock.lock(); print(s); lock.unlock() }
func now() -> Double { Double(mach_absolute_time()) * tick }
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let i = b.imageBuffer, let at = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              (at[.status] as? Int) == SCFrameStatus.complete.rawValue, let when = at[.displayTime] as? UInt64 else { return }
        CVPixelBufferLockBaseAddress(i, .readOnly); defer { CVPixelBufferUnlockBaseAddress(i, .readOnly) }
        let w = CVPixelBufferGetWidth(i), r = CVPixelBufferGetBytesPerRow(i), m = CVPixelBufferGetBaseAddress(i)!.assumingMemoryBound(to: UInt8.self) + 200 * r
        var o = "", last = Character(" ")
        for x in 0..<w { let B = Int(m[x*4]), G = Int(m[x*4+1]), R = Int(m[x*4+2]); let c: Character = R > G + 60 && R > B + 60 ? "r" : G > R + 60 && G > B + 60 ? "g" : B > R + 60 && B > G + 60 ? "b" : "-"
            if c != last { o += " \(c)\(x)"; last = c } }
        if letgo && kept.count < 40, let c = CGContext(data: CVPixelBufferGetBaseAddress(i)!, width: w, height: CVPixelBufferGetHeight(i), bitsPerComponent: 8, bytesPerRow: r, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) { kept.append(c.makeImage()!) }
        say(String(format: "%.4f picture", Double(when) * tick) + o)
    }
}
typealias SetLoc = @convention(c) (CGEvent, CGPoint) -> Void
let setLoc = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation")!, to: SetLoc.self)
var origin = CGPoint.zero, wid: Int64 = 0
func send(_ dx: Int32, _ dy: Int32, _ phase: Int64, _ mom: Int64 = 0) {
    let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0)!
    e.location = CGPoint(x: origin.x + 300, y: origin.y + 180)
    e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1); e.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase); e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: mom)
    e.setIntegerValueField(CGEventField(rawValue: 51)!, value: wid); e.setIntegerValueField(CGEventField(rawValue: 91)!, value: wid); e.setIntegerValueField(CGEventField(rawValue: 92)!, value: wid)
    setLoc(e, CGPoint(x: 300, y: 180))
    e.postToPid(p.processIdentifier); say(String(format: "%.4f sent dx %d dy %d phase %d momentum %d", now(), dx, dy, phase, mom))
}
let out = Out(); let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task { do {
    var w: SCWindow?; for _ in 0..<100 { let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true); w = c.windows.first { $0.owningApplication?.processID == p.processIdentifier && $0.frame.width > 100 }; if w != nil { break }; try await Task.sleep(nanoseconds: 30_000_000) }
    let k = SCStreamConfiguration(); k.width = Int(w!.frame.width); k.height = Int(w!.frame.height); k.minimumFrameInterval = CMTime(value: 1, timescale: 120); k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.queueDepth = 8; k.pixelFormat = kCVPixelFormatType_32BGRA; k.colorSpaceName = CGColorSpace.sRGB
    let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: w!), configuration: k, delegate: out); try s.addStreamOutput(out, type: .screen, sampleHandlerQueue: DispatchQueue(label: "f")); try await s.startCapture()
    try await Task.sleep(nanoseconds: 1_000_000_000); origin = w!.frame.origin; wid = Int64(w!.windowID)
    // steps of 10 points each 16 ms; hold; let go
    let n = kind == "short" ? 20 : kind == "long" ? 36 : kind == "back" ? 40 : kind == "down" ? 20 : 8
    send(0, 0, 128); send(kind == "down" ? 0 : 10, kind == "down" ? 10 : 0, 1)
    for i in 1..<n { try await Task.sleep(nanoseconds: 16_000_000); let d: Int32 = kind == "back" && i >= 30 ? -20 : kind == "throw" ? 25 : 10; send(kind == "down" ? 0 : d, kind == "down" ? 10 : 0, 2) }
    if kind != "throw" { try await Task.sleep(nanoseconds: 400_000_000) }
    letgo = true; send(0, 0, 4)
    try await Task.sleep(nanoseconds: 1_500_000_000); try? await s.stopCapture() } catch { say("# error \(error)") }
    if p.isRunning { p.terminate() }; p.waitUntilExit(); if a.count > 3 { for (n, im) in kept.enumerated() { try? NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: String(format: "%@/%02d.png", a[3], n))) } }; fflush(stdout); exit(0) }
app.run()
