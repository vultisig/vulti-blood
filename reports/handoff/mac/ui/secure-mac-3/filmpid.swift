// filmpid PID SECONDS DIR X Y W H: films the first window of that program (this session's own test programs) at 1x, up to 120 a second.
// Each picture: time, a sum over the rectangle (differs whenever what stands there does), pixels brighter than the ground there. Up to 100 pictures from the moment DIR/go exists are kept.
import AppKit
import ScreenCaptureKit
setvbuf(stdout, nil, _IOFBF, 1 << 16)
let a = CommandLine.arguments, pid = pid_t(a[1])!, secs = Double(a[2])!, dir = a[3], X = Int(a[4])!, Y = Int(a[5])!, W = Int(a[6])!, H = Int(a[7])!
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); let tick = Double(tb.numer) / Double(tb.denom) / 1e9
nonisolated(unsafe) var n = 0, kept: [(Int, CGImage)] = []
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let i = b.imageBuffer, let at = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              (at[.status] as? Int) == SCFrameStatus.complete.rawValue, let when = at[.displayTime] as? UInt64 else { return }
        CVPixelBufferLockBaseAddress(i, .readOnly); defer { CVPixelBufferUnlockBaseAddress(i, .readOnly) }
        let w = CVPixelBufferGetWidth(i), h = CVPixelBufferGetHeight(i), r = CVPixelBufferGetBytesPerRow(i), m = CVPixelBufferGetBaseAddress(i)!.assumingMemoryBound(to: UInt8.self)
        var sum = 0, br = 0; let q0 = m + Y * r; let ground = Int(q0[X*4]) + Int(q0[X*4+1]) + Int(q0[X*4+2])
        for y in Y..<min(Y+H, h) { let q = m + y * r; for x in X..<min(X+W, w) { let v = Int(q[x*4]) + Int(q[x*4+1]) + Int(q[x*4+2]); sum += v; if abs(v - ground) > 150 { br += 1 } } }
        n += 1; print(String(format: "%.4f %d sum %d marks %d", Double(when) * tick, n, sum, br))
        if kept.count < 100 && FileManager.default.fileExists(atPath: dir + "/go") {
            let c = CGContext(data: m, width: w, height: h, bitsPerComponent: 8, bytesPerRow: r, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!; kept.append((n, c.makeImage()!)) }
    }
}
let out = Out(); let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task { do {
    let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false); let w = c.windows.first { $0.owningApplication?.processID == pid && $0.frame.width > 200 && !($0.title ?? "").isEmpty && $0.windowLayer == 0 }!
    let k = SCStreamConfiguration(); k.width = Int(w.frame.width); k.height = Int(w.frame.height); k.minimumFrameInterval = CMTime(value: 1, timescale: 120); k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.queueDepth = 8; k.pixelFormat = kCVPixelFormatType_32BGRA; k.colorSpaceName = CGColorSpace.sRGB
    let s = SCStream(filter: SCContentFilter(desktopIndependentWindow: w), configuration: k, delegate: out); try s.addStreamOutput(out, type: .screen, sampleHandlerQueue: DispatchQueue(label: "f")); try await s.startCapture()
    try await Task.sleep(nanoseconds: UInt64(secs * 1e9)); try? await s.stopCapture() } catch { print("# error \(error)") }
    for (n, im) in kept { try? NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: String(format: "%@/%05d.png", dir, n))) }
    fflush(stdout); exit(0) }
app.run()
