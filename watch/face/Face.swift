// The Apple Watch's complication: our mark alone. It knows nothing of a vault, a name, a count or a state, and reads nothing; a tap opens the app, as the
// system does for every complication. While it is on the face in use, the iPhone may wake a closed watch app at once, some fifty times a day
// (`transferCurrentComplicationUserInfo`, WatchSeam.m; watch/notice).
import SwiftUI
import WidgetKit

struct Moment: TimelineEntry { let date: Date }
struct Still: TimelineProvider {
    func placeholder(in context: Context) -> Moment { Moment(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) { completion(Timeline(entries: [Moment(date: .now)], policy: .never)) }
}

/// The shield with its keyhole, on 100 x 100 as in scripts/make-icons.swift of the released app, cut to the shield's own box (16...84, 10...92).
struct Shield: Shape {
    func path(in r: CGRect) -> Path {
        let side = min(r.width / 68, r.height / 82), x = r.midX - 50 * side, y = r.midY - 51 * side
        let p = { (a: CGFloat, b: CGFloat) in CGPoint(x: x + a * side, y: y + b * side) }
        var s = Path()
        s.move(to: p(50, 10)); s.addLine(to: p(84, 22)); s.addLine(to: p(84, 46))
        s.addCurve(to: p(50, 92), control1: p(84, 68), control2: p(70, 84))
        s.addCurve(to: p(16, 46), control1: p(30, 84), control2: p(16, 68))
        s.addLine(to: p(16, 22)); s.closeSubpath()
        var hole = Path(ellipseIn: CGRect(origin: p(42, 36), size: CGSize(width: 16 * side, height: 16 * side)))
        var stem = Path()
        stem.move(to: p(46, 48)); stem.addLine(to: p(54, 48)); stem.addLine(to: p(56.5, 68)); stem.addLine(to: p(43.5, 68)); stem.closeSubpath()
        hole = hole.union(stem)
        return s.subtracting(hole)
    }
}

struct FaceView: View {
    @Environment(\.widgetFamily) private var family
    var body: some View {
        Group {
            switch family {
            case .accessoryInline: Text(verbatim: "Vulti")
            case .accessoryCorner: Shield().fill(gold).widgetAccentable().padding(4)
            default: ZStack { AccessoryWidgetBackground(); Shield().fill(gold).widgetAccentable().padding(11) }
            }
        }
        .accessibilityLabel(Text(verbatim: "Vulti"))
        .containerBackground(.clear, for: .widget)
    }
    private var gold: Color { Color(red: 240 / 255, green: 193 / 255, blue: 128 / 255) }
}

@main struct Face: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "vulti", provider: Still()) { _ in FaceView() }
            .configurationDisplayName(Text(verbatim: "Vulti"))
            .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}
