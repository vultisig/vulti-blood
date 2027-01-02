// ax windows PID | trust | tree PID | press PID NAME [NTH] | type PID FIELD TEXT | wait PID SECONDS TEXT...      the app's window by the interface VoiceOver uses; `wait` ends at the first of the texts.
import AppKit
import ApplicationServices
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
if a.count < 2 { exit(2) }
if a[1] == "trust" { print("accessibility: \(AXIsProcessTrusted()), screen: \(CGPreflightScreenCaptureAccess())"); exit(0) }
let pid = pid_t(a[2])!
if a[1] == "windows" {
    for w in CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? [] where (w[kCGWindowOwnerPID as String] as? Int32) == pid {
        print("window \(w[kCGWindowNumber as String] ?? 0) layer \(w[kCGWindowLayer as String] ?? 0) onscreen \(w[kCGWindowIsOnscreen as String] ?? 0) \(w[kCGWindowBounds as String] ?? "")".replacingOccurrences(of: "\n", with: " "))
    }
    exit(0)
}
let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 10)
func get(_ e: AXUIElement, _ n: String) -> AnyObject? { var v: AnyObject?; return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil }
func text(_ e: AXUIElement, _ n: String) -> String { get(e, n) as? String ?? "" }
func name(_ e: AXUIElement) -> String { let t = text(e, kAXTitleAttribute); return t.isEmpty ? text(e, kAXDescriptionAttribute) : t }
func all() -> [(Int, AXUIElement)] {
    var out: [(Int, AXUIElement)] = []
    func walk(_ e: AXUIElement, _ d: Int) { if d > 40 || out.count > 3000 { return }; for k in get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { out.append((d, k)); walk(k, d + 1) } }
    for w in get(app, kAXWindowsAttribute) as? [AXUIElement] ?? [] { out.append((0, w)); walk(w, 1) }
    return out
}
func said(_ e: AXUIElement) -> String { [name(e), text(e, kAXValueAttribute)].filter { !$0.isEmpty }.joined(separator: " = ") }
switch a[1] {
case "tree": for (d, e) in all() { print(String(repeating: "  ", count: d) + text(e, kAXRoleAttribute) + " " + said(e) + (get(e, kAXEnabledAttribute) as? Bool == false ? " (off)" : "")) }
case "wait":
    let end = Date().addingTimeInterval(Double(a[3])!), from = Date()
    while Date() < end {
        for (_, e) in all() { for t in a[4...] where said(e).contains(t) { print("after \(Int(Date().timeIntervalSince(from) * 1000)) ms: \(t)"); exit(0) } }
        if kill(pid, 0) != 0 { print("the app has ended"); exit(3) }
        Thread.sleep(forTimeInterval: 0.1)
    }
    print("not in \(a[3]) s: \(a[4...].joined(separator: " | "))"); exit(1)
case "press":
    let hits = all().map { $0.1 }.filter { name($0) == a[3] && text($0, kAXRoleAttribute) != kAXStaticTextRole }, n = a.count > 4 ? Int(a[4])! : 0
    guard hits.count > n else { print("no \(a[3]) to press (\(hits.count))"); exit(1) }
    let r = AXUIElementPerformAction(hits[n], kAXPressAction as CFString); print("press \(a[3]): \(r == .success ? "done" : "error \(r.rawValue)")"); exit(r == .success ? 0 : 1)
case "type":
    guard let f = all().map({ $0.1 }).first(where: { name($0) == a[3] && [kAXTextFieldRole, kAXTextAreaRole].contains(text($0, kAXRoleAttribute)) }) else { print("no field \(a[3])"); exit(1) }
    NSRunningApplication(processIdentifier: pid)?.activate(); AXUIElementSetAttributeValue(f, kAXFocusedAttribute as CFString, kCFBooleanTrue); Thread.sleep(forTimeInterval: 0.3)
    for c in a[4].utf16 { for down in [true, false] { let k = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)!; var u = c; k.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u); k.postToPid(pid) }; Thread.sleep(forTimeInterval: 0.03) }
    print("typed into \(a[3])")
default: exit(2)
}
