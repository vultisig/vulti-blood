// Prints the window's tree (role, name, characters) before, during and after the sheet; then clicks Tab-free: focus by the interface, one letter.
import AppKit
let pid = pid_t(CommandLine.arguments[1])!, app = AXUIElementCreateApplication(pid)
func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, "AXChildren") as? [AXUIElement] ?? [] }
func name(_ e: AXUIElement) -> String { let t = get(e, "AXTitle") as? String ?? ""; return t.isEmpty ? get(e, "AXDescription") as? String ?? "" : t }
func dump(_ e: AXUIElement, _ d: Int) {
    let v = get(e, "AXValue") as? String
    let shown = v.flatMap { $0.utf16.count < 20 ? " \"\($0)\"" : nil } ?? ""; print(String(repeating: "  ", count: d) + (get(e, "AXRole") as? String ?? "?") + " \"\(name(e))\"" + (v.map { " value of \($0.utf16.count) units" } ?? "") + ((get(e, "AXNumberOfCharacters") as? Int).map { ", \($0) characters" } ?? "") + shown)
    if d < 10 { for c in kids(e) where !["AXCloseButton", "AXMinimizeButton", "AXFullScreenButton", "AXZoomButton"].contains(get(c, "AXSubrole") as? String ?? "") { dump(c, d + 1) } }
}
func tree(_ s: String) { print("-- \(s)"); for w in get(app, "AXWindows") as? [AXUIElement] ?? [] { dump(w, 0) } }
func find(_ e: AXUIElement, _ f: (AXUIElement) -> Bool) -> AXUIElement? { if f(e) { return e }; for c in kids(e) { if let x = find(c, f) { return x } }; return nil }
func press(_ n: String) { if let b = find(app, { get($0, "AXRole") as? String == "AXButton" && name($0) == n }) { print("press \(n): \(AXUIElementPerformAction(b, "AXPress" as CFString).rawValue)") } else { print("no button \(n)") } }
tree("start"); press("Open the sheet"); Thread.sleep(forTimeInterval: 1); tree("open")
press("Close the sheet"); Thread.sleep(forTimeInterval: 1.5); tree("closed")
if let a = find(app, { ["AXTextArea", "AXTextField"].contains(get($0, "AXRole") as? String ?? "") }) {
    AXUIElementSetAttributeValue(a, "AXFocused" as CFString, kCFBooleanTrue); Thread.sleep(forTimeInterval: 0.5)
    for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 7, keyDown: down)?.postToPid(pid) }
    Thread.sleep(forTimeInterval: 1); tree("after one letter"); for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 7, keyDown: down)?.postToPid(pid) }; Thread.sleep(forTimeInterval: 1); tree("after a second letter")
}
