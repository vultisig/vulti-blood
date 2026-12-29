// Simulator fixture only. Canvas translates the Blood frame to watchOS
// drawing calls. It never imports a phone session or a paired watch model.
import SwiftUI

private struct Frame {
    let mode: UInt32
    let width, height, scale: Float
    var data = [Float](repeating: 0, count: 512)
    var bytes = [UInt8](repeating: 0, count: 256)
    private(set) var count = 0

    init?(mode: UInt32, size: CGSize, scale: Float) {
        self.mode = mode
        let w = Float(size.width), h = Float(size.height)
        width = w
        height = h
        self.scale = scale
        let n = vulti_watch_preview_draw(mode, w, h, scale, &data, 512, &bytes, 256)
        guard n > 0, n <= 31 else { return nil }
        guard data[1] > 0, data[1] <= 256, data[2] >= 0, data[3] > 0,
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

    func hit(_ point: CGPoint) -> Bool {
        vulti_watch_preview_tap(mode, width, height, scale, Float(point.x), Float(point.y))
    }
}

struct WatchPreview: View {
    let fixture: UInt32
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.scenePhase) private var phase
    @State private var finished = false

    var body: some View {
        GeometryReader { geo in
            if phase == .active, let frame = Frame(mode: finished ? 1 : fixture, size: geo.size,
                                                    scale: Float(min(2, max(0.8, scale)))) {
                ScrollView {
                    Canvas { context, _ in frame.draw(&context) }
                        .frame(width: geo.size.width, height: CGFloat(frame.data[0]))
                        .multilineTextAlignment(.center)
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { point in
                            if phase == .active && frame.hit(point) { finished = true }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: frame.description))
                        .accessibilityActions {
                            if let action = frame.confirmation {
                                Button {
                                    if phase == .active && frame.hit(action.point) { finished = true }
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
