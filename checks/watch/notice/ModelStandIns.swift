// For model.swift: what the released app's WatchModel.swift asks for, beside StandIns.swift. The store counts who looks at the shares; the engine keeps its hooks.
import Foundation

protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<T> { var wrappedValue: T; init(wrappedValue: T) { self.wrappedValue = wrappedValue } }
enum ScenePhase { case background, inactive, active }
enum LAPolicy { case deviceOwnerAuthentication }
final class LAContext { func canEvaluatePolicy(_ p: LAPolicy, error: Any?) -> Bool { true } }
enum WKHapticType { case notification, success, failure }
final class WKInterfaceDevice { nonisolated(unsafe) static let one = WKInterfaceDevice(); static func current() -> WKInterfaceDevice { one }; let name = "Watch"; func play(_ t: WKHapticType) {} }
struct IdentityKeyProvider: Sendable {}
enum IdentityLoad { case ready(IdentityKeyProvider, Int), lost }
enum IdentityLoader { static func loadOrCreate(_ s: PasscodeKeychain, vaultHere: Bool) -> IdentityLoad { .ready(IdentityKeyProvider(), 0) } }
final class PasscodeKeychain: Sendable { init(service: String) {} }
struct CosignerState { let vaultKey: Data, account: String, names: [UInt8: String]; static func account(_ k: Data) -> String { "a" } }
final class CosignerStore: @unchecked Sendable { nonisolated(unsafe) static var looks = 0; init(secrets: PasscodeKeychain) {}; func all() -> [CosignerState] { Self.looks += 1; return [CosignerState(vaultKey: Data([1]), account: "a", names: [1: "Ada's iPhone"])] } }
final class WatchLink: @unchecked Sendable { nonisolated(unsafe) static var heres = 0; func here() { Self.heres += 1 } }
final class SystemLink: @unchecked Sendable { let link = WatchLink(); nonisolated(unsafe) static var there = false, changed: (@Sendable () -> Void)?; var reachable: Bool { Self.there }; func activate(changed: @escaping @Sendable () -> Void) { Self.changed = changed } }
struct DeviceRadio {}
enum CosignerServe { enum Event { case unlocked(asker: UInt8), code(asker: UInt8), refused(asker: UInt8, reason: String) } }
enum ProtocolError: Error { case denied }
struct StorageError: Error {}
final class OneShot<T>: @unchecked Sendable { func wait() async throws -> T { throw StorageError() }; func resolve(_ t: T) {} }
final class CosignWatch: @unchecked Sendable {
    struct Hooks { let ask: @Sendable (String) async -> String?, joined: @Sendable (Error?) -> Void, changed: @Sendable () -> Void, event: @Sendable (CosignerServe.Event) -> Void, foreground: @Sendable () -> Bool }
    nonisolated(unsafe) static var one: CosignWatch!
    let identity: @Sendable () -> IdentityKeyProvider?, hooks: Hooks; var connected = false
    init(link: WatchLink, identity: @escaping @Sendable () -> IdentityKeyProvider?, store: CosignerStore, radio: DeviceRadio, hooks: Hooks) { self.identity = identity; self.hooks = hooks; Self.one = self }
    func close() {}
    func stop(vaultKey: Data) {}
}
enum Called { nonisolated(unsafe) static var told: [[String]] = []; static func helping(_ p: [String]) { told.append(p) } }
enum DeviceNames { static let fallback = "Other device"; static func display(_ n: String) -> String { n }; static func clean(_ n: String?) -> String? { n } }
func tr(_ en: String, _ v: Any...) -> String { en }
