// Asks the window of notes.window what a screen reader asks: notes_ax <pid>. Changes nothing but the text it types into.
import AppKit

let app = AXUIElementCreateApplication(pid_t(CommandLine.arguments[1])!)
var bad = 0
func say(_ ok: Bool, _ what: String) { print(ok ? "PASS" : "FAIL", what); if !ok { bad += 1 } }
func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
func ask(_ e: AXUIElement, _ a: String, _ p: CFTypeRef) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyParameterizedAttributeValue(e, a as CFString, p, &v) == .success ? v : nil }
func find(_ e: AXUIElement, _ role: String) -> AXUIElement? {
    if get(e, "AXRole") as? String == role { return e }
    for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { if let x = find(c, role) { return x } }
    return nil
}
func range(_ at: Int, _ n: Int) -> AXValue { var r = CFRange(location: at, length: n); return AXValueCreate(.cfRange, &r)! }
func cf(_ v: CFTypeRef?) -> CFRange { var r = CFRange(location: -1, length: 0); if let v { AXValueGetValue(v as! AXValue, .cfRange, &r) }; return r }
func rect(_ v: CFTypeRef?) -> CGRect { var r = CGRect.null; if let v { AXValueGetValue(v as! AXValue, .cgRect, &r) }; return r }

guard let area = find(app, "AXTextArea") else { print("FAIL no AXTextArea"); exit(1) }
let text = get(area, "AXValue") as? String ?? ""
let ns = text as NSString
say(text.hasPrefix("# A heading\n") && text.contains("- [x] ticked"), "the value is the note with its marks: \(ns.length) units")
say(get(area, "AXNumberOfCharacters") as? Int == ns.length, "its length")
var line = 0, at = 0
while true {
    let r = cf(ask(area, "AXRangeForLine", line as CFNumber))
    if r.location < 0 || r.location > ns.length || line > 5000 { break }
    if r.location != at || ask(area, "AXLineForIndex", r.location as CFNumber) as? Int != line { say(false, "line \(line) begins at \(r.location), not \(at)"); break }
    let s = ask(area, "AXStringForRange", range(r.location, r.length)) as? String
    if s != ns.substring(with: NSRange(location: r.location, length: r.length)) { say(false, "the text of line \(line)"); break }
    let b = rect(ask(area, "AXBoundsForRange", range(r.location, max(r.length - 1, 0))))
    print("  line \(line): \(r.location)+\(r.length) at \(Int(b.minX)),\(Int(b.minY)) \(Int(b.width))x\(Int(b.height)) \(s?.trimmingCharacters(in: .newlines) ?? "")")
    at += r.length; line += 1
}
say(at == ns.length && line > 20, "\(line) lines, without gaps")
let word = ns.range(of: "slanted"), b = rect(ask(area, "AXBoundsForRange", range(word.location, word.length)))
let frame = CGRect(origin: { var p = CGPoint.zero; if let v = get(area, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }; return p }(), size: { var s = CGSize.zero; if let v = get(area, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }; return s }())
say(frame.contains(b) && b.width > 30 && b.height > 10 && b.height < 30, "a word has its place: \(b) in \(frame)")
var p = CGPoint(x: b.minX + 3, y: b.midY)
let hit = cf(ask(area, "AXRangeForPosition", AXValueCreate(.cgPoint, &p)!))
say(hit.location == word.location, "and the place has the word: \(hit.location), \(word.location)")
print(bad == 0 ? "all passed" : "\(bad) failed"); exit(bad == 0 ? 0 : 1)
