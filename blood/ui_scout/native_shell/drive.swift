// Starts a program, times its first window, and works it from outside, for
// reports/phase-5/scout.md:
//   drive PROGRAM [STEP...]
// Steps: press:LABEL  focus:LABEL  type:TEXT  key:CODE  cmd:CODE  wheel:LINES
//        left  right  (in the middle of the window)  wait:SECONDS  idle  tree  shot:FILE
// Keys and clicks are posted to that program's pid only. It is killed at the end.
import AppKit
import ApplicationServices

setvbuf(stdout, nil, _IONBF, 0)
signal(SIGPIPE, SIG_IGN) // `drive ... | head -1` must still stop the program
let args = CommandLine.arguments
guard args.count > 1, AXIsProcessTrusted() else { print("no program, or no Accessibility trust"); exit(2) }
let here = URL(fileURLWithPath: args[0]).deletingLastPathComponent().path

func windows(_ pid: pid_t) -> [[String: Any]] {
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    return all.filter { $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0 }
}
func get(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func find(_ e: AXUIElement, _ label: String) -> AXUIElement? {
    for k in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXPlaceholderValueAttribute] {
        if get(e, k) as? String == label { return e }
    }
    for c in get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { if let f = find(c, label) { return f } }
    return nil
}
func shell(_ s: String) -> String {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", s]; p.standardOutput = out
    try! p.run()
    let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

let p = Process()
p.executableURL = URL(fileURLWithPath: args[1])
let t0 = DispatchTime.now().uptimeNanoseconds
try! p.run()
let pid = p.processIdentifier
while windows(pid).isEmpty && p.isRunning && DispatchTime.now().uptimeNanoseconds - t0 < 10_000_000_000 { usleep(500) }
print("window on screen after \((DispatchTime.now().uptimeNanoseconds - t0) / 1_000_000) ms, pid \(pid)")
usleep(1_000_000)
let app = AXUIElementCreateApplication(pid)
func key(_ code: CGKeyCode, _ flags: CGEventFlags, _ text: String? = nil) {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
        e.flags = flags
        if let text { let u = Array(text.utf16); e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }
        e.postToPid(pid); usleep(15_000)
    }
}
func middle() -> CGPoint {
    let b = windows(pid).first?[kCGWindowBounds as String] as! NSDictionary
    let r = CGRect(dictionaryRepresentation: b)!
    return CGPoint(x: r.midX, y: r.midY)
}
// Names the window, so that AppKit gives the event to it.
func post(_ e: CGEvent) {
    let n = Int64(windows(pid).first?[kCGWindowNumber as String] as? Int ?? 0)
    e.location = middle()
    e.setIntegerValueField(CGEventField(rawValue: 91)!, value: n)
    e.setIntegerValueField(CGEventField(rawValue: 92)!, value: n)
    e.postToPid(pid)
}
for step in args.dropFirst(2) {
    let (name, arg) = { (a: [Substring]) in (String(a[0]), a.count > 1 ? String(a[1]) : "") }(step.split(separator: ":", maxSplits: 1))
    switch name {
    case "press", "focus":
        guard let e = find(app, arg) else { print("\(step): not found"); continue }
        let r = name == "press" ? AXUIElementPerformAction(e, kAXPressAction as CFString)
            : AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, true as CFTypeRef)
        print("\(step): \(r == .success ? "ok" : "error \(r.rawValue)")")
    case "type": for c in arg { key(0, [], String(c)) }; print(step)
    case "key": key(CGKeyCode(arg)!, []); print(step)
    case "cmd": key(CGKeyCode(arg)!, .maskCommand); print(step)
    case "left":
        for t in [CGEventType.leftMouseDown, .leftMouseUp] {
            post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: middle(), mouseButton: .left)!)
            usleep(30_000)
        }
        print(step)
    case "wheel":
        let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: Int32(arg)!, wheel2: 0, wheel3: 0)!
        post(e); print(step)
    case "right":
        for t in [CGEventType.rightMouseDown, .rightMouseUp] {
            post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: middle(), mouseButton: .right)!)
            usleep(30_000)
        }
        print(step)
    case "wait": usleep(UInt32(Double(arg)! * 1_000_000))
    case "idle":
        let a = shell("ps -o time= -p \(pid)"); sleep(10)
        print("idle 10 s: CPU \(a) -> \(shell("ps -o time= -p \(pid)")), RSS KB \(shell("ps -o rss= -p \(pid)")), \(shell("footprint \(pid) | grep -i 'footprint:' | head -1"))")
    case "tree": print(shell("'\(here)/observe' \(pid)"))
    case "shot":
        for (i, w) in windows(pid).enumerated() { _ = shell("screencapture -x -o -l\(w[kCGWindowNumber as String]!) '\(arg)-\(i).png'") }
        print(step)
    default: print("unknown step \(step)")
    }
    usleep(250_000)
}
print(p.isRunning ? "still running; stopping it" : "it had exited with \(p.terminationStatus)")
if p.isRunning { p.terminate(); p.waitUntilExit() }
