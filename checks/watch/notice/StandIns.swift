// For main.swift: what of the released app's own watch/notice asks for.
import Foundation

final class SystemLink {}

func tr(_ en: String, _ v: Any...) -> String { v.enumerated().reduce(en) { $0.replacingOccurrences(of: "{\($1.offset)}", with: "\($1.element)") } }
enum DeviceNames { static func display(_ n: String) -> String { n } }
/// Made once; nothing else of it is asked.
@MainActor final class WatchModel { static var made = 0; static let one = WatchModel(); init() { Self.made += 1 }; var silent = false; var taps: [PhoneAsk.Press?] = []; func tapped(_ t: PhoneAsk.Press?) { taps.append(t) }; var overs: [String] = []; func over(_ id: String) { overs.append(id) } }
