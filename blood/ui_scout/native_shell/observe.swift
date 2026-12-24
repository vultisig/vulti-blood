// observe PID: what another process can see of that one: its windows, and
// its accessibility tree as VoiceOver would walk it. Never prompts.
import AppKit
let pid = pid_t(CommandLine.arguments[1])!
for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] where w[kCGWindowOwnerPID as String] as? pid_t == pid {
    print("window", w[kCGWindowNumber as String]!, w[kCGWindowName as String] ?? "(name hidden)")
}
guard AXIsProcessTrusted() else { print("accessibility: not trusted, tree unknown"); exit(0) }
func get(_ e: AXUIElement, _ a: String) -> Any? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
var rows = 0
func walk(_ e: AXUIElement, _ depth: Int) {
    let role = get(e, kAXRoleAttribute) as? String ?? "?"
    if role == "AXRow" { rows += 1; if rows > 2 { return } }
    let words = [kAXSubroleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute].compactMap { get(e, $0) as? String }.filter { !$0.isEmpty }
    let secure = get(e, kAXSubroleAttribute) as? String == "AXSecureTextField"
    let value = secure ? "(value not printed)" : (get(e, kAXValueAttribute) as? String ?? "")
    print(String(repeating: "  ", count: depth) + role, words, value)
    if depth < 6 { for c in get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] where (get(c, kAXRoleAttribute) as? String) != "AXMenuBar" || depth == 0 { walk(c, depth + 1) } }
}
let app = AXUIElementCreateApplication(pid)
for w in get(app, kAXWindowsAttribute) as? [AXUIElement] ?? [] { walk(w, 0) }
print("rows in the tree:", rows)
