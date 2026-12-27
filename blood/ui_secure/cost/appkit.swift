// The other side of `cost` and `notes.real`: AppKit's own fields, a letter and its drawing at a time. For a Mac: swiftc -O appkit.swift && ./appkit
// Its NSTextView has one style and no Markdown, so the Swift app's editor (NoteEditor.swift), which styles while typing, costs more than this.
import AppKit
import Darwin

func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1000 }
func held() -> Int {
    var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    return ok == KERN_SUCCESS ? Int(i.phys_footprint) / 1024 : -1
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let win = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 460, height: 500), styleMask: [.titled], backing: .buffered, defer: false)
win.isReleasedWhenClosed = false
win.makeKeyAndOrderFront(nil)

func time(_ name: String, _ view: NSView, _ editor: () -> NSText?, before: Int) {
    guard let e = editor() else { print("\(name): no editor"); return }
    var all: [Double] = []
    for i in 0..<400 {
        autoreleasepool {
            let a = now()
            if i % 32 < 16 { (e as? NSTextView)?.insertText(String(UnicodeScalar(UInt8(97 + i % 26))), replacementRange: NSRange(location: NSNotFound, length: 0)) } else { e.doCommand(by: #selector(NSResponder.deleteBackward(_:))) }
            win.displayIfNeeded()
            CATransaction.flush()
            all.append(now() - a)
        }
    }
    let s = all.dropFirst(20).sorted()
    print("\(name): a key and its drawing \(Int(s[s.count / 2])) us in the middle, longest \(Int(s.last!)) us; holds \(held() - before) KiB more")
}
for secure in [false, true] {
    let before = held()
    let f = secure ? NSSecureTextField(frame: NSRect(x: 20, y: 20, width: 300, height: 24)) : NSTextField(frame: NSRect(x: 20, y: 20, width: 300, height: 24))
    win.contentView!.addSubview(f); win.makeFirstResponder(f); win.displayIfNeeded()
    time(secure ? "NSSecureTextField" : "NSTextField", f, { f.currentEditor() }, before: before)
    f.removeFromSuperview()
}
for size in [400, 3400, 100_000] {
    let before = held()
    let s = NSTextView.scrollableTextView(), t = s.documentView as! NSTextView
    s.frame = win.contentView!.bounds
    var text = ""
    while text.utf8.count < size { text += "- [ ] a line with **bold** and plain words, line after line\n" }
    let a = now()
    t.string = String(text.prefix(size)); t.allowsUndo = true; t.font = .systemFont(ofSize: 14)
    win.contentView!.addSubview(s); win.makeFirstResponder(t); win.displayIfNeeded()
    print("NSTextView \(size): opened in \(Int(now() - a)) us")
    t.setSelectedRange(NSRange(location: size / 2, length: 0)); t.scrollRangeToVisible(t.selectedRange())
    time("NSTextView \(size)", t, { t }, before: before)
    s.removeFromSuperview()
}
