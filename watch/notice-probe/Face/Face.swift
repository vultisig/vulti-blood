// A complication that shows nothing but a sign: with it on the face in use the iPhone may wake the watch app 50 times a day.
import SwiftUI
import WidgetKit

struct Now: TimelineEntry { let date: Date }
struct Still: TimelineProvider {
    func placeholder(in context: Context) -> Now { Now(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Now) -> Void) { completion(Now(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Now>) -> Void) { completion(Timeline(entries: [Now(date: .now)], policy: .never)) }
}
@main struct Face: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "notice", provider: Still()) { _ in Image(systemName: "key.fill").containerBackground(.clear, for: .widget) }
            .configurationDisplayName("Vulti Notice").description("A probe.").supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}
