import AppKit
// sheet OUT HEIGHT IN...   pictures side by side, each HEIGHT high
let a = CommandLine.arguments; let h = CGFloat(Double(a[2])!)
let ims = a[3...].compactMap { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: $0))) }
let ws = ims.map { CGFloat($0.pixelsWide) * h / CGFloat($0.pixelsHigh) }
let w = ws.reduce(0, +) + CGFloat(4 * (ims.count - 1))
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w), pixelsHigh: Int(h), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor.blue.setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
var x: CGFloat = 0
for (i, im) in ims.enumerated() { im.draw(in: NSRect(x: x, y: 0, width: ws[i], height: h)); x += ws[i] + 4 }
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
