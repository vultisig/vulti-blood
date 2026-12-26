// Added to a throwaway copy only (build.sh): a test folder, software keys in files, and a driver that
// works the app's own window by a script of lines. Test data only. Never in the branch.
import AppKit
import CryptoKit
import Foundation
import SwiftUI

enum Probe {
    static let env = ProcessInfo.processInfo.environment
    static let root: URL = {
        guard let p = env["VULTI_PROBE_DIR"], p.contains("/mac3/a4/vaults/") else { fatalError("probe: no test folder") }
        return URL(fileURLWithPath: p, isDirectory: true)
    }()
    static let device = env["VULTI_PROBE_NAME"] ?? "Test Mac A"
    nonisolated(unsafe) static var keep: [AnyObject] = []
    static let t0 = DispatchTime.now().uptimeNanoseconds
    static func ms() -> Double { let z = t0; return Double(DispatchTime.now().uptimeNanoseconds - z) / 1e6 }
    static func log(_ s: String) { FileHandle.standardOutput.write(Data(String(format: "%8.0f  %@\n", ms(), s).utf8)) }
    /// A trap ends the process here: no crash report, no dialog. And a limit of its own, off the main thread.
    static func guardRun() {
        for s in [SIGTRAP, SIGILL, SIGABRT, SIGSEGV, SIGBUS] { signal(s) { n in write(1, "STOPPED BY A TRAP\n", 18); _exit(100 + n) } }
        let limit = Double(env["VULTI_PROBE_LIMIT"] ?? "") ?? 30
        log("at \(t0 / 1_000_000) started, \(Bundle.main.bundleIdentifier ?? "?"), \(device), limit \(limit) s")
        DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + limit) { log("LIMIT"); _exit(3) }
    }
}

final class FileSecrets: SecretStore, @unchecked Sendable {
    private let dir: URL
    private let lock = NSLock()
    init(_ device: String) {
        dir = Probe.root.appendingPathComponent("\(device)-secrets", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    private func file(_ a: String) -> URL { dir.appendingPathComponent(Data(a.utf8).map { String(format: "%02x", $0) }.joined()) }
    func get(_ account: String) -> Data? { lock.withLock { try? Data(contentsOf: file(account)) } }
    func set(_ account: String, _ data: Data) throws { try lock.withLock { try data.write(to: file(account), options: .atomic) } }
    func add(_ account: String, _ data: Data) throws {
        guard get(account) == nil else { throw StorageError(message: "already stored") }
        try set(account, data)
    }
    func delete(_ account: String) { lock.withLock { try? FileManager.default.removeItem(at: file(account)) } }
    func identity() -> SoftwareIdentity {
        if let k = get("probe.p256").flatMap({ try? P256.Signing.PrivateKey(rawRepresentation: $0) }), let pq = get("probe.pq") { return SoftwareIdentity(k, pq: pq) }
        let made = SoftwareIdentity()   // newPqIdentitySeed, as the app
        try! set("probe.p256", made.key.rawRepresentation); try! set("probe.pq", made.pq!)
        return made
    }
    func quickKey() -> SoftwareQuickKey {
        if let k = get("probe.quick").flatMap({ try? P256.KeyAgreement.PrivateKey(rawRepresentation: $0) }) { return SoftwareQuickKey(k) }
        let made = SoftwareQuickKey()
        try! set("probe.quick", made.key.rawRepresentation)
        return made
    }
}

@MainActor enum ListProbe { static var rows: [String] = [], query = "" }
extension ListRows {
    @MainActor func noted(_ query: String, _ letter: String?) -> ListRows {
        ListProbe.query = query
        ListProbe.rows = visible.map { e in e.file.map { "file:" + $0.label } ?? e.item.map { "item:" + Items.title($0) } ?? "\(e.host)|\(e.username)" }
        return self
    }
}

/// The window's accessibility tree, from inside: what a screen reader would be told, and its press.
@MainActor enum Tree {
    struct Node { let el: NSObject; let role: String; let text: String; let depth: Int }
    static func get(_ o: NSObject, _ name: String) -> Any? { o.responds(to: NSSelectorFromString(name)) ? o.value(forKey: name) : nil }
    static func text(_ o: NSObject) -> String {
        var out: [String] = []
        for k in ["accessibilityLabel", "accessibilityTitle", "accessibilityPlaceholderValue", "accessibilityValue"] {
            guard let v = get(o, k) else { continue }
            let s = "\(v)"
            if !s.isEmpty, s != "<null>", !out.contains(s) { out.append(s) }
        }
        return out.joined(separator: " / ")
    }
    static func walk(_ o: NSObject, _ depth: Int, _ out: inout [Node]) {
        guard depth < 60, out.count < 4000 else { return }
        out.append(Node(el: o, role: (get(o, "accessibilityRole") as? String) ?? "?", text: text(o), depth: depth))
        for c in (get(o, "accessibilityChildren") as? [Any]) ?? [] { if let c = c as? NSObject { walk(c, depth + 1, &out) } }
    }
    static var windows: [NSWindow] { NSApp.windows.filter { $0.isVisible && $0.frame.height > 150 } }
    /// The sheet in front if there is one, else the main window.
    static var front: NSWindow? {
        guard var w = windows.first(where: { $0.sheetParent == nil && $0.frame.height > 400 }) ?? windows.first else { return nil }
        while let s = w.attachedSheet { w = s }
        return w
    }
    static func all() -> [Node] { var out: [Node] = []; if let w = front { walk(w, 0, &out) }; return out }
}

extension AppModel {
    func runProbe() {
        guard probeNav.isEmpty else { return }
        probeNav = "start"
        NSApp.setActivationPolicy(.accessory)
        Task { await script() }
    }
    private func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private func until(_ s: Double, _ cond: () -> Bool) async -> Bool {
        let end = Probe.ms() + s * 1000
        while !cond() { if Probe.ms() > end { return false }; await pause(0.01) }
        return true
    }
    private func finish(_ code: Int32) -> Never { fflush(stdout); _exit(code) }

    private func fields() -> [NSTextField] {
        func sub(_ v: NSView) -> [NSTextField] { (v as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? v.subviews.flatMap(sub) }
        return Tree.front?.contentView.map(sub) ?? []
    }
    private func click(_ n: Tree.Node) -> Bool {
        guard let w = Tree.front, let f = (Tree.get(n.el, "accessibilityFrame") as? NSValue)?.rectValue, f.width > 0 else { return false }
        let p = w.convertPoint(fromScreen: NSPoint(x: f.midX, y: f.midY)), t = ProcessInfo.processInfo.systemUptime
        for (k, d) in [(NSEvent.EventType.leftMouseDown, 0.0), (.leftMouseUp, 0.05)] {
            guard let e = NSEvent.mouseEvent(with: k, location: p, modifierFlags: [], timestamp: t + d, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return false }
            NSApp.postEvent(e, atStart: false)   // the button's tracking loop takes the second from the queue
        }
        return true
    }

    private func probeEntry(_ n: String) -> Entry? { contents.entries.first { !$0.deleted && ($0.host == n || $0.item.map { Items.title($0) } == n || $0.file?.name == n) } }

    private func script() async {
        guard let p = Probe.env["VULTI_PROBE_SCRIPT"], let text = try? String(contentsOfFile: p, encoding: .utf8) else { Probe.log("no script"); finish(5) }
        for raw in text.split(separator: "\n") where !raw.hasPrefix("#") {
            let a = raw.split(separator: "\t", omittingEmptySubsequences: false).map(String.init), t = Probe.ms()
            func arg(_ i: Int) -> String { i < a.count ? a[i] : "" }
            var ok = true, said = ""
            switch a[0] {
            case "wait":        // wait KIND... SECONDS
                let kinds = arg(1).split(separator: ",").map(String.init)
                ok = await until(Double(arg(2)) ?? 5) { kinds.contains(screen.kind) }
                if case .failed(let why) = screen { said = "failed screen: \(why)" }
            case "waitrows": ok = await until(Double(arg(2)) ?? 5) { ListProbe.rows.count == Int(arg(1)) }; said = "\(ListProbe.rows.count) rows"
            case "waitentries": ok = await until(Double(arg(2)) ?? 5) { contents.entries.count == Int(arg(1)) }; said = "\(contents.entries.count) entries"
            case "waitentry": ok = await until(Double(arg(3)) ?? 10) { contents.entries.contains { $0.host == arg(1) && $0.password == arg(2) } }
            case "waitquick": ok = await until(Double(arg(1)) ?? 5) { !quickBuilding && device?.state.quickBuilding != true }
            case "sleep": await pause(Double(arg(1)) ?? 0.5)
            case "ax":
                let o = NSObject.instanceMethod(for: NSSelectorFromString("accessibilitySetValue:forAttribute:"))
                typealias F = @convention(c) (NSObject, Selector, Any?, NSString) -> Void
                if let o { unsafeBitCast(o, to: F.self)(NSApp, NSSelectorFromString("accessibilitySetValue:forAttribute:"), true as NSNumber, arg(1) as NSString) }
                await pause(0.5); said = "\(Tree.all().count) elements"
            case "axout":
                let name = arg(1), pid = getpid()
                said = await Task.detached { () -> String in
                    let app = AXUIElementCreateApplication(pid)
                    let r = AXUIElementSetAttributeValue(app, name as CFString, kCFBooleanTrue)
                    var v: CFTypeRef?
                    let g = AXUIElementCopyAttributeValue(app, "AXWindows" as CFString, &v)
                    return "trusted \(AXIsProcessTrusted()), set \(r.rawValue), windows \(g.rawValue) \((v as? [AXUIElement])?.count ?? -1)"
                }.value
                await pause(0.5); said += ", \(Tree.all().count) elements"
            case "raw": for n in Tree.all() { Probe.log(String(repeating: " ", count: min(n.depth, 20)) + "\(type(of: n.el)) \(n.role) \(n.text.prefix(80))") }
            case "tree": for n in Tree.all() where !n.text.isEmpty { Probe.log(String(repeating: " ", count: min(n.depth, 20)) + "\(n.role) \(n.text.prefix(160))") }
            case "press", "click":       // the element whose text contains it: the button of that name, else anything of it
                var hit: Tree.Node?
                ok = await until(3) {
                    let all = Tree.all().filter { $0.text.localizedCaseInsensitiveContains(arg(1)) }
                    hit = all.last { $0.role.contains("Button") && $0.text == arg(1) } ?? all.first { $0.role.contains("Button") } ?? all.last
                    return hit != nil && (Tree.get(hit!.el, "accessibilityEnabled") as? Bool ?? (Tree.get(hit!.el, "isAccessibilityEnabled") as? Bool ?? true))
                }
                if ok, let hit {
                    if a[0] == "click" { ok = click(hit) } else { _ = hit.el.perform(NSSelectorFromString("accessibilityPerformPress")) }
                    said = "\(hit.role) \(hit.text.prefix(60))"
                } else { said = hit == nil ? "not there" : "disabled" }
                await pause(0.15)
            case "type":        // type PLACEHOLDER TEXT: into the field itself, as keys would
                var f: NSTextField?
                ok = await until(3) { f = arg(1).hasPrefix("#") ? fields().dropFirst(Int(arg(1).dropFirst()) ?? 99).first : fields().first { $0.placeholderString == arg(1) || Tree.text($0).contains(arg(1)) }; return f != nil }
                if let f, let w = f.window {
                    ok = w.makeFirstResponder(f)
                    if let ed = f.currentEditor() as? NSTextView {
                        ed.selectAll(nil)
                        for c in arg(2) { ed.insertText(String(c), replacementRange: ed.selectedRange()) }
                        said = "\(arg(2).count) characters, the field holds \(f.stringValue.count)"
                    } else { ok = false; said = "no editor" }
                } else { said = "no field; there are: " + fields().map { ($0.placeholderString ?? "") + "~" + Tree.text($0) }.joined(separator: ", ") }
                await pause(0.1)
            case "menu":       // menu BUTTON ITEM: the button pressed, and the item of the menu it opens (by its beginning; "?" lists them)
                let want = arg(2); var got: [String] = [], done = false
                let o = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { n in
                    guard !done, let m = n.object as? NSMenu else { return }
                    done = true; got = m.items.map(\.title)
                    let i = m.items.firstIndex { $0.title.hasPrefix(want) }
                    m.cancelTrackingWithoutAnimation()   // works for the first menu of a launch only; later ones by `nav`
                    if let i { DispatchQueue.main.async { m.performActionForItem(at: i) } }
                }
                ok = await until(3) { Tree.all().contains { $0.role.contains("Button") && $0.text == arg(1) } }
                if let n = Tree.all().last(where: { $0.role.contains("Button") && $0.text == arg(1) }) {
                    _ = n.el.perform(NSSelectorFromString("accessibilityPerformPress"))
                    if !(await until(1) { done }) { _ = n.el.perform(NSSelectorFromString("accessibilityPerformShowMenu")); _ = await until(1) { done } }
                    if !done { _ = click(n); _ = await until(1) { done } }
                }
                NotificationCenter.default.removeObserver(o)
                ok = got.contains { $0.hasPrefix(want) } || want == "?"; said = ok && want != "?" ? "of \(got.count) items" : got.joined(separator: " | ")
                await pause(0.6)
            // added for attempt 3. What an open panel would hand over is handed over directly; the rest is pressed.
            case "expect": ok = await until(Double(arg(2)) ?? 3) { Tree.all().contains { $0.text.localizedCaseInsensitiveContains(arg(1)) } }
            case "expectnot": ok = !Tree.all().contains { $0.text.localizedCaseInsensitiveContains(arg(1)) }
            case "find": for n in Tree.all() where n.text.localizedCaseInsensitiveContains(arg(1)) { Probe.log("    \(n.role) \(n.text.prefix(160))") }
            case "note":       // text into the note editor, as keys would
                func tv(_ v: NSView) -> NSTextView? { if let t = v as? NoteNSTextView { return t }; for x in v.subviews { if let t = tv(x) { return t } }; return nil }
                if let t = Tree.front?.contentView.flatMap(tv) { t.window?.makeFirstResponder(t)
                    for c in arg(1).replacingOccurrences(of: "\\n", with: "\n") { t.insertText(String(c), replacementRange: t.selectedRange()) }
                    said = "the editor holds \(t.string.count)"
                } else { ok = false; said = "no editor" }
                await pause(0.3)
            case "importcsv": let had = contents.entries.count; pickedImport(.success(URL(fileURLWithPath: arg(1)))); ok = await until(30) { importDraft != nil || error != nil }; said = "draft \(importDraft.map { "\($0.plan.count) new, \($0.plan.duplicates) known, \($0.plan.repeated) repeated, \($0.plan.unusable) empty" } ?? "-"), error \(error ?? "-"), had \(had)"; await pause(0.5)
            case "importcodes":
                if let d = try? Data(contentsOf: URL(fileURLWithPath: arg(1))) { importCodeFile(d, source: "test") }
                ok = codeImport != nil
                let n = await applyCodeImport(choice: [:]); said = "codes \(codeImport?.codes.count ?? -1), skipped \(codeImport?.skipped.count ?? -1), added \(n ?? -1), error \(error ?? "-")"
            case "csv": let d = await loginsCSV(); ok = d != nil; try? d?.write(to: URL(fileURLWithPath: arg(1))); said = "\(d?.count ?? 0) bytes"
            case "backup": let b = await makeBackup(withFiles: true); ok = b != nil; if let b { try? b.data.write(to: URL(fileURLWithPath: arg(1))); backupSaved(); said = "\(b.data.count) bytes, \(b.files) files, \(b.missing) missing" } else { said = error ?? "" }
            case "restore": let l = await restoreBackup(.success(URL(fileURLWithPath: arg(1)))); ok = l != nil; said = l ?? error ?? ""
            case "autobackup": try? FileManager.default.createDirectory(atPath: arg(1), withIntermediateDirectories: true); ok = await setAutoBackup(folder: .success(URL(fileURLWithPath: arg(1), isDirectory: true))); said = "folder \(autoBackupFolder ?? "-"), \((try? FileManager.default.contentsOfDirectory(atPath: arg(1)).count) ?? 0) files in it, error \(error ?? "-")"
            case "files": receiveFiles([URL(fileURLWithPath: arg(1))]); await pause(0.8)
            case "filecheck":  // filecheck NAME PATH: the bytes come out as they went in
                if let e = contents.entries.first(where: { $0.file?.name == arg(1) && !$0.deleted }) { let d = await fileData(e); ok = d != nil && d == (try? Data(contentsOf: URL(fileURLWithPath: arg(2)))); said = "\(d?.count ?? -1) bytes, folder \(FileTree.folder(e) ?? "-")" } else { ok = false; said = "no such file" }
            case "entry":      // entry HOST KEY VALUE
                if let e = contents.entries.first(where: { ($0.host == arg(1) || $0.item.map { Items.title($0) } == arg(1)) && !$0.deleted }) {
                    let v: String = { switch arg(2) { case "label": return e.label; case "retired": return e.retiredAt > 0 ? "yes" : "no"; case "username": return e.username; case "alt": return e.altHosts.joined(separator: ","); case "quick": return e.quick ? "yes" : "no"
                        case "factor": return e.secondFactor.map { $0.method + ":" + $0.detail } ?? ""; case "history": return "\(e.passwordHistory.count)"; case "totp": return e.totp == nil ? "no" : "yes"; case "alone": return e.totp?.alone == true ? "yes" : "no"; case "decoy": return decoyIds.contains(e.id) ? "yes" : "no"; default: return "?" } }()
                    ok = v == arg(3); said = "\(arg(2)) \"\(v)\""
                } else { ok = arg(2) == "gone"; said = "no such entry" }
            case "toggle":     // the switch after that text
                let all = Tree.all()
                if let i = all.firstIndex(where: { $0.text.localizedCaseInsensitiveContains(arg(1)) }), let b = all[i...].first(where: { $0.role == "AXCheckBox" }) { _ = b.el.perform(NSSelectorFromString("accessibilityPerformPress")); said = "was \(b.text)" } else { ok = false; said = "no switch" }
                await pause(0.6)
            case "set":        // what a picker's choice calls: set HOST label|factor VALUE
                if var e = contents.entries.first(where: { $0.host == arg(1) && !$0.deleted }) { if arg(2) == "label" { setLabel(e, arg(3)) } else if arg(2) == "factor" { let p = arg(3).split(separator: ":").map(String.init); e.secondFactor = SecondFactor(method: p[0], detail: p[1]); save(e) }; await pause(0.6) } else { ok = false }
            case "pb":         // the probe's own pasteboard against a text, never said
                let got = NSPasteboard(name: .init("org.vulti.blood.probe")).string(forType: .string); ok = (got ?? "") == arg(1); said = "\(got?.count ?? 0) characters"
            case "linked": ok = await until(Double(arg(2)) ?? 20) { device?.state.linkedLine?.contains(arg(1)) == true }; said = (device?.state.linkedLine ?? "-") + " | " + Connections.shared.waiting.map { "\($0.attempt)" }.joined(separator: ",")
            case "waitaddress": ok = await until(Double(arg(1)) ?? 20) { TailcatNode.shared?.address != nil }; said = TailcatNode.shared?.address.map { "\($0.count) characters" } ?? "none"
            case "addmany":    // addmany COUNT PREFIX: one save of that many made logins
                let es = (0..<(Int(arg(1)) ?? 1)).map { EntryList.new(site: "\(arg(2))\($0).example", username: "user\($0)", password: "Test-\($0)!many", quick: true) }
                do { try await device?.saveAll(es) } catch { ok = false; said = "\(error)" }
            case "touch": FileManager.default.createFile(atPath: arg(1), contents: Data())
            case "rename": ok = renameVault(arg(1))
            case "nav": probeNav = ""; await pause(0.05); probeNav = arg(1); await pause(0.3)
            case "drop":       // an image dropped on Scan, on "Open with your key" or on the check: what the drop calls
                if let d = try? Data(contentsOf: URL(fileURLWithPath: arg(1))) { scanImage(d) } else { ok = false }
            case "waitfile": ok = await until(Double(arg(2)) ?? 20) { FileManager.default.fileExists(atPath: arg(1)) }
            case "savekey":    // the picture or code on screen, as Save to Files writes it
                let png: Data? = { switch screen {
                    case .emergencyKey(let q), .hosting(let q), .sharing(let q), .showQR(_, let q), .setupQR(_, let q): return EmergencyImage.render(q).flatMap(EmergencyImage.png)
                    case .emergencyPicture: return keyPicture?.png
                    default: return nil } }()
                if let png { try? png.write(to: URL(fileURLWithPath: arg(1)), options: .atomic); said = "\(png.count) bytes" } else { ok = false }
            case "waitpicture": ok = await until(Double(arg(1)) ?? 20) { keyPicture != nil || pictureError != nil }; said = pictureError ?? ""
            case "rows": said = ListProbe.rows.joined(separator: ", ") + "  | query \"\(ListProbe.query)\""
            case "expectrow": ok = ListProbe.rows.contains(arg(1)); said = "\(ListProbe.rows.count) rows"
            case "compare":    // compare SITE USER PASSWORD NOTES: the vault's entry against what was typed; says which differ, never the values
                if let e = contents.entries.first(where: { $0.host == arg(1) && $0.username == arg(2) }) {
                    let bad = [e.password == arg(3) ? nil : "password", e.notes == arg(4).replacingOccurrences(of: "\\n", with: "\n") ? nil : "notes (\(e.notes.count) against \(arg(4).count))"].compactMap { $0 }
                    ok = bad.isEmpty; said = ok ? "site, username, password, notes as typed" : "differs: " + bad.joined(separator: ", ")
                } else { ok = false; said = "no such entry among \(contents.entries.count)" }
            case "openentry": if let e = contents.entries.first(where: { $0.host == arg(1) }) { probeNav = "open:" + e.id; await pause(0.5) } else { ok = false }
            case "state":
                said = "screen \(screen.kind), hasMain \(hasMain), noVault \(noVault), entries \(contents.entries.count), linked \(device?.state.linkedLine ?? "-"), error \(error ?? "-"), checkError \(checkError ?? "-"), identity \(identityProblem ?? "ok"), oneDevice \(oneDeviceVault), two \(twoDeviceVault)"
            // added for attempt 4
            case "getq":       // getq SITE decoy|plain COUNT: what Get finds, by the call the button and its hold make
                switch await get(arg(1), decoy: arg(2) == "decoy") {
                case .some(.found(let f)): ok = f.count == Int(arg(3)); said = "\(f.count) found: " + f.map { $0.site + "|" + $0.username }.joined(separator: ", ")
                case .some(GetOutcome.none): ok = arg(3) == "0"; said = "none found"
                case nil: ok = arg(3) == "refused"; said = "refused: \(error ?? "-")"; error = nil }
            case "dropfiles":  // several files at once
                notice = nil; receiveFiles(a.dropFirst(1).map { URL(fileURLWithPath: $0) }); ok = await until(10) { notice != nil || error != nil }; said = "notice \(notice ?? "-"), error \(error ?? "-")"
            case "picked": pickedFile(.success(URL(fileURLWithPath: arg(1)))); ok = await until(5) { fileDraft != nil || error != nil }; said = "draft \(fileDraft?.name ?? "-"), error \(error ?? "-")"
            case "otpauth": receiveOtpauth(URL(string: arg(1))!); await pause(0.6); ok = codeDraft != nil || notice != nil; said = "asks for a login \(codeDraft != nil), notice \(notice ?? "-"), error \(error ?? "-")"
            case "importcode": beginCodeImport(source: "Scan"); let why = addImportCode(arg(1)); ok = why == nil; let n = ok ? await applyCodeImport(choice: [:]) : nil; said = "codes \(codeImport?.codes.count ?? -1), skipped \(codeImport?.skipped.count ?? -1), added \(n ?? -1), said \(why ?? "-")"; codeImport = nil
            case "idle":       // idle SECONDS: the last touch that long ago, then the app's own check
                lastActivity = Date().addingTimeInterval(-(Double(arg(1)) ?? 0)); checkIdle(); await pause(0.3); said = screen.kind
            case "macsleeps": NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil); await pause(0.3); said = screen.kind   // inside this process only
            case "closewindow": Probe.log("closing the window; entries \(contents.entries.count)"); Tree.front?.close(); await pause(1.5); said = "still running; \(screen.kind), entries \(contents.entries.count)"; ok = false
            case "resize":
                if let w = Tree.front { ok = w.contentMinSize.width >= 460 && w.contentMinSize.height >= 600; said = "smallest \(Int(w.contentMinSize.width)) by \(Int(w.contentMinSize.height)), min \(Int(w.minSize.width)) by \(Int(w.minSize.height))" }
            case "menus": said = String((NSApp.mainMenu?.items ?? []).map { m in m.title + "[" + (m.submenu?.items.map(\.title).filter { !$0.isEmpty }.joined(separator: ", ") ?? "") + "]" }.joined(separator: " ").prefix(900))
            case "key":        // key NAME [cmd,shift]: a key press sent to the window in front
                let codes: [String: (UInt16, String)] = ["esc": (53, "\u{1b}"), "return": (36, "\r"), "b": (11, "b"), "i": (34, "i"), "k": (40, "k"), "left": (123, "\u{f702}"), "right": (124, "\u{f703}")]
                if let w = Tree.front, let k = codes[arg(1)] {
                    var m: NSEvent.ModifierFlags = []; if arg(2).contains("cmd") { m.insert(.command) }; if arg(2).contains("shift") { m.insert(.shift) }
                    if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: m, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: k.1, charactersIgnoringModifiers: k.1, isARepeat: false, keyCode: k.0) {
                        if w.performKeyEquivalent(with: e) { said = "a shortcut" } else if m.contains(.command) { ok = NSApp.mainMenu?.performKeyEquivalent(with: e) == true; said = "menu \(ok)" } else { w.sendEvent(e); said = "sent" } }
                } else { ok = false }
                await pause(0.5)
            case "movefile": if let e = probeEntry(arg(1)) { moveFile(e, to: arg(2)); await pause(0.8); let n = contents.entries.first { $0.id == e.id }.flatMap { FileTree.folder($0) }; ok = n == arg(2); said = "folder \"\(n ?? "-")\"" } else { ok = false; said = "no such file" }
            case "makefolder": said = newFolder(arg(1), in: arg(2)) ?? "refused"; ok = said != "refused"
            case "renamefolder": said = renameFolder(arg(1), to: arg(2)) ?? "refused"; await pause(0.8); ok = said == arg(3)
            case "delfolder": deleteFolder(arg(1)); await pause(0.8)
            case "folders": let fs = contents.entries.filter { !$0.deleted }.compactMap { e in FileTree.folder(e).map { "\($0)/\(FileTree.label(e))" } }.sorted(); said = moveTargets.joined(separator: " | ") + "  files: " + fs.joined(separator: " | ")
            case "additem":    // additem KIND TITLE PHOTO,PHOTO key=value...
                var fields: [String: String] = [:]
                for f in a.dropFirst(4) { if let q = f.firstIndex(of: "=") { fields[String(f[..<q])] = String(f[f.index(after: q)...]) } }
                let photos = arg(3).split(separator: ",").compactMap { try? Data(contentsOf: URL(fileURLWithPath: String($0))) }
                if device == nil { ok = await addItemLocked(kind: arg(1), title: arg(2), fields: fields, notes: "", photos: photos) } else { ok = await saveItem(Items.new(kind: arg(1), title: arg(2), fields: fields, notes: ""), photos: photos, removing: []) }
                await pause(0.5); said = "\(photos.count) photos, notice \(notice ?? "-"), error \(error ?? "-")"
            case "photosof":   // photosof TITLE COUNT: the photos it lists are entries that open
                if let e = probeEntry(arg(1)) { let ps = ScanPhotos.entries(of: e, in: contents.entries); var sizes: [Int] = []; for p in ps { sizes.append(await imageData(p)?.count ?? -1) }; ok = ps.count == Int(arg(2)) && !sizes.contains(-1); said = "\(ps.count) photos, bytes \(sizes)" } else { ok = false }
            case "field": if let i = probeEntry(arg(1))?.item { ok = i.fields[arg(2)] == arg(3); said = ok ? "as given" : "differs, \(i.fields[arg(2)]?.count ?? -1) characters" } else { ok = false; said = "no such item" }
            case "readid":     // readid id|card PATH: what Scan makes of a made picture
                let r = ScanReader.read(url: URL(fileURLWithPath: arg(2)), barcodes: arg(1) == "id")
                if arg(1) == "id" { let f = IdScan.named(front: r, back: nil); ok = f != nil; said = "\(r.lines.count) lines; title \(f?.title ?? "-"); " + (f?.fields.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ", ") ?? "nothing") }
                else { let f = CardScan.read(r.lines); said = "\(r.lines.count) lines; \(f)"; ok = !r.lines.isEmpty }
            case "readwifi": if let f = WifiScan.read(arg(1)) { said = "\(WifiScan.fill(title: "", values: [:], with: f))" } else { ok = false }
            case "share": if let e = probeEntry(arg(1)) { setShared(e, arg(2) == "on"); await pause(0.8); ok = sharedIds.contains(e.id) == (arg(2) == "on"); said = "\(sharedIds.count) shared in all" } else { ok = false; said = "no such entry" }
            case "sharekind": setShareKind(arg(1), arg(2) == "on"); await pause(0.8); said = "\(sharedIds.count) shared"; ok = arg(3).isEmpty || sharedIds.count == Int(arg(3))
            case "shareall": setShareEverything(arg(1) == "on"); await pause(0.8); said = "\(sharedIds.count) shared"
            case "decoy": if let e = probeEntry(arg(1)) { setDecoy(e, arg(2) == "on"); await pause(0.8); ok = decoyIds.contains(e.id) == (arg(2) == "on"); said = "in the decoy \(decoyIds.contains(e.id))" } else { ok = false; said = "no such entry" }
            case "leave": leaveSharing(); await pause(1); ok = membership == nil; said = "member \(membership != nil)"
            case "waitlogin": ok = await until(Double(arg(3)) ?? 10) { (probeEntry(arg(1)) != nil) == (arg(2) == "yes") }   // HOST yes|no SECONDS
            case "waitfilehere": ok = await until(Double(arg(2)) ?? 20) { contents.entries.contains { $0.file?.name == arg(1) && isHere($0) } }
            case "waitmember": ok = await until(Double(arg(1)) ?? 20) { membership != nil }
            case "waitcodeask": ok = await until(Double(arg(1)) ?? 20) { codeAsk != nil }; said = codeAsk.map { "\($0.host), a field waits \($0.back)" } ?? "none"
            case "adddevice": addDevice()
            case "addlogin": ok = await add(site: arg(1), username: arg(2), password: arg(3), toShared: arg(4) == "shared" ? true : nil); await pause(0.4); said = "notice \(notice ?? "-"), error \(error ?? "-")"
            case "waitslot": ok = await until(Double(arg(2)) ?? 20) { if case .setupQR(let n, _) = screen { return n == UInt8(arg(1)) }; return false }
            case "waitstep":   // the second code of Add device
                ok = await until(Double(arg(2)) ?? 20) { if case .showQR(let t, _) = screen { return t.contains(arg(1)) }; return false }
            case "restorechosen": restoreBackupChosen(URL(fileURLWithPath: arg(1))); await pause(1.5); said = "error \(error ?? "-")"
            case "linkcode": showLinkCode()
            case "dark": NSApp.appearance = NSAppearance(named: arg(1) == "on" ? .darkAqua : .aqua); await pause(0.5)
            case "wipestore": deleteVault(); ok = await until(8) { screen.kind == "locked" }; said = "hasMain \(hasMain), noVault \(noVault)"
            case "errorsaid": said = "error \(error ?? "-"), notice \(notice ?? "-")"; ok = arg(1).isEmpty || (error ?? notice ?? "").localizedCaseInsensitiveContains(arg(1)); error = nil; notice = nil; await pause(0.3)
            // added at the end of attempt 4
            case "sshagent": let sv = SshAgentService(store: store); sv.start(); Probe.keep.append(sv); ok = sv.running; said = "socket of \(SshAgentSocket.defaultPath().count) characters"
            case "waitssh": ok = await until(Double(arg(1)) ?? 20) { sshAsk != nil }; said = sshAsk == nil ? "no ask" : "asked"
            case "allowances": said = "\(sshAllowances.count)"; ok = sshAllowances.count == Int(arg(1))
            case "addold":     // addold SITE DAYS: a login saved that many days ago
                do { try await device?.saveAll([EntryList.new(site: arg(1), username: "olga", password: "Old-\(arg(2))!lamp-river", now: VaultOps.now() - UInt64(arg(2))! * 86400)]) } catch { ok = false; said = "\(error)" }
                await pause(0.5)
            case "notesof": if let e = probeEntry(arg(1)) { said = e.notes.replacingOccurrences(of: "\n", with: "\\n") } else { ok = false; said = "no such note" }
            case "noteselect":  // noteselect TEXT|all: that much of the open note selected; "end": the cursor at its end
                func tv2(_ v: NSView) -> NSTextView? { if let t = v as? NoteNSTextView { return t }; for x in v.subviews { if let t = tv2(x) { return t } }; return nil }
                if let t = Tree.front?.contentView.flatMap(tv2) { t.window?.makeFirstResponder(t)
                    let r = arg(1) == "end" ? NSRange(location: (t.string as NSString).length, length: 0) : (t.string as NSString).range(of: arg(1)); ok = r.location != NSNotFound; if ok { t.setSelectedRange(r) } } else { ok = false; said = "no editor" }
            case "storefiles": said = ((try? FileManager.default.subpathsOfDirectory(atPath: Probe.root.appendingPathComponent("support").path)) ?? []).sorted().joined(separator: ", ")
            case "canjoin": ok = canCoSign; said = "can co-sign \(canCoSign)"
            case "shot": shot(arg(1))
            case "end": Probe.log("DONE"); finish(0)
            default: ok = false; said = "unknown"
            }
            // Field contents and file names of keys are not said.
            Probe.log("\(ok ? "ok  " : "FAIL") \(a[0]) \(a[0] == "compare" ? arg(1) : arg(1).split(separator: "/").last.map(String.init) ?? "")  \(String(format: "%.0f ms", Probe.ms() - t))  \(said)  [\(screen.kind)]")
            if !ok && Probe.env["VULTI_PROBE_GOON"] == nil && arg(a.count - 1) != "?" { shot("fail"); for n in Tree.all() where !n.text.isEmpty { Probe.log("    \(n.role) \(n.text.prefix(120))") }; finish(6) }
        }
        Probe.log("DONE"); finish(0)
    }
    /// This app's own window, test data only.
    private func shot(_ name: String) {
        guard let dir = Probe.env["VULTI_PROBE_SHOTS"], let w = Tree.front else { return }
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"),
              let img = unsafeBitCast(sym, to: Fn.self)(.null, 1 << 3, UInt32(w.windowNumber), 1 | (1 << 3))?.takeRetainedValue() else { return }
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}
