// dotfilm <program> [args]: films the probe's own window at up to 120 pictures a second; for each picture: time, step, and centre (points) and
// pixels of every group of accent-coloured pixels.
import AppKit
import ScreenCaptureKit
setvbuf(stdout, nil, _IOFBF, 1 << 16)
let args = CommandLine.arguments
let p = Process(); p.executableURL = URL(fileURLWithPath: args[1]); p.arguments = Array(args.dropFirst(2))
let pipe = Pipe(); p.standardOutput = pipe; try! p.run()
nonisolated(unsafe) var step = "0"
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); let tick = Double(tb.numer) / Double(tb.denom) / 1e9
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
    func stream(_ s: SCStream, didStopWithError e: Error) { print("# stopped \(e.localizedDescription)") }
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let i = b.imageBuffer, let a = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              (a[.status] as? Int) == SCFrameStatus.complete.rawValue, let at = a[.displayTime] as? UInt64 else { return }
        CVPixelBufferLockBaseAddress(i, .readOnly); defer { CVPixelBufferUnlockBaseAddress(i, .readOnly) }
        let w = CVPixelBufferGetWidth(i), h = CVPixelBufferGetHeight(i), r = CVPixelBufferGetBytesPerRow(i), m = CVPixelBufferGetBaseAddress(i)!.assumingMemoryBound(to: UInt8.self)
        var on = [Bool](repeating: false, count: w * h)
        for y in 60..<h { for x in 0..<w { let q = m + y * r + x * 4; if q[2] > 170 && q[1] > 110 && q[1] < 190 && q[0] < 110 { on[y * w + x] = true } } }
        var line = String(format: "%.5f ", Double(at) * tick) + step
        for y in 60..<h { for x in 0..<w where on[y * w + x] {
            var st = [(x, y)], n = 0.0, sx = 0.0, sy = 0.0; on[y * w + x] = false
            while let (a, b) = st.popLast() { n += 1; sx += Double(a); sy += Double(b)
                for (c, d) in [(a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)] where c >= 0 && c < w && d >= 0 && d < h && on[d * w + c] { on[d * w + c] = false; st.append((c, d)) } }
            if n >= 12 { line += String(format: " %.2f,%.2f,%d", sx / n / 2, sy / n / 2, Int(n)) }
        } }
        print(line)
    }
}
let out = Out(); nonisolated(unsafe) var stream: SCStream?
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task {
    do {
    for try await l in pipe.fileHandleForReading.bytes.lines {
        step = l.replacingOccurrences(of: " ", with: "-"); print("# \(CACurrentMediaTime()) \(step)")
        if stream == nil {
            let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            guard let w = c.windows.first(where: { $0.owningApplication?.processID == p.processIdentifier && $0.frame.width > 100 }) else { continue }
            let k = SCStreamConfiguration(); k.width = Int(w.frame.width * 2); k.height = Int(w.frame.height * 2); k.minimumFrameInterval = CMTime(value: 1, timescale: 120); k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.queueDepth = 8; k.pixelFormat = kCVPixelFormatType_32BGRA; k.colorSpaceName = CGColorSpace.sRGB
            stream = SCStream(filter: SCContentFilter(desktopIndependentWindow: w), configuration: k, delegate: out)
            try stream!.addStreamOutput(out, type: .screen, sampleHandlerQueue: DispatchQueue(label: "f")); try await stream!.startCapture()
        }
    }
    } catch { print("# error \(error)") }
    p.waitUntilExit(); fflush(stdout); exit(0)
}
app.run()
