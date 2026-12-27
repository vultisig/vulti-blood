// act <pictures>: is the window's close button red (window active) or grey; accent pixels of the arc
import AppKit
for p in CommandLine.arguments.dropFirst() {
    guard let d = NSImage(contentsOfFile: p), let c = d.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print(p, "no picture"); continue }
    var b = [UInt8](repeating: 0, count: c.width * c.height * 4)
    let x = CGContext(data: &b, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    x.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
    var red = 0, n = 0
    for y in 10..<60 { for q in 0..<60 { let i = (y * c.width + q) * 4; if b[i] > 220 && b[i+1] < 120 && b[i+2] < 120 { red += 1 } } }
    for y in 600..<min(720, c.height) { for q in 0..<120 { let i = (y * c.width + q) * 4; if b[i] > 170 && b[i+1] > 110 && b[i+1] < 190 && b[i+2] < 110 { n += 1 } } }
    print(p, red > 50 ? "active" : "inactive", n > 1250 ? "RING" : n == 0 ? "none" : "one arc", n)
}
