// neither <folder>: for each line "step ms id before after" of jobs.txt: pixels of picture id that are neither the before's nor the after's (more than 24 of 255 off both)
import AppKit
func px(_ p: String) -> (Int, Int, [UInt8])? { guard let d = NSImage(contentsOfFile: p), let c = d.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    var b = [UInt8](repeating: 0, count: c.width * c.height * 4)
    let x = CGContext(data: &b, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    x.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height)); return (c.width, c.height, b) }
let dir = CommandLine.arguments[1]
for l in try! String(contentsOfFile: dir + "/jobs.txt", encoding: .utf8).split(separator: "\n") { let f = l.split(separator: " ").map(String.init)
    guard let a = px("\(dir)/\(f[2]).png"), let b = px("\(dir)/\(f[3]).png"), let c = px("\(dir)/\(f[4]).png"), a.0 == b.0, a.0 == c.0, a.1 == b.1, a.1 == c.1 else { print(l, "sizes differ"); continue }
    var n = 0, m = 0
    for i in 0..<(a.0 * a.1) { let q = i * 4; var x = false, y = false
        for k in 0..<3 { if abs(Int(a.2[q+k]) - Int(b.2[q+k])) > 24 { x = true }; if abs(Int(a.2[q+k]) - Int(c.2[q+k])) > 24 { y = true } }
        if y { m += 1 }; if x && y { n += 1 } }
    print(l, "neither", n, "not yet the last", m) }
