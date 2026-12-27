// cmp <dirA> <dirB>: per picture, how many pixels differ by more than 24 of 255 in a channel, and where. cmp -s <out.png> <pics...>: a sheet, half size, 6 wide.
import AppKit
func px(_ p: String) -> (Int, Int, [UInt8])? {
    guard let d = NSImage(contentsOfFile: p), let c = d.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    var b = [UInt8](repeating: 0, count: c.width * c.height * 4)
    let x = CGContext(data: &b, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    x.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height)); return (c.width, c.height, b)
}
let a = Array(CommandLine.arguments.dropFirst())
if a[0] == "-s" {
    let f = Array(a.dropFirst(2)), n = 6, cw = 300, ch = 270, rows = (f.count + n - 1) / n
    let x = CGContext(data: nil, width: cw * n, height: ch * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    x.interpolationQuality = .high
    for (i, p) in f.enumerated() { guard let im = NSImage(contentsOfFile: p)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
        let s = min(Double(cw - 6) / Double(im.width), Double(ch - 6) / Double(im.height))
        x.draw(im, in: CGRect(x: Double(i % n * cw), y: Double((rows - 1 - i / n) * ch), width: Double(im.width) * s, height: Double(im.height) * s)) }
    try! NSBitmapImageRep(cgImage: x.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1])); exit(0)
}
for f in try! FileManager.default.contentsOfDirectory(atPath: a[0]).filter({ $0.hasSuffix(".png") }).sorted(by: { Int($0.prefix { $0 != "-" })! < Int($1.prefix { $0 != "-" })! }) {
    guard let p = px(a[0] + "/" + f), let q = px(a[1] + "/" + f) else { print(f, "missing"); continue }
    if p.0 != q.0 || p.1 != q.1 { print(f, "sizes", p.0, p.1, q.0, q.1); continue }
    var n = 0, x0 = 9999, x1 = 0, y0 = 9999, y1 = 0
    for i in 0..<(p.0 * p.1) where (0..<3).contains(where: { abs(Int(p.2[i * 4 + $0]) - Int(q.2[i * 4 + $0])) > 24 }) { n += 1; let x = i % p.0, y = i / p.0; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) }
    print(f, n == 0 ? "same" : "\(n) px differ in x \(x0/2)-\(x1/2) y \(y0/2)-\(y1/2) pt")
}
