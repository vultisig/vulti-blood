// Simulator fixture only. Canvas translates the Blood frame to watchOS
// drawing calls. It never imports a phone session or a paired watch model.
import SwiftUI

// Public fixture labels only. Blood validates them and owns all drawing,
// accessible names and hit testing. A revision identifies one presentation.
struct WatchCaptions: Equatable {
    let revision: UInt64
    let title, detail: String
}

private struct Display: Equatable {
    let mode: UInt32
    let captions: WatchCaptions?
    let size: CGSize
    let scale: Float
}

private struct Frame {
    let display: Display
    let width, height: Float
    var data = [Float](repeating: 0, count: 512)
    var bytes = [UInt8](repeating: 0, count: 1024)
    private(set) var count = 0

    init?(_ display: Display) {
        self.display = display
        let w = Float(display.size.width), h = Float(display.size.height)
        width = w
        height = h
        let n: UInt32
        if let labels = display.captions {
            let title = Array(labels.title.utf8), detail = Array(labels.detail.utf8)
            n = vulti_watch_preview_present(display.mode, labels.revision, w, h, display.scale,
                title, title.count, detail, detail.count, &data, 512, &bytes, 1024)
        } else {
            n = vulti_watch_preview_draw(display.mode, w, h, display.scale, &data, 512, &bytes, 1024)
        }
        guard n > 0, n <= 31 else { return nil }
        guard data[1] > 0, data[1] <= 1024, data[2] >= 0, data[3] > 0,
              data[2] + data[3] == data[4], data[5] >= 0,
              data[4] + data[5] == data[1] else { return nil }
        count = Int(n)
    }

    var records: StrideThrough<Int> { stride(from: 16, through: count * 16, by: 16) }

    func label(_ i: Int) -> String {
        let start = Int(data[i + 12]), length = Int(data[i + 13])
        return String(decoding: bytes[start..<(start + length)], as: UTF8.self)
    }

    func draw(_ context: inout GraphicsContext) {
        for i in records {
            func f(_ k: Int) -> CGFloat { CGFloat(data[i+k]) }
            let ink = Color(.sRGB, red: Double(f(8)), green: Double(f(9)),
                            blue: Double(f(10)), opacity: Double(f(11)))
            let box = CGRect(x: f(1), y: f(2), width: f(3), height: f(4))
            switch data[i] {
            case 1:
                context.fill(Path(roundedRect: box, cornerRadius: f(5)), with: .color(ink))
            case 2, 3, 4:
                var path = Path()
                if data[i] == 4 {
                    path.addArc(center: box.origin, radius: f(5), startAngle: .radians(Double(f(3))),
                                endAngle: .radians(Double(f(4))), clockwise: false)
                } else {
                    path.move(to: box.origin)
                    let end = CGPoint(x: f(5), y: f(6))
                    if data[i] == 3 { path.addQuadCurve(to: end, control: CGPoint(x: f(3), y: f(4))) }
                    else { path.addLine(to: end) }
                }
                context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: f(7), lineCap: .round))
            case 5:
                let text = Text(verbatim: label(i)).font(.system(size: f(5), weight: f(6) == 1 ? .semibold : .regular))
                context.draw(text.foregroundColor(ink), in: box)
            default: break
            }
        }
    }

    var description: String {
        String(decoding: bytes[Int(data[2])..<Int(data[4])], as: UTF8.self)
    }

    // Blood supplies the action name and verifies the center with the
    // scene's hit test. Paint order and decorative text are irrelevant.
    var confirmation: (name: String, point: CGPoint)? {
        guard data[5] > 0 else { return nil }
        let name = String(decoding: bytes[Int(data[4])..<Int(data[1])], as: UTF8.self)
        return (name, CGPoint(x: CGFloat(data[6]), y: CGFloat(data[7])))
    }

    func hit(_ point: CGPoint, current: Display?) -> Bool {
        guard let current, display == current else { return false }
        if let labels = current.captions, let painted = display.captions {
            let title = Array(labels.title.utf8), detail = Array(labels.detail.utf8)
            return vulti_watch_preview_request(painted.revision, labels.revision, current.mode,
                width, height, current.scale, title, title.count, detail, detail.count,
                Float(point.x), Float(point.y))
        }
        return vulti_watch_preview_tap(current.mode, width, height, current.scale, Float(point.x), Float(point.y))
    }
}

struct WatchPreview: View {
    let fixture: UInt32
    let captions: WatchCaptions?
    @State private var displayed: Display?

    init(fixture: UInt32, captions: WatchCaptions? = nil) {
        self.fixture = fixture
        self.captions = captions
    }

    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.scenePhase) private var phase
    @State private var finished = false

    var body: some View {
        GeometryReader { geo in
            let display = Display(mode: finished ? 1 : fixture, captions: finished ? nil : captions,
                                  size: geo.size, scale: Float(min(2, max(0.8, scale))))
            if phase == .active, let frame = Frame(display) {
                ScrollView {
                    Canvas { context, _ in frame.draw(&context) }
                        .frame(width: geo.size.width, height: CGFloat(frame.data[0]))
                        .multilineTextAlignment(.center)
                        .contentShape(Rectangle())
                        .onChange(of: display, initial: true) { _, new in displayed = new }
                        .onDisappear { displayed = nil }
                        .onTapGesture(coordinateSpace: .local) { point in
                            if phase == .active && !finished && frame.hit(point, current: displayed) { finished = true }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: frame.description))
                        .accessibilityActions {
                            if let action = frame.confirmation {
                                Button {
                                    if phase == .active && !finished && frame.hit(action.point, current: displayed) { finished = true }
                                } label: {
                                    Text(verbatim: action.name)
                                }
                            }
                        }
                }
            }
        }
        .onChange(of: phase) { _, next in if next != .active { finished = true } }
        .background(Color.black)
    }
}
