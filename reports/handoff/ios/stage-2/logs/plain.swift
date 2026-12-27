import AppKit
// plain PNG...   how many different colours each picture has, and how much of it the commonest one covers
for path in CommandLine.arguments.dropFirst() {
    guard let rep = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: path))), let p = rep.bitmapData else { print("\(path): unreadable"); continue }
    var seen: [UInt32: Int] = [:]
    let n = rep.pixelsWide * rep.pixelsHigh, s = rep.bitsPerPixel / 8
    for y in 0..<rep.pixelsHigh { for x in 0..<rep.pixelsWide { let o = y * rep.bytesPerRow + x * s
        seen[UInt32(p[o]) << 16 | UInt32(p[o + 1]) << 8 | UInt32(p[o + 2]), default: 0] += 1 } }
    let top = seen.max { $0.value < $1.value }!
    print("\((path as NSString).lastPathComponent): \(rep.pixelsWide)x\(rep.pixelsHigh), \(seen.count) colours, #\(String(top.key, radix: 16)) covers \(String(format: "%.2f", Double(top.value) * 100 / Double(n)))%")
}
