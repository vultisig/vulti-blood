// lockfilm <folder> <seconds> <amber rrggbb> <program> [args]: films that program's own window at up to 120 pictures a second at 1x. For each picture: time, pixels of the
// colour given, bright pixels, the box of bright pixels. The eight pictures from the one in which the colour goes are kept as PNG, and any later one in which it comes back.
import AppKit
import ScreenCaptureKit
setvbuf(stdout, nil, _IOFBF, 1 << 16)
let a = CommandLine.arguments, dir = a[1], secs = Double(a[2])!, C = Int(a[3], radix: 16)!, cr = C >> 16, cg = C >> 8 & 255, cb = C & 255
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
let p = Process(); p.executableURL = URL(fileURLWithPath: a[4]); p.arguments = Array(a.dropFirst(5)); p.standardOutput = FileHandle.nullDevice; try! p.run()
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); let tick = Double(tb.numer) / Double(tb.denom) / 1e9
nonisolated(unsafe) var n = 0, keep = 0, before = 0, kept: [(Int, CGImage)] = []
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let i = b.imageBuffer, let at = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              (at[.status] as? Int) == SCFrameStatus.complete.rawValue, let when = at[.displayTime] as? UInt64 else { return }
        CVPixelBufferLockBaseAddress(i, .readOnly); defer { CVPixelBufferUnlockBaseAddress(i, .readOnly) }
        let w = CVPixelBufferGetWidth(i), h = CVPixelBufferGetHeight(i), r = CVPixelBufferGetBytesPerRow(i), m = CVPixelBufferGetBaseAddress(i)!.assumingMemoryBound(to: UInt8.self)
        var am = 0, br = 0, x0 = w, x1 = 0, y0 = h, y1 = 0
        for y in 40..<h { let q = m + y * r; for x in 2..<(w - 2) { let B = Int(q[x*4]), G = Int(q[x*4+1]), R = Int(q[x*4+2])
            if abs(R - cr) < 40 && abs(G - cg) < 40 && abs(B - cb) < 40 { am += 1 }
            if R + G + B > 330 { br += 1; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } } }
        // the grey of the door on the middle row: how far it begins from the left edge
        let q = m + (h * 3 / 4) * r; var inset = -1; for x in 2..<w/2 { if Int(q[x*4]) + Int(q[x*4+1]) + Int(q[x*4+2]) > 105 { inset = x; break } }
        n += 1
        if am == 0 && before > 0 { keep = 8 }
        if keep > 0 { keep -= 1; let c = CGContext(data: m, width: w, height: h, bitsPerComponent: 8, bytesPerRow: r, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; if kept.count < 160 { kept.append((n, c.makeImage()!)) } }
        before = am
        print(String(format: "%d %.4f colour %d bright %d box %d..%d,%d..%d inset %d", n, Double(when) * tick, am, br, x0, x1, y0, y1, inset))
    }
}
let out = Out(); let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task { do {
    var w: SCWindow?; for _ in 0..<100 { let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true); w = c.windows.first { $0.owningApplication?.processID == p.processIdentifier && $0.frame.width > 100 }; if w != nil { break }; try await Task.sleep(nanoseconds: 30_000_000) }
    let k = SCStreamConfiguration(); k.width = Int(w!.frame.width); k.height = Int(w!.frame.height); k.minimumFrameInterval = CMTime(value: 1, timescale: 120); k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.queueDepth = 8; k.pixelFormat = kCVPixelFormatType_32BGRA; k.colorSpaceName = CGColorSpace.sRGB
    let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: w!), configuration: k, delegate: out); try s.addStreamOutput(out, type: .screen, sampleHandlerQueue: DispatchQueue(label: "f")); try await s.startCapture()
    try await Task.sleep(nanoseconds: UInt64(secs * 1e9)); try? await s.stopCapture() } catch { print("# error \(error)") }
    if p.isRunning { p.terminate() }; p.waitUntilExit()
    for (n, im) in kept { try? NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: String(format: "%@/%05d.png", dir, n))) }
    fflush(stdout); exit(0) }
app.run()
