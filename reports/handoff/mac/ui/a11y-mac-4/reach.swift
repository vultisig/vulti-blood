// reach PID PIPE < steps : reads ONE program by the accessibility tree and posts keys to that pid alone. One step a line, words split by tabs.
import AppKit
setvbuf(stdout, nil, _IONBF, 0)
let pid = pid_t(CommandLine.arguments[1])!, app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 5)
func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
func s(_ e: AXUIElement, _ a: String) -> String { get(e, a) as? String ?? "" }
func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, "AXChildren") as? [AXUIElement] ?? [] }
func name(_ e: AXUIElement) -> String { for a in ["AXTitle", "AXDescription", "AXPlaceholderValue"] { let t = s(e, a); if !t.isEmpty { return t } }; return "" }
func line(_ e: AXUIElement) -> String {
    let role = s(e, "AXRole"), sub = s(e, "AXSubrole"); var t = role + (sub.isEmpty ? "" : "/" + sub) + " \"\(name(e))\""
    if role == "AXTextField" || role == "AXTextArea" { t += ", \(get(e, "AXNumberOfCharacters") as? Int ?? -1) characters"; if sub != "AXSecureTextField" { t += " \"\((get(e, "AXValue") as? String ?? "").prefix(40))\"" } }
    if get(e, "AXFocused") as? Bool == true { t += "  <- focused" }
    return t
}
func walk(_ e: AXUIElement, _ d: Int, _ f: (AXUIElement, Int) -> Bool) -> Bool { if d > 40 || f(e, d) { return true }; for c in kids(e) { if walk(c, d + 1, f) { return true } }; return false }
func windows() -> [AXUIElement] { get(app, "AXWindows") as? [AXUIElement] ?? [] }
func find(_ n: String, _ role: String?) -> AXUIElement? { var hit: AXUIElement?; for w in windows() { if walk(w, 0, { e, _ in if (role == nil || s(e, "AXRole") == role) && name(e).hasPrefix(n) { hit = e; return true }; return false }) { break } }; return hit }
func focus() -> String {
    let r = get(app, "AXFocusedUIElement").map { line($0 as! AXUIElement) } ?? "none"; var all: [String] = []
    for w in windows() { _ = walk(w, 0) { e, d in if d > 0, get(e, "AXFocused") as? Bool == true { all.append(line(e)) }; return false } }
    return "AXFocusedUIElement: \(r)\n      elements that say focused: \(all.isEmpty ? "none" : all.joined(separator: "; "))"
}
func post(_ k: CGKeyCode, _ down: Bool, _ f: CGEventFlags = [], _ again: Bool = false, _ u: [UniChar]? = nil) {
    let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: down)!; e.flags = f; if again { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
    if let u { e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }; e.postToPid(pid)
}
func flags(_ t: String) -> CGEventFlags { var f: CGEventFlags = []; if t.contains("c") { f.insert(.maskCommand) }; if t.contains("s") { f.insert(.maskShift) }; if t.contains("o") { f.insert(.maskAlternate) }; return f }
func nap(_ x: Double) { Thread.sleep(forTimeInterval: x) }
func has(_ n: String) -> Bool { find(n, nil) != nil }
while let l = readLine() {
    if l.isEmpty { continue }
    let a = l.components(separatedBy: "\t")
    switch a[0] {
    case "say": print("== \(a[1])"); var q = 0; while windows().isEmpty && q < 1200 { nap(0.25); q += 1 }; if q > 0 { print("   (the window was not on this screen: waited \(q / 4) s)") }
    case "wait": nap(Double(a[1])!)
    case "until": var i = 0; while !has(a[1]) && i < 100 { nap(0.1); i += 1 }; print("   \(a[1]): \(has(a[1]) ? "there" : "NOT THERE after 10 s")")
    case "tree": for w in windows() { _ = walk(w, 0) { e, d in print(String(repeating: "  ", count: d) + line(e)); return false } }
    case "focus": print("   " + focus())
    case "has": print("   \"\(a[1])\": \(has(a[1]) ? "there" : "not there")")
    case "setfocus": if let e = find(a[1], a.count > 2 ? a[2] : nil) { print("   focus \(a[1]): \(AXUIElementSetAttributeValue(e, "AXFocused" as CFString, kCFBooleanTrue).rawValue)") } else { print("   NOT FOUND \(a[1])") }
    case "press": if let e = find(a[1], a.count > 2 ? a[2] : "AXButton") { print("   press \(line(e)): \(AXUIElementPerformAction(e, "AXPress" as CFString).rawValue)") } else { print("   NOT FOUND \(a[1])") }
    case "key": let f = a.count > 2 ? flags(a[2]) : []; post(CGKeyCode(a[1])!, true, f); nap(0.03); post(CGKeyCode(a[1])!, false, f)
    case "type": for u in a[1].utf16 { post(0, true, [], false, [u]); nap(0.012); post(0, false, [], false, [u]); nap(0.012) }
    case "hold": // hold KEY REPEATS MARK : by keykit.dylib in the program; says each time that MARK comes or goes (looked at all the while)
        let k = CGKeyCode(a[1])!, n = Int(a[2])!, mark = a[3], t0 = Date(); var on = has(mark), done = false, seen: [String] = [], looks = 0, comes = 0
        let g = DispatchSemaphore(value: 0), end = DispatchSemaphore(value: 0)
        Thread.detachNewThread { while !done { let x = has(mark); looks += 1; if x != on { on = x; if x { comes += 1 }; seen.append(String(format: "%.2f s %@", Date().timeIntervalSince(t0), x ? "open" : "gone")) }; if looks == 1 { g.signal() }; usleep(2000) }; end.signal() }
        g.wait(); let begun = Date().timeIntervalSince(t0); let pipe = CommandLine.arguments[2], lines = { (try? String(contentsOfFile: pipe + ".out", encoding: .utf8))?.split(separator: "\n") ?? [] }, had = lines().count
        let h = FileHandle(forWritingAtPath: pipe)!; h.write("hold \(k) \(n)\n".data(using: .utf8)!); h.closeFile(); var w = 0; while lines().count == had && w < 200 { nap(0.1); w += 1 }
        let up = Date().timeIntervalSince(t0); nap(1.0); done = true; end.wait(); print("   \(lines().last ?? "nothing said")")
        print("   held \(String(format: "%.2f to %.2f s", begun, up)), 1 press and \(n) repeats: \"\(mark)\" came \(comes) times [\(seen.joined(separator: ", "))]\(windows().isEmpty ? " WINDOW GONE FROM THE SCREEN, DOES NOT COUNT" : ""), at the end \(on ? "open" : "not open"); \(looks) looks")
    default: print("   unknown \(a[0])")
    }
}
