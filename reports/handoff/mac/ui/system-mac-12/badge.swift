// badge FOLDER FROM TO: the travelling badge in each picture: its height (through its middle column), its width (through its middle row) and what the width lacks. The badge is square.
import AppKit
let a = CommandLine.arguments; var worst = 0, cut = 0, n = 0
for k in Int(a[2])!...Int(a[3])! {
    guard let d = try? Data(contentsOf: URL(fileURLWithPath: a[1] + String(format: "/%05d.png", k))), let b = NSBitmapImageRep(data: d) else { continue }
    func am(_ x: Int, _ y: Int) -> Bool { var p = [0, 0, 0, 0]; b.getPixel(&p, atX: x, y: y); return abs(p[0] - 232) < 6 && abs(p[1] - 162) < 6 && abs(p[2] - 58) < 8 }  // full amber: only the badge on top; list tiles are paler
    var x0 = 999, x1 = -1, y0 = 999, y1 = -1
    for y in 40..<160 { for x in 15..<130 where am(x, y) { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
    if x1 < 0 { continue }
    let w = x1 - x0 + 1, h = y1 - y0 + 1; n += 1; if h - w > 1 { cut += 1; worst = max(worst, h - w) }
    print("\(k): left \(x0) width \(w) height \(h)\(h - w > 1 ? "  CUT \(h - w)" : "")") }
print("\(a[1]) \(a[2])..\(a[3]): \(n) pictures, cut by 2 or more: \(cut), at most \(worst)")
