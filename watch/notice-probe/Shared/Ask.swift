import ActivityKit
import Foundation

/// What the iPhone asks, for the probe: no vault, no login, no name of one.
struct Ask: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// When the button was pressed: the watch counts up from it, so the delay can be read off.
        var at: Date
        var over = false
    }
    var phone: String
}
