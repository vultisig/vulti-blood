// arc2: arc, and at the end of each line the two ends of the accent arc (its widest gap), degrees clockwise from the right.
// arc <program> [args]: runs the still probe, films its own window at up to 120 pictures a second, and writes for each picture:
// time s, step, region, accent pixels, circle's centre and radius (points), direction of the arc's middle in degrees clockwise.
import AppKit
import ScreenCaptureKit
import QuartzCore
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
        for (name, x0, x1, y0, y1) in [("A", 0, 120, 600, 720), ("B", 40, w, 130, 230)] {
            var n = 0.0, sx = 0.0, sy = 0.0, sxx = 0.0, syy = 0.0, sxy = 0.0, sz = 0.0, sxz = 0.0, syz = 0.0
            for y in y0..<min(y1, h) { for x in x0..<min(x1, w) {
                let q = m + y * r + x * 4, B = Int(q[0]), G = Int(q[1]), R = Int(q[2])
                if R > 170 && G > 110 && G < 190 && B < 110 { let X = Double(x), Y = Double(y), Z = X * X + Y * Y; n += 1; sx += X; sy += Y; sxx += X * X; syy += Y * Y; sxy += X * Y; sz += Z; sxz += X * Z; syz += Y * Z }
            } }
            if n < 20 { print(String(format: "%.5f", Double(at) * tick), step, name, Int(n)); continue }
            // Bins of a degree about the centre, found first; the widest empty run is the gap.
            let mx = sx / n, my = sy / n, a = sxx / n - mx * mx, c = syy / n - my * my, d = sxy / n - mx * my, e = (sxz / n - mx * sz / n) / 2, f = (syz / n - my * sz / n) / 2, D = a * c - d * d
            let cx = (e * c - f * d) / D, cy = (f * a - e * d) / D, rad = (sz / n - 2 * cx * mx - 2 * cy * my + cx * cx + cy * cy).squareRoot()
            var bin = [Int](repeating: 0, count: 360)
            for y in y0..<min(y1, h) { for x in x0..<min(x1, w) {
                let q = m + y * r + x * 4, B = Int(q[0]), G = Int(q[1]), R = Int(q[2])
                if R > 170 && G > 110 && G < 190 && B < 110 { bin[(Int(floor(atan2(Double(y) - cy, Double(x) - cx) * 180 / .pi)) + 360) % 360] += 1 }
            } }
            var best = 0, from = 0, run = 0
            for k in 0..<720 { if bin[k % 360] == 0 { run += 1; if run > best && run <= 360 { best = run; from = k - run + 1 } } else { run = 0 } }
            // the arc ends (clockwise) where the gap begins and begins where the gap ends
            print(String(format: "%.5f %@ %@ %d %.2f %.2f %.2f %.1f begin %d end %d gap %d", Double(at) * tick, step, name, Int(n), cx / 2, cy / 2, rad / 2, atan2(my - cy, mx - cx) * 180 / .pi, (from + best) % 360, from % 360, best))
        }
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
