// The same words by SwiftUI, on the same grounds, in a window that is not brought to the front's program.
import SwiftUI
let dark = ProcessInfo.processInfo.environment["VULTI_DARK"] != nil
func rgb(_ c: Int) -> Color { Color(.sRGB, red: Double(c >> 16) / 255, green: Double(c >> 8 & 255) / 255, blue: Double(c & 255) / 255) }
let words = ["Password", "Settings", "Unlock", "Emergency", "fernmail", "oakshop 42"], weights: [Font.Weight] = [.regular, .medium, .semibold, .bold]
struct Line: View { var pt: CGFloat, w: Font.Weight, c: AnyShapeStyle
  var body: some View { HStack(spacing: 0) { ForEach(words, id: \.self) { t in HStack(spacing: 0) { Text(t).font(.system(size: pt, weight: w)).foregroundStyle(c); Spacer(minLength: 0) }.frame(width: 140, height: 24) } }.frame(height: 30) } }
struct Page: View { var body: some View { VStack(alignment: .leading, spacing: 0) {
  ForEach([11, 13, 17] as [CGFloat], id: \.self) { p in ForEach(0..<4, id: \.self) { i in Line(pt: p, w: weights[i], c: AnyShapeStyle(.primary)) } }
  Line(pt: 13, w: .regular, c: AnyShapeStyle(rgb(dark ? 0xFF4A55 : 0xB3122A))); Line(pt: 13, w: .semibold, c: AnyShapeStyle(rgb(dark ? 0xFF4A55 : 0xB3122A)))
  Text("Hx one two three four five six seven eight nine ten eleven Hx one two three four five six seven eight nine ten eleven Hx one two three four five six seven eight nine ten").font(.system(size: 13)).fixedSize(horizontal: false, vertical: true).frame(width: 260, alignment: .leading)
  Spacer(minLength: 0) }.padding(.top, 40).padding(.leading, 20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(rgb(dark ? 0x190F10 : 0xF7EEEF)).ignoresSafeArea() } }
let app = NSApplication.shared; app.setActivationPolicy(.accessory); app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
let w = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 900, height: 652), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
w.titlebarAppearsTransparent = true; w.title = "Text"; w.contentView = NSHostingView(rootView: Page()); w.orderFrontRegardless(); app.run()
