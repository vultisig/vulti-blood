import AppKit
_ = NSApplication.shared
func f(_ n: String, _ x: NSFont) { print("font \(n)\t\(x.pointSize) pt\t\(x.fontName)\tline \(NSLayoutManager().defaultLineHeight(for: x))") }
f("system", .systemFont(ofSize: NSFont.systemFontSize)); f("small system", .systemFont(ofSize: NSFont.smallSystemFontSize)); f("label", .labelFont(ofSize: NSFont.labelFontSize))
print("control sizes: regular \(NSFont.systemFontSize(for: .regular)) small \(NSFont.systemFontSize(for: .small)) mini \(NSFont.systemFontSize(for: .mini)) large \(NSFont.systemFontSize(for: .large))")
for (n, s) in [("largeTitle", NSFont.TextStyle.largeTitle), ("title1", .title1), ("title2", .title2), ("title3", .title3), ("headline", .headline), ("body", .body), ("callout", .callout), ("subheadline", .subheadline), ("footnote", .footnote), ("caption1", .caption1), ("caption2", .caption2)] { f(n, .preferredFont(forTextStyle: s)) }
let w = NSWorkspace.shared
print("reduce motion \(w.accessibilityDisplayShouldReduceMotion), reduce transparency \(w.accessibilityDisplayShouldReduceTransparency), increase contrast \(w.accessibilityDisplayShouldIncreaseContrast), differentiate without colour \(w.accessibilityDisplayShouldDifferentiateWithoutColor), invert \(w.accessibilityDisplayShouldInvertColors), VoiceOver \(w.isVoiceOverEnabled), switch control \(w.isSwitchControlEnabled)")
print("full keyboard access \(NSApp.isFullKeyboardAccessEnabled), scroller style \(NSScroller.preferredScrollerStyle == .overlay ? "overlay" : "legacy")")
for a in [NSAppearance.Name.aqua, .darkAqua] { NSAppearance(named: a)!.performAsCurrentDrawingAppearance {
  func h(_ c: NSColor) -> String { let r = c.usingColorSpace(.sRGB)!; return String(format: "#%02X%02X%02X a%.2f", Int(r.redComponent*255+0.5), Int(r.greenComponent*255+0.5), Int(r.blueComponent*255+0.5), r.alphaComponent) }
  print("\(a.rawValue): controlAccent \(h(.controlAccentColor)) selectedContentBackground \(h(.selectedContentBackgroundColor)) selectedTextBackground \(h(.selectedTextBackgroundColor)) keyboardFocusIndicator \(h(.keyboardFocusIndicatorColor)) separator \(h(.separatorColor)) windowBackground \(h(.windowBackgroundColor))") } }
for s in NSScreen.screens { print("screen \(s.frame) visible \(s.visibleFrame) scale \(s.backingScaleFactor) \(s.colorSpace?.localizedName ?? "?")") }
print("effective appearance of a plain program \(NSApp.effectiveAppearance.name.rawValue)")
