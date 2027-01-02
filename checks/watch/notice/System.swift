// What watchOS has and Linux has not, as far as watch/notice asks for it: it keeps what it is told, for Cases.swift.
import Foundation

@MainActor protocol WKApplicationDelegate: AnyObject {}
enum WKApplicationState { case active, inactive, background }
@MainActor final class WKApplication { private static let one = WKApplication(); static func shared() -> WKApplication { one }; var applicationState = WKApplicationState.background; var wakes: [Date] = []; func scheduleBackgroundRefresh(withPreferredDate d: Date, userInfo: Any?, scheduledCompletion: @escaping (Error?) -> Void) { wakes.append(d); scheduledCompletion(nil) } }
@MainActor class WKRefreshBackgroundTask: NSObject { var back = 0; func setTaskCompletedWithSnapshot(_ s: Bool) { back += 1 } }
final class WKWatchConnectivityRefreshBackgroundTask: WKRefreshBackgroundTask {}
final class WKApplicationRefreshBackgroundTask: WKRefreshBackgroundTask {}

final class NSKeyValueObservation {}
enum WCSessionActivationState { case notActivated, activated }
protocol WCSessionDelegate: AnyObject {
    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?)
    func sessionReachabilityDidChange(_ session: WCSession)
    func session(_ session: WCSession, didReceiveMessageData data: Data, replyHandler: @escaping (Data) -> Void)
}
final class WCSession: NSObject, @unchecked Sendable {
    static let `default` = WCSession()
    var activationState = WCSessionActivationState.activated, watch: (() -> Void)?
    // For the joint run: messages both ways.
    static func isSupported() -> Bool { true }
    weak var delegate: WCSessionDelegate?
    var isReachable = false { didSet { delegate?.sessionReachabilityDidChange(self) } }
    var carry: (@Sendable (Data) -> Void)?
    /// So long after it a message's receipt comes back.
    var slow: Double?
    func activate() { delegate?.session(self, activationDidCompleteWith: .activated, error: nil) }
    func sendMessageData(_ d: Data, replyHandler: ((Data) -> Void)?, errorHandler: ((Error) -> Void)?) {
        if isReachable, let carry { carry(d); if let slow { DispatchQueue.global().asyncAfter(deadline: .now() + slow) { replyHandler?(Data()) } } else { replyHandler?(Data()) } } else { errorHandler?(CocoaError(.featureUnsupported)) }
    }
    var hasContentPending = false { didSet { watch?() } }
    func observe(_ k: KeyPath<WCSession, Bool>, _ f: @escaping (WCSession, Int) -> Void) -> NSKeyValueObservation { watch = { f(self, 0) }; return NSKeyValueObservation() }
}

struct UNAuthorizationOptions: OptionSet { let rawValue: Int; static let alert = Self(rawValue: 1), sound = Self(rawValue: 2) }
struct UNNotificationPresentationOptions: OptionSet { let rawValue: Int; static let banner = Self(rawValue: 1) }
final class UNNotificationSound { nonisolated(unsafe) static let `default` = UNNotificationSound() }
final class UNMutableNotificationContent { var title = "", body = "", sound: UNNotificationSound?, userInfo: [AnyHashable: Any] = [:], categoryIdentifier = "" }
struct UNNotificationActionOptions: OptionSet { let rawValue: Int; static let foreground = Self(rawValue: 4), destructive = Self(rawValue: 2), authenticationRequired = Self(rawValue: 1) }
struct UNNotificationCategoryOptions: OptionSet { let rawValue: Int }
final class UNNotificationAction { let identifier: String, title: String, options: UNNotificationActionOptions; init(identifier: String, title: String, options: UNNotificationActionOptions) { self.identifier = identifier; self.title = title; self.options = options } }
final class UNNotificationCategory: Hashable { let identifier: String, actions: [UNNotificationAction]; init(identifier: String, actions: [UNNotificationAction], intentIdentifiers: [String], options: UNNotificationCategoryOptions) { self.identifier = identifier; self.actions = actions }; static func == (a: UNNotificationCategory, b: UNNotificationCategory) -> Bool { a === b }; func hash(into h: inout Hasher) { h.combine(identifier) } }
final class UNTimeIntervalNotificationTrigger { let timeInterval: Double; init(timeInterval: Double, repeats: Bool) { self.timeInterval = timeInterval } }
final class UNNotificationRequest { let when: Double?, identifier: String, content: UNMutableNotificationContent; init(identifier: String, content: UNMutableNotificationContent, trigger: UNTimeIntervalNotificationTrigger?) { when = trigger?.timeInterval; self.identifier = identifier; self.content = content } }
final class UNNotification { let request: UNNotificationRequest; init(_ r: UNNotificationRequest = UNNotificationRequest(identifier: "", content: UNMutableNotificationContent(), trigger: nil)) { request = r } }
let UNNotificationDefaultActionIdentifier = "default", UNNotificationDismissActionIdentifier = "dismiss"
final class UNNotificationResponse { let notification: UNNotification, actionIdentifier: String; init(_ r: UNNotificationRequest? = nil, _ action: String = UNNotificationDefaultActionIdentifier) { actionIdentifier = action; notification = r.map { UNNotification($0) } ?? UNNotification() } }
protocol UNUserNotificationCenterDelegate: AnyObject {}
final class UNUserNotificationCenter: @unchecked Sendable {
    nonisolated(unsafe) private static let one = UNUserNotificationCenter()
    static func current() -> UNUserNotificationCenter { one }
    weak var delegate: UNUserNotificationCenterDelegate?
    /// What is on the watch now; how often the person was asked; and the system's answer to `add`, which a test may hold back.
    var shown: [UNNotificationRequest] = [], questions = 0, yes = true, late: [() -> Void] = [], holds = false
    func requestAuthorization(options: UNAuthorizationOptions, completionHandler: @escaping (Bool, Error?) -> Void) { questions += 1; completionHandler(yes, nil) }
    var categories: Set<UNNotificationCategory> = []
    func setNotificationCategories(_ c: Set<UNNotificationCategory>) { categories = c }
    func add(_ r: UNNotificationRequest, withCompletionHandler done: @escaping (Error?) -> Void) { said.append("add " + r.identifier); if waits { coming.append(r) } else { shown.append(r) }; if holds { late.append { done(nil) } } else { done(nil) } }
    /// For the tests: the person wiped all away. The app itself takes back only what it names.
    func removeAllDeliveredNotifications() { shown = [] }
    /// What the app asked of the system, in its order.
    var said: [String] = []
    /// Given and not shown yet. A test lets them wait.
    var coming: [UNNotificationRequest] = [], waits = false
    func getPendingNotificationRequests(completionHandler: @escaping ([UNNotificationRequest]) -> Void) { completionHandler(coming) }
    func removePendingNotificationRequests(withIdentifiers ids: [String]) { coming.removeAll { ids.contains($0.identifier) } }
    func getDeliveredNotifications(completionHandler: @escaping ([UNNotification]) -> Void) { said.append("which"); completionHandler(shown.map { UNNotification($0) }) }
    func removeDeliveredNotifications(withIdentifiers ids: [String]) { said.append("remove " + ids.joined(separator: ",")); shown.removeAll { ids.contains($0.identifier) } }
}
