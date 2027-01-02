// What watchOS has and Linux has not, as far as watch/notice asks for it: it keeps what it is told, for Cases.swift.
import Foundation

@MainActor protocol WKApplicationDelegate: AnyObject {}
enum WKApplicationState { case active, inactive, background }
@MainActor final class WKApplication { private static let one = WKApplication(); static func shared() -> WKApplication { one }; var applicationState = WKApplicationState.background }
@MainActor class WKRefreshBackgroundTask: NSObject { var back = 0; func setTaskCompletedWithSnapshot(_ s: Bool) { back += 1 } }
final class WKWatchConnectivityRefreshBackgroundTask: WKRefreshBackgroundTask {}

final class NSKeyValueObservation {}
enum WCSessionActivationState { case notActivated, activated }
final class WCSession: NSObject, @unchecked Sendable {
    static let `default` = WCSession()
    var activationState = WCSessionActivationState.activated, watch: (() -> Void)?
    var hasContentPending = false { didSet { watch?() } }
    func observe(_ k: KeyPath<WCSession, Bool>, _ f: @escaping (WCSession, Int) -> Void) -> NSKeyValueObservation { watch = { f(self, 0) }; return NSKeyValueObservation() }
}
final class SystemLink {}

struct UNAuthorizationOptions: OptionSet { let rawValue: Int; static let alert = Self(rawValue: 1), sound = Self(rawValue: 2) }
struct UNNotificationPresentationOptions: OptionSet { let rawValue: Int; static let banner = Self(rawValue: 1) }
final class UNNotificationSound { nonisolated(unsafe) static let `default` = UNNotificationSound() }
final class UNMutableNotificationContent { var title = "", body = "", sound: UNNotificationSound? }
final class UNNotificationRequest { let identifier: String, content: UNMutableNotificationContent; init(identifier: String, content: UNMutableNotificationContent, trigger: Int?) { self.identifier = identifier; self.content = content } }
final class UNNotification {}
final class UNNotificationResponse {}
protocol UNUserNotificationCenterDelegate: AnyObject {}
final class UNUserNotificationCenter: @unchecked Sendable {
    nonisolated(unsafe) private static let one = UNUserNotificationCenter()
    static func current() -> UNUserNotificationCenter { one }
    weak var delegate: UNUserNotificationCenterDelegate?
    /// What is on the watch now; how often the person was asked; and the system's answer to `add`, which a test may hold back.
    var shown: [UNNotificationRequest] = [], questions = 0, late: [() -> Void] = [], holds = false
    func requestAuthorization(options: UNAuthorizationOptions, completionHandler: @escaping (Bool, Error?) -> Void) { questions += 1; completionHandler(true, nil) }
    func add(_ r: UNNotificationRequest, withCompletionHandler done: @escaping (Error?) -> Void) { shown.append(r); if holds { late.append { done(nil) } } else { done(nil) } }
    func removeAllDeliveredNotifications() { shown = [] }
    func removeDeliveredNotifications(withIdentifiers ids: [String]) { shown.removeAll { ids.contains($0.identifier) } }
}

func tr(_ en: String, _ v: Any...) -> String { v.enumerated().reduce(en) { $0.replacingOccurrences(of: "{\($1.offset)}", with: "\($1.element)") } }
enum DeviceNames { static func display(_ n: String) -> String { n } }
/// Made once; nothing else of it is asked.
@MainActor final class WatchModel { static var made = 0; static let one = WatchModel(); init() { Self.made += 1 } }
