// sum : on stdin FILE x y w h (points at 2x, tabs): ground, the sum over the box of how far each pixel is from the ground (three channels, over 3), and the row of ink's top and bottom; "lines": tops of the rows of ink
import AppKit
setvbuf(stdout, nil, _IOLBF, 0)
var c: (String, Int, Int, [UInt8])? = nil
func im(_ p: String) -> (String, Int, Int, [UInt8])? { if c?.0 == p { return c }; guard let s = NSData(contentsOfFile: p), let r = CGImageSourceCreateWithData(s, nil), let i = CGImageSourceCreateImageAtIndex(r, 0, nil) else { return nil }
  var d = [UInt8](repeating: 0, count: i.width*i.height*4); d.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)) }; c = (p, i.width, i.height, d); return c }
while let l = readLine() { let a = l.components(separatedBy: "\t"); guard let i = im(a[0]) else { print("-"); continue }; let n = a[1...4].map { Int((Double($0)!*2).rounded()) }
  let x0 = max(0, n[0]), y0 = max(0, n[1]), x1 = min(i.1, n[0]+n[2]), y1 = min(i.2, n[1]+n[3]); if x1 <= x0 || y1 <= y0 { print("-"); continue }
  func q(_ x: Int, _ y: Int) -> (Int, Int, Int) { let o = (y*i.1+x)*4; return (Int(i.3[o]), Int(i.3[o+1]), Int(i.3[o+2])) }
  var h: [Int: Int] = [:]; for y in y0..<y1 { for x in x0..<x1 { let p = q(x, y); h[p.0<<16|p.1<<8|p.2, default: 0] += 1 } }; let g = h.max { $0.value < $1.value }!.key, gr = (g>>16, g>>8&255, g&255)
  var s = 0, most = 0; var rows: [Int] = []; for y in y0..<y1 { var m = 0; for x in x0..<x1 { let p = q(x, y); let d = (abs(p.0-gr.0), abs(p.1-gr.1), abs(p.2-gr.2)), e = max(d.0, d.1, d.2); if e > 3 { s += d.0+d.1+d.2 }; m = max(m, e) }; rows.append(m); most = max(most, m) }
  var tops: [String] = []; var on = false; for (k, m) in rows.enumerated() { let now = m*3 > most; if now && !on { tops.append(String(format: "%.1f", Double(y0+k)/2)) }; on = now }
  print(String(format: "#%06X %.1f %d", g, Double(s)/3/255, most), tops.joined(separator: ",")) }
