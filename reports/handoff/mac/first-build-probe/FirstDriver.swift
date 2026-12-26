// Added to a throwaway copy only: a test folder, software keys in files, and a short driver
// that says how far the app gets on the Blood core. Never in the branch.
import AppKit
import CryptoKit
import Foundation
import SwiftUI

enum Baseline {   // the name patch_app.py's cuts use
    static let env = ProcessInfo.processInfo.environment
    static let root: URL = {
        guard let p = env["VULTI_FIRST_DIR"], p.contains("/mac3/first/vaults/") else { fatalError("first: no test folder") }
        return URL(fileURLWithPath: p, isDirectory: true)
    }()
    static let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "First"
    static let mode = env["VULTI_FIRST_MODE"] ?? "look"
    nonisolated(unsafe) static var port: UInt16 = 0
    static func log(_ s: String) { FileHandle.standardOutput.write(Data(("FIRST " + s + "\n").utf8)) }
    /// A stop (fatalError traps) ends the process here: no crash report, no "quit unexpectedly".
    /// And a limit of the app's own, off the main thread.
    static func guardRun() {
        for s in [SIGTRAP, SIGILL, SIGABRT, SIGSEGV, SIGBUS] { signal(s) { n in write(1, "FIRST stopped by a trap\n", 24); _exit(100 + n) } }
        log("started, mode \(mode), id \(Bundle.main.bundleIdentifier ?? "?")")
        DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + 8) { log("limit of 8 s"); _exit(3) }
    }
}

/// Test secrets in a plain file of the test folder.
final class FileSecrets: SecretStore, @unchecked Sendable {
    private let dir: URL
    private let lock = NSLock()
    init(_ device: String) {
        dir = Baseline.root.appendingPathComponent("\(device)-secrets", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    private func file(_ a: String) -> URL { dir.appendingPathComponent(Data(a.utf8).map { String(format: "%02x", $0) }.joined()) }
    func get(_ account: String) -> Data? { lock.withLock { try? Data(contentsOf: file(account)) } }
    func set(_ account: String, _ data: Data) throws { try lock.withLock { try data.write(to: file(account), options: .atomic) } }
    func add(_ account: String, _ data: Data) throws {
        guard get(account) == nil else { throw StorageError(message: "already stored") }
        try set(account, data)
    }
    func delete(_ account: String) { lock.withLock { try? FileManager.default.removeItem(at: file(account)) } }
    /// Mode "pure": as the app makes one (newPqIdentitySeed is the core's). Any other: a test seed, so the run gets past it.
    func identity() -> SoftwareIdentity {
        if Baseline.mode == "pure" { return SoftwareIdentity() }
        return SoftwareIdentity(P256.Signing.PrivateKey(), pq: Data((0..<32).map { _ in UInt8.random(in: 0...255) }))
    }
    func quickKey() -> SoftwareQuickKey { SoftwareQuickKey() }
}

extension AppModel {
    func runBaseline() {
        guard benchNav.isEmpty else { return }
        benchNav = "start"
        Task { await first() }
    }
    private func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private func first() async {
        Baseline.log("window up, screen \(screen)")
        while screen == .loading { await pause(0.05) }
        Baseline.log("loaded, screen \(screen), noVault \(noVault)")
        await pause(0.8); shot("home")
        Baseline.log("first screen drawn")
        let e = EntryList.new(site: "amber.example", username: "user@mail.example", password: "Test-1!", now: VaultOps.now())
        Baseline.log("a test login made in memory, id of \(e.id.count) characters")
        switch Baseline.mode {
        case "type":      // Add vault: the name field, a name typed (the field checks it as it is typed)
            askCreate(); await pause(0.8); shot("name"); Baseline.log("name screen \(screen)")
            Baseline.log("typing a name"); _ = VaultNames.valid("bench one"); Baseline.log("name is valid")
        case "create":
            askCreate(); await pause(0.3); Baseline.log("creating a one-device vault")
            Baseline.log("submit: \(submitVaultName("bench one", create: true, devices: 1))"); await pause(2)
        case "find":      // the name's check passed over: what the store asks next
            Baseline.log("creating, the name's check passed over"); createVault("bench one", devices: 1); await pause(2); Baseline.log("screen \(screen)")
        case "list":      // the list's rows, as an unlocked vault gives them
            Baseline.log("asking the list's index"); let i = entryIndex(list: 0, words: [:]) ?? EntryIndex(entries: [e], words: [:]); Baseline.log("index \(i)")
        case "device":    // what an unlocked device holds from the start
            Baseline.log("making the quick store's memo"); _ = QuickKeyMemo(); Baseline.log("made")
        case "settings":
            var made = 0
            for _ in 0..<5 { if (try? generatePassword(style: defaultPasswordStyle())) != nil { made += 1 } }
            Baseline.log("generator: \(made) of 5 made")
            Baseline.log("title letter \(titleLetter(title: "amber")), sites \(siteOfLogin(host: "www.amber.example"))")
        default: break
        }
        Baseline.log("DONE")
        fflush(stdout); _exit(0)
    }
    /// This app's own window, test data only.
    private func shot(_ name: String) {
        guard let dir = Baseline.env["VULTI_FIRST_SHOTS"], let v = NSApp.windows.first(where: { $0.isVisible && $0.frame.height > 400 })?.contentView,
              let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(Baseline.mode)-\(name).png"))
    }
}

extension ListRows { @MainActor func noted(_ query: String, _ letter: String?) -> ListRows { self } }
