// Of SwiftUI, LocalAuthentication and WatchKit what WatchModel.swift asks for.
import Foundation

protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<T> { var wrappedValue: T; init(wrappedValue: T) { self.wrappedValue = wrappedValue } }
enum ScenePhase { case background, inactive, active }
enum LAPolicy { case deviceOwnerAuthentication }
final class LAContext { func canEvaluatePolicy(_ p: LAPolicy, error: Any?) -> Bool { true } }
enum WKHapticType { case notification, success, failure }
final class WKInterfaceDevice { nonisolated(unsafe) static let one = WKInterfaceDevice(); static func current() -> WKInterfaceDevice { one }; let name = "Watch"; func play(_ t: WKHapticType) {} }
