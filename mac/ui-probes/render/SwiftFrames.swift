// The scenes of Blood's `ui.frames.main` in SwiftUI, timed, for comparison on the same Mac.
//   xcrun swiftc -O -parse-as-library SwiftFrames.swift -o swift-frames
//   ./swift-frames all            every scene, six seconds each; or name some: list1000 push ring
//   ./swift-frames pause          half a minute, not in all: letters after a rest. For Instruments.
// Written on Linux and never compiled.
//
// What it measures: a display link on the main thread notes each refresh it is called for. A
// refresh that is missed is a refresh in which SwiftUI kept the main thread too long. A frame that
// the window server shows late is NOT seen here; Instruments sees that, for both programs.
import SwiftUI
import AppKit
import QuartzCore

let scenes = ["list1000", "list10000", "push", "ring", "type", "resize", "busy", "spin", "solid", "glass"]
let width: CGFloat = 720, height: CGFloat = 640, rowH: CGFloat = 52, listH: CGFloat = 560, speed: CGFloat = 720

struct Row: Identifiable { let id: Int; let title, detail, code: String }

/// Nearest rank, as in ui.Spread.
func spread(_ v: [Double]) -> (Double, Double, Double) {
    guard !v.isEmpty else { return (0, 0, 0) }
    let s = v.sorted(), n = s.count
    return (s[(n + 1) / 2 - 1], s[(n * 99 + 99) / 100 - 1], s[n - 1])
}
func line(_ name: String, _ v: [Double]) -> String {
    let (a, b, c) = spread(v)
    return name + String(format: " %.3f %.3f %.3f\n", a * 1000, b * 1000, c * 1000)
}

@MainActor final class Bench: NSObject, ObservableObject {
    @Published var scene = ""
    @Published var open = false
    @Published var typed = ""
    @Published var second = 0
    var rows: [Row] = []
    private var queue: [String]
    private let seconds: Double
    private var link: CADisplayLink?
    private var began = 0.0, last = 0.0, flip = 0.0, tickAt = 0.0
    private var down = true, letters = 0, turns = 0
    private var stamps: [Double] = [], late: [Double] = []
    weak var window: NSWindow?

    init(_ names: [String], seconds: Double) { queue = names; self.seconds = seconds }

    func start(in window: NSWindow) {
        self.window = window
        let l = window.displayLink(target: self, selector: #selector(refresh(_:)))
        // What Blood asks for.
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        next()
    }

    private func next() {
        guard !queue.isEmpty else { NSApp.terminate(nil); return }
        let name = queue.removeFirst()
        let n = name == "list10000" ? 10_000 : (name == "ring" || name == "busy" || name == "spin" ? 0 : 1_000)
        rows = (0..<n).map { Row(id: $0, title: "Account number \($0)", detail: "person\($0 % 97)@example.com", code: "\($0 % 12 + 1) d") }
        open = false; typed = ""; second = 0; down = true; letters = 0; turns = 0
        began = 0; stamps = []; late = []
        scene = name
        if name == "pause" { rest() }
    }

    /// Three letters every three seconds, 0.3 s and 60 ms apart, as Blood's `pause`. The display link
    /// stands meanwhile, or nothing would rest. Prints when each letter was put in; when the
    /// display showed it only Instruments knows.
    private func rest() {
        link?.isPaused = true
        let end = CACurrentMediaTime() + max(seconds, 32)
        var times: [Double] = []
        func letter() {
            let n = letters
            times.append(CACurrentMediaTime())
            if typed.count >= 40 { typed = "" }
            typed.append(Character(UnicodeScalar(UInt8(97 + letters % 26)))); letters += 1
            if CACurrentMediaTime() >= end {
                print("== pause (SwiftUI)\nletters \(times.count), put in at (CACurrentMediaTime): " + times.map { String(format: "%.4f", $0) }.joined(separator: " "))
                fflush(stdout)
                link?.isPaused = false
                next()
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + [0.3, 0.06, 2.64][n % 3], qos: .userInteractive, flags: .enforceQoS) { MainActor.assumeIsolated { letter() } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { MainActor.assumeIsolated { letter() } }
    }

    private func scroller() -> NSScrollView? {
        func find(_ v: NSView) -> NSScrollView? {
            if let s = v as? NSScrollView, (s.documentView?.frame.height ?? 0) > listH { return s }
            for c in v.subviews { if let s = find(c) { return s } }
            return nil
        }
        return window?.contentView.flatMap(find)
    }

    @objc func refresh(_ l: CADisplayLink) {
        let now = l.targetTimestamp
        if began == 0 { began = now; last = now; flip = now; tickAt = now }
        // As the Blood run: the first half second is left out.
        if now - began > 0.5 { stamps.append(l.timestamp); late.append(CACurrentMediaTime() - l.timestamp) }
        let dt = now - last; last = now
        switch scene {
        case "list1000", "list10000", "solid", "glass":
            guard let s = scroller(), let doc = s.documentView else { break }
            let clip = s.contentView
            var y = clip.bounds.origin.y + (down ? 1 : -1) * speed * dt
            let most = max(doc.frame.height - clip.bounds.height, 0)
            if y > most || y < 0 { down.toggle(); y = min(max(y, 0), most) }
            if now - flip > 2 { flip = now; down.toggle() }
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: y))
            s.reflectScrolledClipView(clip)
        case "push":
            if now - flip >= (turns % 3 == 2 ? 0.1 : 0.7) {
                flip = now; turns += 1
                withAnimation(.smooth(duration: 0.4)) { open.toggle() }
            }
        case "type":
            if now - flip >= 0.06 {
                flip = now
                if typed.count >= 40 { typed = "" }
                typed.append(Character(UnicodeScalar(UInt8(97 + letters % 26)))); letters += 1
            }
        case "resize":
            let t = now - began, w = width + 160 * abs(1 - t.truncatingRemainder(dividingBy: 2))
            window?.setContentSize(NSSize(width: w.rounded(), height: height))
        case "ring", "busy":
            if now - tickAt >= 1 {
                tickAt = now; second += 1
                if scene == "busy" { let until = CACurrentMediaTime() + 0.05; while CACurrentMediaTime() < until {} }
            }
        default: break
        }
        if now - began >= seconds { report(); next() }
    }

    private func report() {
        let gaps = zip(stamps.dropFirst(), stamps).map { $0 - $1 }
        var out = "== \(scene) (SwiftUI)\nframes \(stamps.count) lost 0 intervals \(gaps.count) (main thread's display link)\n"
        out += "over-8.3ms \(gaps.filter { $0 > 0.008833333 }.count) over-16.7ms \(gaps.filter { $0 > 0.017166667 }.count)\n"
        out += line("interval", gaps) + line("callback-late", late)
        FileHandle.standardOutput.write(Data(out.utf8))
    }
}

let ink = Color(red: 0.95, green: 0.95, blue: 0.97), accent = Color(red: 0.91, green: 0.64, blue: 0.23)

struct RowView: View {
    let row: Row
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8).fill(accent).frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(.system(size: 14, weight: .medium)).foregroundStyle(ink)
                Text(row.detail).font(.system(size: 12)).foregroundStyle(ink.opacity(0.6))
            }
            Spacer()
            Text(row.code).font(.system(size: 12)).foregroundStyle(ink.opacity(0.5))
        }
        .padding(.horizontal, 12).frame(height: rowH)
    }
}

struct Ring: View {
    let second: Int
    @State private var from = Date()
    var body: some View {
        HStack(spacing: 16) {
            Text(String(104_729 + second * 7_919 % 800_000)).font(.system(size: 28, weight: .medium).monospacedDigit()).foregroundStyle(ink)
            TimelineView(.animation) { t in
                Circle().trim(from: 0, to: t.date.timeIntervalSince(from).truncatingRemainder(dividingBy: 30) / 30)
                    .stroke(accent, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            }.frame(width: 32, height: 32)
        }.frame(height: 64)
    }
}

struct Bars: View {
    let glass: Bool
    var body: some View {
        VStack {
            if glass, #available(macOS 26.0, *) {
                Text("All logins").frame(maxWidth: .infinity, minHeight: 52).glassEffect(.regular, in: .rect(cornerRadius: 16))
                Spacer()
                Text("Password copied").frame(width: 180, height: 36).glassEffect(.regular, in: .capsule)
            } else {
                Text("All logins").frame(maxWidth: .infinity, minHeight: 52).background(Color(white: 0.17), in: RoundedRectangle(cornerRadius: 16))
                Spacer()
                Text("Password copied").frame(width: 180, height: 36).background(.ultraThinMaterial, in: Capsule())
            }
        }.font(.system(size: 14, weight: .medium)).foregroundStyle(ink)
    }
}

struct Page: View {
    @ObservedObject var bench: Bench
    var body: some View {
        ZStack {
            Color(red: 0.11, green: 0.11, blue: 0.12)
            VStack(alignment: .leading, spacing: 12) {
                if bench.scene == "type" || bench.scene == "pause" {
                    Text(bench.typed).font(.system(size: 14)).foregroundStyle(ink).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                        .padding(.horizontal, 10).background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }
                if bench.scene == "ring" || bench.scene == "busy" { Ring(second: bench.second) }
                if bench.scene == "spin" { ProgressView().controlSize(.large) }
                if !bench.rows.isEmpty {
                    // The app's vault uses List.
                    List(bench.rows) { RowView(row: $0).listRowInsets(EdgeInsets()).listRowSeparator(.hidden) }
                        .listStyle(.plain).scrollContentBackground(.hidden).frame(height: listH).id(bench.scene)
                }
                Spacer(minLength: 0)
            }.padding(20)
            if bench.scene == "solid" || bench.scene == "glass" { Bars(glass: bench.scene == "glass").padding(20) }
            if bench.open {
                VStack(spacing: 10) { ForEach(bench.rows.prefix(12)) { RowView(row: $0) }; Spacer() }
                    .padding(24).background(Color(red: 0.17, green: 0.17, blue: 0.18), in: RoundedRectangle(cornerRadius: 12))
                    .padding(20).transition(.move(edge: .trailing))
            }
        }.frame(minWidth: width, minHeight: height)
    }
}

@main struct Program {
    @MainActor static func main() {
        var names: [String] = [], seconds = 6.0
        var args = Array(CommandLine.arguments.dropFirst())
        while !args.isEmpty {
            let a = args.removeFirst()
            if a == "--seconds", !args.isEmpty { seconds = Double(args.removeFirst()) ?? 6 } else { names.append(a) }
        }
        if names.isEmpty || names.contains("all") { names = scenes }
        if let bad = names.first(where: { !scenes.contains($0) && $0 != "pause" }) { print("no scene \(bad); there are \(scenes)"); exit(2) }
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let bench = Bench(names, seconds: seconds)
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: width, height: height),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "swift frames"
        window.contentView = NSHostingView(rootView: Page(bench: bench))
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { bench.start(in: window) }
        app.run()
    }
}
