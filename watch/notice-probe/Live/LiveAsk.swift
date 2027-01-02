// How the ask looks: on the watch (`.small`), on the lock screen and in the Dynamic Island.
import ActivityKit
import SwiftUI
import WidgetKit

@main struct LiveAsk: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Ask.self) { context in
            VStack(alignment: .leading) {
                Text("\(context.attributes.phone) asks to unlock").font(.headline)
                HStack { Text("Tap to approve"); Spacer(); Text(context.state.at, style: .timer).monospacedDigit() }.font(.caption)
            }.padding()
        } dynamicIsland: { context in
            DynamicIsland { DynamicIslandExpandedRegion(.center) { Text("Approve on your watch") } } compactLeading: { Image(systemName: "applewatch") } compactTrailing: { Text(context.state.at, style: .timer).monospacedDigit().frame(width: 44) } minimal: { Image(systemName: "applewatch") }
        }
        .supplementalActivityFamilies([.small])
    }
}
