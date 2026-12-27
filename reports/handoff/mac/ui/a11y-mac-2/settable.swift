// Is AXSelectedTextRange settable on the text elements of a window? settable <pid> [set]
// With "set" it also asks for the range (1, 2) and reads back what the element then says.
import AppKit
let app = AXUIElementCreateApplication(pid_t(CommandLine.arguments[1])!), set = CommandLine.arguments.contains("set")
func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
func range(_ e: AXUIElement) -> String {
    guard let v = get(e, "AXSelectedTextRange") else { return "none" }
    var r = CFRange(); AXValueGetValue(v as! AXValue, .cfRange, &r); return "\(r.location)+\(r.length)"
}
func walk(_ e: AXUIElement, _ depth: Int = 0) {
    let role = get(e, "AXRole") as? String ?? ""
    if role == "AXTextField" || role == "AXTextArea" {
        let name = (get(e, "AXDescription") as? String).flatMap { $0.isEmpty ? nil : $0 } ?? get(e, "AXTitle") as? String ?? ""
        print("\(role) \(get(e, "AXSubrole") as? String ?? "-") \"\(name)\", \(get(e, "AXNumberOfCharacters") as? Int ?? -1) characters")
        var names: CFArray?; AXUIElementCopyAttributeNames(e, &names)
        let has = names as? [String] ?? []
        for a in ["AXSelectedTextRange", "AXSelectedText", "AXValue", "AXFocused"] {
            var s: DarwinBoolean = false
            let err = AXUIElementIsAttributeSettable(e, a as CFString, &s)
            print("  \(a): listed \(has.contains(a) ? "yes" : "no"), settable \(s.boolValue ? "yes" : "no") (error \(err.rawValue))")
        }
        print("  the range now: \(range(e))")
        if set {
            AXUIElementSetAttributeValue(e, "AXFocused" as CFString, kCFBooleanTrue); usleep(400_000)
            var r = CFRange(location: 1, length: 2)
            let err = AXUIElementSetAttributeValue(e, "AXSelectedTextRange" as CFString, AXValueCreate(.cfRange, &r)!); usleep(400_000)
            print("  focused, then set to 1+2: error \(err.rawValue), then the range is \(range(e))")
        }
    }
    if depth < 12, role != "AXList", role != "AXMenuBar" { for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { walk(c, depth + 1) } }
}
walk(app)
