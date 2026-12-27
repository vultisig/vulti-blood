// win <pid>: on-screen windows, front to back, and how much of pid's window those above cover.
import CoreGraphics
import Foundation
let pid = Int(CommandLine.arguments[1])!
var above: [(String, CGRect, Int, Double)] = []
for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] {
    let r = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
    let own = w[kCGWindowOwnerPID as String] as! Int, layer = w[kCGWindowLayer as String] as! Int
    let name = w[kCGWindowOwnerName as String] as? String ?? "?"
    if own == pid && layer == 0 {
        print("mine", w[kCGWindowNumber as String]!, r, "layer", layer)
        for a in above { let i = a.1.intersection(r); if !i.isNull && i.width * i.height > 0 && a.3 > 0 { print("  above:", a.0, "layer", a.2, "alpha", a.3, a.1, "covers", Int(100 * i.width * i.height / (r.width * r.height)), "%") } }
        break
    }
    above.append((name, r, layer, w[kCGWindowAlpha as String] as? Double ?? 1))
}
