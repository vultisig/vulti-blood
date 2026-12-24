// ax PID STEP...: looks at one program through accessibility, as VoiceOver
// would, and works its controls. Sends no mouse or keyboard events.
//   tree  menubar  extras  shot:FILE  focus:ROLE  set:ROLE=TEXT  press:TITLE
// ROLE is a subrole or role (AXSecureTextField), the first in the main window.
import AppKit
import ApplicationServices

let args = CommandLine.arguments
guard args.count > 2, let pid = pid_t(args[1]), AXIsProcessTrusted() else { print("no pid, or no Accessibility trust"); exit(2) }
let app = AXUIElementCreateApplication(pid)
func get(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
func text(_ e: AXUIElement, _ a: String) -> String { get(e, a) as? String ?? "" }
func find(_ e: AXUIElement, _ ok: (AXUIElement) -> Bool) -> AXUIElement? {
    if ok(e) { return e }
    for k in kids(e) { if let f = find(k, ok) { return f } }
    return nil
}
func place(_ e: AXUIElement) -> String {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = get(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = get(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return "(\(Int(p.x)),\(Int(p.y)) \(Int(s.width))x\(Int(s.height)))"
}
func show(_ e: AXUIElement, _ depth: Int) {
    let role = text(e, kAXRoleAttribute), sub = text(e, kAXSubroleAttribute)
    let words = [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute].map { text(e, $0) }.filter { !$0.isEmpty }
    let value = sub == "AXSecureTextField" ? "value of \(text(e, kAXValueAttribute).count) characters" : text(e, kAXValueAttribute)
    let focus = get(e, kAXFocusedAttribute) as? Bool == true ? " FOCUSED" : ""
    print(String(repeating: "  ", count: depth) + role, sub, words, value, place(e) + focus)
    for k in kids(e) { show(k, depth + 1) }
}
let wins = get(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
let main = wins.first { text($0, kAXTitleAttribute) == "Native in Blood" } ?? wins.first
for step in args.dropFirst(2) {
    let a = step.split(separator: ":", maxSplits: 1).map(String.init), arg = a.count > 1 ? a[1] : ""
    switch a[0] {
    case "tree": for w in wins { show(w, 0) }
    case "menubar": if let m = get(app, kAXMenuBarAttribute) { show(m as! AXUIElement, 0) }
    case "extras": if let m = get(app, "AXExtrasMenuBar") { show(m as! AXUIElement, 0) } else { print("no status item") }
    case "shot":
        guard CGPreflightScreenCaptureAccess() else { print("no screen recording permission: skipped"); break }
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        for w in all where w[kCGWindowOwnerPID as String] as? pid_t == pid && w[kCGWindowLayer as String] as? Int == 0 {
            guard let b = w[kCGWindowBounds as String] as? [String: Any], (b["Height"] as? Double ?? 0) > 300 else { continue }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-x", "-o", "-l\(w[kCGWindowNumber as String]!)", arg]
            try! p.run(); p.waitUntilExit()
            print("shot \(arg)")
        }
    case "focus", "set":
        let b = arg.split(separator: "=", maxSplits: 1).map(String.init)
        guard let main, let e = find(main, { text($0, kAXSubroleAttribute) == b[0] || text($0, kAXRoleAttribute) == b[0] }) else { print("\(b[0]): not found"); break }
        let r = a[0] == "focus" ? AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, true as CFTypeRef)
            : AXUIElementSetAttributeValue(e, kAXValueAttribute as CFString, b[1] as CFTypeRef)
        print("\(a[0]) \(b[0]): \(r == .success ? "ok" : "error \(r.rawValue)")")
    case "press":
        let roots = wins + [get(app, kAXMenuBarAttribute), get(app, "AXExtrasMenuBar")].compactMap { $0 as! AXUIElement? }
        guard let e = roots.lazy.compactMap({ find($0) { text($0, kAXTitleAttribute) == arg || text($0, kAXDescriptionAttribute) == arg } }).first else { print("press \(arg): not found"); break }
        let r = AXUIElementPerformAction(e, kAXPressAction as CFString)
        print("press \(arg): \(r == .success ? "ok" : "error \(r.rawValue)")")
    default: print("unknown step \(step)")
    }
}
