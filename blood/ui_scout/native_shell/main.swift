// The hybrid: AppKit draws, Blood decides. Native controls, with the ported
// list_model and genpass called through their C seams (../../../seam).
//   native_shell            a window to look at
//   native_shell --probe    drives itself, prints what it measured, stays up
//                           for 25 s without coming to the front, and quits
import AppKit

let started = DispatchTime.now().uptimeNanoseconds
func ms(_ from: UInt64) -> String {
    String(format: "%.1f ms", Double(DispatchTime.now().uptimeNanoseconds - from) / 1e6)
}

struct Frame {
    var b = [UInt8]()
    mutating func u8(_ v: UInt8) { b.append(v) }
    mutating func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { b.append(contentsOf: $0) } }
    mutating func u64(_ v: UInt64) { withUnsafeBytes(of: v.littleEndian) { b.append(contentsOf: $0) } }
    mutating func text(_ s: String) { let u = Array(s.utf8); u32(u.count); b.append(contentsOf: u) }
}

let hosts = ["example", "bank", "mail", "shop", "forum"]
func title(_ i: Int) -> String { "\(hosts[i % 5])\(i).test" }

/// 5,000 made-up logins as list_model.h's VAULT frame.
let vault: [UInt8] = {
    var f = Frame()
    f.u32(5000)
    for i in 0..<5000 {
        f.u8(1)
        f.u64(UInt64(1000 + i)); f.u64(UInt64(1000 + i)); f.u64(0)
        f.text("id\(i)"); f.text(title(i)); f.text(title(i))
        f.text("user\(i)"); f.text(""); f.text("")
    }
    return f.b
}()
var room = [UInt8](repeating: 0, count: 1 << 20)

/// The rows Blood says to show for `query`; nil if it trapped or refused.
func visible(_ query: String) -> [Int]? {
    var a = Frame()
    a.text(query)
    a.u8(0); a.u8(8); a.u8(0); a.text("")   // by name, All, no factor
    a.u8(0); a.u32(0)                       // not a pill's own set
    a.u32(0)                                // nothing used yet
    let n = vb_list_model_view(vault, vault.count, a.b, a.b.count, &room, room.count)
    guard n > 5 else { print("vb_list_model_view returned \(n)"); return nil }
    func u32(_ at: Int) -> Int { (0..<4).reduce(0) { $0 | Int(room[at + $1]) << (8 * $1) } }
    return (0..<u32(1)).map { u32(5 + 4 * $0) }
}

final class App: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    let probe = CommandLine.arguments.contains("--probe")
    let window = NSWindow(contentRect: NSRect(x: 80, y: 120, width: 480, height: 620),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    let second = NSWindow(contentRect: NSRect(x: 580, y: 120, width: 300, height: 120),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
    let label = NSTextField(labelWithString: "Pressed 0 times")
    let name = NSTextField(string: "")
    let password = NSSecureTextField(string: "")
    let search = NSSearchField()
    let table = NSTableView()
    var rows = [Int](), pressed = 0, made = 0

    @objc func press() { pressed += 1; label.stringValue = "Pressed \(pressed) times" }
    @objc func newLogin() { made += 1 }
    @objc func copyRow() {
        guard rows.indices.contains(table.selectedRow) else { return }
        // A private pasteboard in the probe: the person's clipboard is theirs.
        let board = probe ? NSPasteboard(name: .init("vulti-ui-scout")) : .general
        board.clearContents()
        board.setString(title(rows[table.selectedRow]), forType: .string)
    }
    @objc func generate() {
        var out = [UInt8](repeating: 0, count: 84)
        let n = vb_genpass_generate_password_system(4, 1, 1, &out, out.count)
        if n > 0 { password.stringValue = String(decoding: out[0..<Int(n)], as: UTF8.self) }
        out.withUnsafeMutableBytes { _ = memset_s($0.baseAddress!, $0.count, 0, $0.count) }
    }
    func filter() { rows = visible(search.stringValue) ?? []; table.reloadData() }
    func controlTextDidChange(_ n: Notification) { if n.object as? NSSearchField === search { filter() } }
    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }
    func tableView(_ t: NSTableView, viewFor c: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("row")
        let cell = t.makeView(withIdentifier: id, owner: nil) as? NSTextField ?? NSTextField(labelWithString: "")
        cell.identifier = id
        cell.stringValue = title(rows[row])
        return cell
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let bar = NSMenu(), appItem = NSMenuItem(), fileItem = NSMenuItem()
        let app = NSMenu(), file = NSMenu(title: "File")
        app.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        file.addItem(withTitle: "New login", action: #selector(newLogin), keyEquivalent: "n").target = self
        appItem.submenu = app; fileItem.submenu = file
        bar.addItem(appItem); bar.addItem(fileItem)
        NSApp.mainMenu = bar

        let context = NSMenu()
        context.addItem(withTitle: "Copy", action: #selector(copyRow), keyEquivalent: "").target = self
        table.menu = context
        table.addTableColumn(NSTableColumn(identifier: .init("name")))
        table.headerView = nil
        table.dataSource = self; table.delegate = self
        table.setAccessibilityLabel("Logins")
        search.delegate = self
        name.placeholderString = "Name"; password.placeholderString = "Password"
        let scroll = NSScrollView(); scroll.documentView = table; scroll.hasVerticalScroller = true
        let stack = NSStackView(views: [label, NSButton(title: "Press", target: self, action: #selector(press)), name, password,
                                        NSButton(title: "Generate", target: self, action: #selector(generate)), search, scroll])
        stack.orientation = .vertical; stack.alignment = .leading
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        for v in [name, password, search, scroll] { v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -24).isActive = true }
        window.contentView = stack
        window.title = "ui_scout native shell"
        second.title = "ui_scout second window"
        second.contentView = NSTextField(labelWithString: "Second window")
        let t = DispatchTime.now().uptimeNanoseconds
        filter()
        print("first list: \(rows.count) rows in \(ms(t))")
        for w in [window, second] { w.isReleasedWhenClosed = false; probe ? w.orderFrontRegardless() : w.makeKeyAndOrderFront(nil) }
        window.displayIfNeeded()
        print("start to first window drawn: \(ms(started))")
        if probe { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.drive() } } else { NSApp.activate() }
    }

    func drive() {
        press(); press()
        print("(a) label: \(label.stringValue)")
        generate()
        print("(b) secure field: \(type(of: password)), \(password.stringValue.isEmpty ? "empty" : "filled by Blood genpass"), subrole \(password.cell?.accessibilitySubrole()?.rawValue ?? "none")")
        for q in ["b", "ba", "bank12", ""] {
            search.stringValue = q
            let t = DispatchTime.now().uptimeNanoseconds
            filter()
            table.layoutSubtreeIfNeeded()
            print("(c) \"\(q)\": \(rows.count) rows, filter and reload \(ms(t))")
        }
        let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: window.windowNumber,
                                   context: nil, characters: "n", charactersIgnoringModifiers: "n", isARepeat: false, keyCode: 45)!
        print("(d) Cmd+N taken by the menu: \(NSApp.mainMenu!.performKeyEquivalent(with: key)), handler ran \(made) time(s); context menu: \(table.menu!.items.map(\.title))")
        print("(e) windows visible: \(NSApp.windows.filter(\.isVisible).map(\.title))")
        table.selectRowIndexes([3], byExtendingSelection: false)
        copyRow()
        print("(f) pasteboard holds: \(NSPasteboard(name: .init("vulti-ui-scout")).string(forType: .string) ?? "nothing")")
        NSPasteboard(name: .init("vulti-ui-scout")).releaseGlobally()
        fflush(stdout)
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { NSApp.terminate(nil) }
    }
}

let app = NSApplication.shared
let delegate = App()
app.setActivationPolicy(delegate.probe ? .accessory : .regular)
app.delegate = delegate
app.run()
