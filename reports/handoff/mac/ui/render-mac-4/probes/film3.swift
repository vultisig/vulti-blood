// secfilm <folder> <y0> <y1> <program> [args]: films the program's own window at up to 120 pictures a second; region y0..y1 (points) is
// compared with the picture before; each different one is kept once (as PNG) and read by the system's text recognition at the end.
// Lines: "P time step id" for a picture whose region changed; "# time step" for a line of the program; "T id | text | text" at the end.
import AppKit
import ScreenCaptureKit
import Vision
setvbuf(stdout, nil, _IOFBF, 1 << 16)
let a = CommandLine.arguments, dir = a[1], Y0 = Int(a[2])! * 2, Y1 = Int(a[3])! * 2
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
let p = Process(); p.executableURL = URL(fileURLWithPath: a[4]); p.arguments = Array(a.dropFirst(5))
let pipe = Pipe(); p.standardOutput = pipe; try! p.run()
nonisolated(unsafe) var step = "0"
nonisolated(unsafe) var seen: [Int: Int] = [:]
nonisolated(unsafe) var kept: [CGImage] = []
nonisolated(unsafe) var last = -1
nonisolated(unsafe) var pictures = 0
nonisolated(unsafe) var fresh = 0
nonisolated(unsafe) var lastStatus = -9
func note(_ s: Int?) -> Bool { if s != lastStatus { lastStatus = s ?? -1; print(String(format: "S %.4f status %d", CACurrentMediaTime(), lastStatus)) }; return true }
let every = Int(ProcessInfo.processInfo.environment["EVERY"] ?? "1")!  // keep only each so-manieth different picture
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); let tick = Double(tb.numer) / Double(tb.denom) / 1e9
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
    func stream(_ s: SCStream, didStopWithError e: Error) { print("# stopped \(e.localizedDescription)") }
    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let i = b.imageBuffer, let at = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              note(at[.status] as? Int), (at[.status] as? Int) == SCFrameStatus.complete.rawValue, let when = at[.displayTime] as? UInt64 else { return }
        CVPixelBufferLockBaseAddress(i, .readOnly); defer { CVPixelBufferUnlockBaseAddress(i, .readOnly) }
        let w = CVPixelBufferGetWidth(i), h = CVPixelBufferGetHeight(i), r = CVPixelBufferGetBytesPerRow(i), m = CVPixelBufferGetBaseAddress(i)!
        pictures += 1
        var H = Hasher()
        for y in Y0..<min(Y1, h) { H.combine(bytes: UnsafeRawBufferPointer(start: m + y * r, count: w * 4)) }
        let k = H.finalize()
        if seen[k] == nil, every > 1 { fresh += 1; if fresh % every != 0 { return } }
        if seen[k] == nil {
            seen[k] = kept.count
            let bytes = CFDataCreate(nil, m.assumingMemoryBound(to: UInt8.self), h * r)!
            kept.append(CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: r, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: CGDataProvider(data: bytes)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!)
        }
        if seen[k]! != last { last = seen[k]!; print(String(format: "P %.4f %@ %d", Double(when) * tick, step, last)) }
    }
}
let out = Out(); nonisolated(unsafe) var stream: SCStream?
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
Task {
    do {
    for try await l in pipe.fileHandleForReading.bytes.lines {
        step = l.replacingOccurrences(of: " ", with: "-"); print(String(format: "# %.4f %@", CACurrentMediaTime(), step))
        if stream == nil {
            let c = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            guard let w = c.windows.first(where: { $0.owningApplication?.processID == p.processIdentifier && $0.frame.width > 100 }) else { continue }
            let k = SCStreamConfiguration(); k.width = Int(w.frame.width * 2); k.height = Int(w.frame.height * 2); k.minimumFrameInterval = CMTime(value: 1, timescale: 120); k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.queueDepth = 8; k.pixelFormat = kCVPixelFormatType_32BGRA; k.colorSpaceName = CGColorSpace.sRGB
            stream = SCStream(filter: SCContentFilter(desktopIndependentWindow: w), configuration: k, delegate: out)
            try stream!.addStreamOutput(out, type: .screen, sampleHandlerQueue: DispatchQueue(label: "f")); try await stream!.startCapture()
        }
    }
    } catch { print("# error \(error)") }
    try? await stream?.stopCapture()
    p.waitUntilExit()
    print("# pictures \(pictures), different \(kept.count), exit \(p.terminationStatus)")
    for (n, im) in kept.enumerated() {
        try? NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: dir + "/\(n).png"))
        let q = VNRecognizeTextRequest(); q.recognitionLevel = .accurate; q.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: im).perform([q])
        print("T \(n) | " + ((q.results ?? []).sorted { $0.boundingBox.maxY > $1.boundingBox.maxY }.compactMap { $0.topCandidates(1).first?.string }).joined(separator: " | "))
    }
    fflush(stdout); exit(0)
}
app.run()
