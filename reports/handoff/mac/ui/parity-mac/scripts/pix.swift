// pix : measures in PNG pictures, in sRGB. Lines on stdin, tabs between words; positions in points (2 pixels each unless the file says otherwise by "scale").
//   ink FILE x y w h        ground colour, ink colour, box of the ink (x y w h, points), share of ink
//   diff A B ax ay bx by w h OUT   differing pixels where A at ax,ay lies over B at bx,by; OUT "-" for none
//   at FILE x y             one pixel
//   run FILE h|v x y len    runs of colour along a line
import AppKit
setvbuf(stdout, nil, _IOLBF, 0)
final class Im { let w: Int, h: Int, k: Int; var d: [UInt8]
    init?(_ p: String) { guard let s = NSData(contentsOfFile: p), let r = CGImageSourceCreateWithData(s, nil), let i = CGImageSourceCreateImageAtIndex(r, 0, nil) else { return nil }
        w = i.width; h = i.height; k = w > 940 ? 2 : (w == 900 || w == 460 ? 1 : 2); d = [UInt8](repeating: 0, count: w*h*4)
        let ww = w, hh = h
        d.withUnsafeMutableBytes { b in let c = CGContext(data: b.baseAddress, width: ww, height: hh, bitsPerComponent: 8, bytesPerRow: ww*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; c.interpolationQuality = .none; c.draw(i, in: CGRect(x: 0, y: 0, width: ww, height: hh)) } }
    @inline(__always) func p(_ x: Int, _ y: Int) -> (Int, Int, Int, Int) { let o = (y*w+x)*4; return (Int(d[o]), Int(d[o+1]), Int(d[o+2]), Int(d[o+3])) } }
var cache: [String: Im] = [:]; var order: [String] = []
func im(_ p: String) -> Im? { if let i = cache[p] { return i }; guard let i = Im(p) else { return nil }; cache[p] = i; order.append(p); if order.count > 6 { cache[order.removeFirst()] = nil }; return i }
func hex(_ c: (Int, Int, Int)) -> String { String(format: "#%02X%02X%02X", c.0, c.1, c.2) }
func f(_ x: Double) -> String { String(format: "%.1f", x) }
while let l = readLine() {
    let a = l.components(separatedBy: "\t")
    switch a[0] {
    case "ink":
        guard let i = im(a[1]) else { print("-"); continue }; let k = Double(i.k); let n = a[2...5].map { Double($0)! }
        let x0 = max(0, Int((n[0]*k).rounded(.down))), y0 = max(0, Int((n[1]*k).rounded(.down))), x1 = min(i.w, Int(((n[0]+n[2])*k).rounded(.up))), y1 = min(i.h, Int(((n[1]+n[3])*k).rounded(.up)))
        if x1 <= x0 || y1 <= y0 { print("-"); continue }
        var c: [Int: Int] = [:]; for y in y0..<y1 { for x in x0..<x1 { let q = i.p(x, y); c[q.0<<16|q.1<<8|q.2, default: 0] += 1 } }
        let g = c.max { $0.value < $1.value }!.key, gr = (g>>16, g>>8&255, g&255); func ds(_ q: (Int, Int, Int, Int)) -> Int { abs(q.0-gr.0)+abs(q.1-gr.1)+abs(q.2-gr.2) }
        var m = 0; for y in y0..<y1 { for x in x0..<x1 { m = max(m, ds(i.p(x, y))) } }
        if m < 24 { print("ground \(hex(gr)) no ink"); continue }
        var bx = (Int.max, Int.max, -1, -1), cnt = 0, s = (0, 0, 0), sn = 0
        for y in y0..<y1 { for x in x0..<x1 { let q = i.p(x, y), e = ds(q); if e*100 >= m*35 { cnt += 1; bx = (min(bx.0, x), min(bx.1, y), max(bx.2, x), max(bx.3, y)) }; if e*100 >= m*93 { s = (s.0+q.0, s.1+q.1, s.2+q.2); sn += 1 } } }
        print("ground \(hex(gr)) ink \(hex((s.0/sn, s.1/sn, s.2/sn))) box \(f(Double(bx.0)/k)) \(f(Double(bx.1)/k)) \(f(Double(bx.2-bx.0+1)/k)) \(f(Double(bx.3-bx.1+1)/k)) share \(String(format: "%.3f", Double(cnt)/Double((x1-x0)*(y1-y0))))")
    case "diff":
        guard let A = im(a[1]), let B = im(a[2]) else { print("-"); continue }; let n = a[3...8].map { Double($0)! }; let k = min(A.k, B.k), sa = A.k/k, sb = B.k/k, W = Int(n[4]*Double(k)), H = Int(n[5]*Double(k))
        var bad = 0, all = 0, big = 0; var o = [UInt8](repeating: 255, count: W*H*4)
        for y in 0..<H { for x in 0..<W { let ax = (x+Int(n[0]*Double(k)))*sa, ay = (y+Int(n[1]*Double(k)))*sa, bx = (x+Int(n[2]*Double(k)))*sb, by = (y+Int(n[3]*Double(k)))*sb
            if ax >= A.w || ay >= A.h || bx >= B.w || by >= B.h || ax < 0 || ay < 0 || bx < 0 || by < 0 { continue }
            let p = A.p(ax, ay), q = B.p(bx, by); if p.3 < 250 || q.3 < 250 { continue }; all += 1; let e = max(abs(p.0-q.0), abs(p.1-q.1), abs(p.2-q.2)); if e > 8 { bad += 1 }; if e > 48 { big += 1 }
            let v = (y*W+x)*4, base = UInt8(200 + (p.0+p.1+p.2)/3*55/255); if e > 48 { o[v] = 220; o[v+1] = 0; o[v+2] = 0 } else if e > 8 { o[v] = 255; o[v+1] = 170; o[v+2] = 60 } else { o[v] = base; o[v+1] = base; o[v+2] = base } } }
        if a.count > 9 && a[9] != "-" { let c = o.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()! }; try? NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[9])) }
        print("\(bad) of \(all) \(String(format: "%.2f", 100*Double(bad)/Double(max(all, 1)))) strong \(String(format: "%.2f", 100*Double(big)/Double(max(all, 1))))")
    case "seg": // seg FILE x y w h gapx : the pieces of ink in a region, lines first, then pieces along a line
        guard let i = im(a[1]) else { print("-"); continue }; let k = Double(i.k); let n = a[2...5].map { Double($0)! }, gap = Int((a.count > 6 ? Double(a[6])! : 6)*k)
        let x0 = max(0, Int((n[0]*k).rounded())), y0 = max(0, Int((n[1]*k).rounded())), x1 = min(i.w, Int(((n[0]+n[2])*k).rounded())), y1 = min(i.h, Int(((n[1]+n[3])*k).rounded()))
        if x1 <= x0 || y1 <= y0 { print("-"); continue }
        var c: [Int: Int] = [:]; for y in y0..<y1 { for x in x0..<x1 { let q = i.p(x, y); c[q.0<<16|q.1<<8|q.2, default: 0] += 1 } }
        let g = c.max { $0.value < $1.value }!.key, gr = (g>>16, g>>8&255, g&255); func ds(_ q: (Int, Int, Int, Int)) -> Int { abs(q.0-gr.0)+abs(q.1-gr.1)+abs(q.2-gr.2) }
        func rows(_ a0: Int, _ a1: Int, _ g: Int, _ on: (Int) -> Bool) -> [(Int, Int)] { var o: [(Int, Int)] = []; var s = -1, l = -1; for v in a0..<a1 { if on(v) { if s < 0 { s = v } else if v-l > g { o.append((s, l+1)); s = v }; l = v } }; if s >= 0 { o.append((s, l+1)) }; return o }
        var o: [String] = ["ground \(hex(gr))"]
        for (r0, r1) in rows(y0, y1, 1, { y in (x0..<x1).contains { ds(i.p($0, y)) > 60 } }) { for (c0, c1) in rows(x0, x1, gap, { x in (r0..<r1).contains { ds(i.p(x, $0)) > 60 } }) {
            var t = Int.max, b = -1, m = 0; for y in r0..<r1 { for x in c0..<c1 { let e = ds(i.p(x, y)); m = max(m, e); if e > 60 { t = min(t, y); b = max(b, y) } } }
            var s = (0, 0, 0), sn = 0; for y in r0..<r1 { for x in c0..<c1 { let q = i.p(x, y); if ds(q)*100 >= m*93 { s = (s.0+q.0, s.1+q.1, s.2+q.2); sn += 1 } } }
            o.append("\(f(Double(c0)/k)) \(f(Double(t)/k)) \(f(Double(c1-c0)/k)) \(f(Double(b-t+1)/k)) \(hex((s.0/sn, s.1/sn, s.2/sn)))") } }
        print(o.joined(separator: " | "))
    case "at": if let i = im(a[1]) { let q = i.p(Int(Double(a[2])!*Double(i.k)), Int(Double(a[3])!*Double(i.k))); print("\(hex((q.0, q.1, q.2))) a \(q.3)") } else { print("-") }
    case "run": guard let i = im(a[1]) else { print("-"); continue }; let hz = a[2] == "h", k = i.k; var x = Int(Double(a[3])!*Double(k)), y = Int(Double(a[4])!*Double(k)); let len = Int(Double(a[5])!*Double(k)); var o = "", st = 0; var last = i.p(min(x, i.w-1), min(y, i.h-1))
        for t in 1...len { if hz { x += 1 } else { y += 1 }; if x >= i.w || y >= i.h || t == len { o += " \(f(Double(st)/Double(k)))-\(f(Double(t)/Double(k))) \(hex((last.0, last.1, last.2)))"; break }; let q = i.p(x, y); if abs(q.0-last.0)+abs(q.1-last.1)+abs(q.2-last.2) > 6 { o += " \(f(Double(st)/Double(k)))-\(f(Double(t)/Double(k))) \(hex((last.0, last.1, last.2)))"; st = t; last = q } }; print(o)
    default: print("?") }
}
