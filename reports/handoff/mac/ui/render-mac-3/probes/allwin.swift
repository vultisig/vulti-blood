// allwin: every on-screen window's owner, layer, alpha and bounds, front to back (no titles).
import CoreGraphics
import Foundation
for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] {
    let r = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
    print(w[kCGWindowOwnerName as String] as? String ?? "?", "layer", w[kCGWindowLayer as String]!, "alpha", w[kCGWindowAlpha as String]!, r)
}
