// Works the window of desk/desk.blood from outside, through the interface VoiceOver uses, and says
// yes or no line by line. Never compiled or run where it was written (Linux).
//   ax PID tree    the tree, one element a line, as desk/expected.txt has it
//   ax PID check   asks for every action and reads what came of it
//   ax PID keys    Tab through the window: sends key presses to the program, which must be in front
//   ax PID ime ID  types with input source ID, which must be switched on already, and switches back
import AppKit
import ApplicationServices
import Carbon

let args = CommandLine.arguments
guard args.count > 2, let pid = pid_t(args[1]) else { print("ax PID tree|check|keys|ime ID"); exit(2) }
guard AXIsProcessTrusted() else { print("no Accessibility trust for this terminal: System Settings, Privacy & Security, Accessibility"); exit(2) }
let app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 10)

func get(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func text(_ e: AXUIElement, _ a: String) -> String { get(e, a) as? String ?? "" }
func list(_ e: AXUIElement, _ a: String) -> [AXUIElement] { get(e, a) as? [AXUIElement] ?? [] }
func actions(_ e: AXUIElement) -> [String] {
    var v: CFArray?
    return AXUIElementCopyActionNames(e, &v) == .success ? (v as? [String] ?? []) : []
}
func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = get(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = get(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return CGRect(origin: p, size: s)
}
func number(_ v: AnyObject?) -> String? {
    guard let n = v as? NSNumber else { return nil }
    return n.doubleValue == n.doubleValue.rounded() ? String(n.intValue) : "\(n.doubleValue)"
}
/// The line that pkg/ui/mac/a11y_map.h prints for the same element.
func line(_ e: AXUIElement) -> String {
    let role = text(e, kAXRoleAttribute), sub = text(e, kAXSubroleAttribute)
    var s = role + (sub.isEmpty || sub == "AXUnknown" ? "" : "/" + sub)
    if !text(e, kAXTitleAttribute).isEmpty { s += " title=\"\(text(e, kAXTitleAttribute))\"" }
    if !text(e, kAXDescriptionAttribute).isEmpty { s += " label=\"\(text(e, kAXDescriptionAttribute))\"" }
    let v = get(e, kAXValueAttribute)
    if let t = v as? String { if !t.isEmpty { s += " value=\"\(t)\"" } } else if let n = number(v) { s += " value=\(n)" }
    if let a = number(get(e, kAXMinValueAttribute)), let b = number(get(e, kAXMaxValueAttribute)) { s += " min=\(a) max=\(b)" }
    if !text(e, kAXHelpAttribute).isEmpty { s += " help=\"\(text(e, kAXHelpAttribute))\"" }
    if !text(e, "AXIdentifier").isEmpty { s += " id=\"\(text(e, "AXIdentifier"))\"" }
    if role == kAXRowRole, let i = number(get(e, kAXIndexAttribute)) { s += " index=\(i)" }
    if get(e, kAXSelectedAttribute) as? Bool == true { s += " selected" }
    if get(e, kAXExpandedAttribute) as? Bool == true { s += " expanded" }
    if get(e, kAXEnabledAttribute) as? Bool == false { return s + " disabled" }
    for a in ["AXPress", "AXIncrement", "AXDecrement", "AXShowMenu"] where actions(e).contains(a) { s += " " + a }
    return s
}
let chrome = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
/// Every element of the window below the title bar, in order; of a list the first three rows.
func walk(_ e: AXUIElement, _ f: (AXUIElement) -> Void) {
    for (i, k) in list(e, kAXChildrenAttribute).enumerated() {
        if text(e, kAXRoleAttribute) == kAXListRole && i > 2 { break }
        if chrome.contains(text(k, kAXSubroleAttribute)) { continue }
        f(k)
        walk(k, f)
    }
}
guard let win = list(app, kAXWindowsAttribute).first else { print("no window"); exit(2) }
func find(_ role: String, _ name: String = "") -> AXUIElement? {
    var hit: AXUIElement?
    walk(win) { e in
        if hit == nil, text(e, kAXRoleAttribute) == role || text(e, kAXSubroleAttribute) == role,
           name.isEmpty || text(e, kAXTitleAttribute) == name || text(e, kAXDescriptionAttribute) == name { hit = e }
    }
    return hit
}
func said() -> String {
    Thread.sleep(forTimeInterval: 0.4)
    var texts: [String] = []
    walk(win) { e in if text(e, kAXRoleAttribute) == kAXStaticTextRole { texts.append(text(e, kAXValueAttribute)) } }
    return texts.first ?? ""
}
var wrong = 0
func must(_ what: String, _ ok: Bool, _ seen: String = "") {
    print("\(ok ? "yes" : "NO "): \(what)\(ok || seen.isEmpty ? "" : ", but: \(seen)")")
    if !ok { wrong += 1 }
}
func ask(_ e: AXUIElement?, _ action: String) -> Bool {
    guard let e else { return false }
    return AXUIElementPerformAction(e, action as CFString) == .success
}

switch args[2] {
case "tree":
    walk(win) { print(line($0)) }

case "check":
    let level = find("AXSlider", "Level")
    must("AXIncrement moves the slider", ask(level, "AXIncrement") && said() == "level 6", said())
    must("AXDecrement moves it back", ask(level, "AXDecrement") && said() == "level 5", said())
    must("AXPress on the link", ask(find("AXLink"), "AXPress") && said() == "link", said())
    must("AXPress on the second tab", ask(find("AXTabButton", "Files"), "AXPress") && said() == "tab 1", said())
    must("a heading says its level", number(find("AXHeading").flatMap { get($0, kAXValueAttribute) }) == "1")
    must("the slider offers no press", !(level.map(actions) ?? []).contains("AXPress"))

    let pass = find("AXSecureTextField")
    must("the secure field has a name", pass.map { text($0, kAXDescriptionAttribute) } == "Password")
    must("and no value, no length, no selected text", pass != nil && (get(pass!, kAXValueAttribute) as? String ?? "").isEmpty
        && (get(pass!, kAXNumberOfCharactersAttribute) as? Int ?? 0) == 0 && (get(pass!, kAXSelectedTextAttribute) as? String ?? "").isEmpty)
    var leaks = 0
    walk(win) { e in
        var names: CFArray?
        guard AXUIElementCopyAttributeNames(e, &names) == .success else { return }
        for a in names as? [String] ?? [] where String(describing: get(e, a)).contains("never-to-be-read") { leaks += 1 }
    }
    must("no attribute of any element holds the secret", leaks == 0, "\(leaks) do")

    guard let rows = find("AXList") else { must("there is a list", false); break }
    let began = Date()
    let all = list(rows, kAXRowsAttribute)
    must("the list has all 5,000 rows", all.count == 5000, "\(all.count)")
    must("its children are the rows as well", list(rows, kAXChildrenAttribute).count == 5000)
    print("     reading both took \(Int(Date().timeIntervalSince(began) * 1000)) ms")
    guard all.count == 5000 else { break }
    must("the first row opens its menu", ask(all[0], "AXShowMenu") && said() == "menu 0", said())
    let far = all[4000]
    must("row 4,001 has no name yet", text(far, kAXDescriptionAttribute).isEmpty, text(far, kAXDescriptionAttribute))
    must("it offers AXScrollToVisible", actions(far).contains("AXScrollToVisible"), actions(far).joined(separator: " "))
    must("AXScrollToVisible is taken", ask(far, "AXScrollToVisible"))
    Thread.sleep(forTimeInterval: 0.5)
    must("the same element is that row now", text(far, kAXDescriptionAttribute) == "Login 4000", text(far, kAXDescriptionAttribute))
    must("it is in the window", frame(win).contains(frame(far)), "\(frame(far))")
    must("AXPress on it", ask(far, "AXPress") && said() == "row 4000", said())
    var lost = 0
    for i in stride(from: 0, to: 5000, by: 250) {
        _ = ask(all[i], "AXScrollToVisible")
        Thread.sleep(forTimeInterval: 0.2)
        if text(all[i], kAXDescriptionAttribute) != "Login \(i)" { lost += 1 }
    }
    must("twenty rows from top to bottom, each reached", lost == 0, "\(lost) were not")
    _ = ask(all[0], "AXScrollToVisible")

    let last = find(kAXButtonRole, "Choice 4")
    must("a button below the edge of its box is scrolled into view", ask(last, "AXScrollToVisible"))
    Thread.sleep(forTimeInterval: 0.3)
    must("and pressed there", ask(last, "AXPress") && said() == "choice 4", said())

case "keys":
    let want = ["Name", "Password", "vulti.dev", "Remember", "Bonjour", "Passwords", "Files", "Level",
                "Choice 0", "Choice 1", "Choice 2", "Choice 3", "Choice 4"]
    var seen: [String] = []
    var outside = 0
    if let e = find(kAXTextFieldRole, "Name") { AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, kCFBooleanTrue) }
    for i in 0..<want.count {
        Thread.sleep(forTimeInterval: 0.3)
        if let f = get(app, kAXFocusedUIElementAttribute) {
            let e = f as! AXUIElement
            seen.append(text(e, kAXTitleAttribute).isEmpty ? text(e, kAXDescriptionAttribute) : text(e, kAXTitleAttribute))
            if let box = find("AXScrollArea"), i >= 8, !frame(box).insetBy(dx: -1, dy: -1).contains(frame(e)) { outside += 1 }
        }
        for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Tab), keyDown: down)?.postToPid(pid) }
    }
    must("Tab goes in order", seen == want, seen.joined(separator: ", "))
    must("what has the focus is in sight", outside == 0, "\(outside) were not")

case "ime":
    guard args.count > 3 else { print("which input source?"); exit(2) }
    let filter = [kTISPropertyInputSourceID as String: args[3]] as CFDictionary
    guard let source = (TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource])?.first else {
        print("\(args[3]) is not switched on: nothing was changed"); exit(2)
    }
    let before = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
    guard let field = find(kAXTextFieldRole, "Name") else { print("no field"); exit(2) }
    func type(_ keys: [Int]) {
        for k in keys {
            for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(k), keyDown: down)?.post(tap: .cghidEventTap) }
            Thread.sleep(forTimeInterval: 0.12)
        }
    }
    NSRunningApplication(processIdentifier: pid)?.activate()
    AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    Thread.sleep(forTimeInterval: 0.5)
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { print("the program is not in front: no key was sent"); exit(2) }
    TISSelectInputSource(source)
    Thread.sleep(forTimeInterval: 0.5)
    let korean = args[3].contains("Korean"), chinese = args[3].contains("SCIM") || args[3].contains("TCIM")
    // Korean 2-set: g k s r m f, 한글. Pinyin: nihao. Kana from Latin letters: kanji.
    type(korean ? [kVK_ANSI_G, kVK_ANSI_K, kVK_ANSI_S, kVK_ANSI_R, kVK_ANSI_M, kVK_ANSI_F]
        : chinese ? [kVK_ANSI_N, kVK_ANSI_I, kVK_ANSI_H, kVK_ANSI_A, kVK_ANSI_O]
        : [kVK_ANSI_K, kVK_ANSI_A, kVK_ANSI_N, kVK_ANSI_J, kVK_ANSI_I])
    print("     while composing the field says: \(text(field, kAXValueAttribute))")
    type([kVK_Space])
    if !korean && !chinese { type([kVK_Return]) }
    Thread.sleep(forTimeInterval: 0.5)
    TISSelectInputSource(before)
    let got = text(field, kAXValueAttribute)
    must("composed text arrived", got.unicodeScalars.contains { $0.value > 0x2E80 }, got)
    print("     the field says: \(got)")

default: print("ax PID tree|check|keys|ime ID"); exit(2)
}
exit(wrong == 0 ? 0 : 1)
