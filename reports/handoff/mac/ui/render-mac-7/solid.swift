// solid FOLDER...: rows 80, 150, 250 of each still: pixels that are neither the page beneath (green) nor the leaving page (red); and the colours met at 2% and at 3 pixels from the right edge.
import AppKit
for d in CommandLine.arguments.dropFirst() {
    var n = 0, bad = 0, cols: [String: Int] = [:]
    for f in try! FileManager.default.contentsOfDirectory(atPath: d).sorted() where f.hasSuffix(".png") {
        let b = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: d + "/" + f)))!; n += 1; var worst = 0
        for y in [80, 150, 250] { var c = 0
            for x in 0..<b.pixelsWide { var p = [0, 0, 0, 0]; b.getPixel(&p, atX: x, y: y)
                let g = p[1] > 185 && p[0] < 60, r = p[0] > 200 && p[1] < 60; if !g && !r { c += 1 }
                if x == b.pixelsWide / 50 || x == b.pixelsWide - 3 { cols["\(p[0]),\(p[1]),\(p[2])", default: 0] += 1 } }
            worst = max(worst, c) }
        if worst > 2 { bad += 1 } }
    print(d.split(separator: "/").last!, n, "stills; with over 2 mixed pixels in a row:", bad, cols) }
