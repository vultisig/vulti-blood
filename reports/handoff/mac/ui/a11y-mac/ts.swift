import AppKit
import SwiftUI
print("NSFont body:", NSFont.preferredFont(forTextStyle: .body).pointSize, " title1:", NSFont.preferredFont(forTextStyle: .title1).pointSize, " systemFontSize:", NSFont.systemFontSize)
let d = UserDefaults(suiteName: "com.apple.universalaccess")
print("com.apple.universalaccess FontSizeCategory:", d?.object(forKey: "FontSizeCategory") ?? "not there")
struct V: View { @Environment(\.dynamicTypeSize) var s; var body: some View { let _ = print("SwiftUI dynamicTypeSize:", s); Text("x") } }
let h = NSHostingView(rootView: V()); h.layoutSubtreeIfNeeded(); _ = h.fittingSize
