// The watch app's engine alone in a process, for Leaks.swift: messages of its phone come on standard input and go out on standard output, a length and a
// kind before each; what the app keeps in the keychain goes to a folder, so that it is not in this memory. It is built on each core.
import Foundation

final class Folder: SecretStore, @unchecked Sendable {
    let at: URL, halves: Bool; private let lock = NSLock()
    init(_ p: String, halves: Bool) { at = URL(fileURLWithPath: p); self.halves = halves }
    func get(_ a: String) -> Data? { lock.withLock { try? Data(contentsOf: at.appendingPathComponent(a)) } }
    func createdAt(_ a: String) -> Date? { nil }
    func set(_ a: String, _ d: Data) throws { try lock.withLock { if halves { try d.prefix(d.count / 2).write(to: at.appendingPathComponent(a)); usleep(4000) }; try d.write(to: at.appendingPathComponent(a), options: .atomic) } }
    func add(_ a: String, _ d: Data) throws { try lock.withLock { guard !FileManager.default.fileExists(atPath: at.appendingPathComponent(a).path) else { throw StorageError(message: "already stored") }; try d.write(to: at.appendingPathComponent(a)) } }
    func delete(_ a: String) { lock.withLock { try? FileManager.default.removeItem(at: at.appendingPathComponent(a)) } }
}
final class Out: MessageLink, @unchecked Sendable {
    let maxMessage = 1500
    private let lock = NSLock()
    func say(_ kind: UInt8, _ body: Data) { lock.withLock { var n = UInt32(body.count + 1).bigEndian; FileHandle.standardOutput.write(Data(bytes: &n, count: 4) + Data([kind]) + body) } }
    func send(_ m: Data) async throws { say(0, m) }
}
struct Near: NearRadio {
    func ranging() async -> NearRanging? { nil }
    func hears(_ token: Data, within seconds: Double) async -> Bool { true }
    func advertise(_ token: Data, for seconds: Double) async -> Bool { true }
}
nonisolated(unsafe) var held: [Data] = []

func broken(_ fault: String, _ store: CosignerStore, _ secrets: Folder) {
    guard let s = store.all().first, let j = try? s.json() else { return }
    switch fault {
    case "log": Log.net("state: \(String(decoding: j, as: UTF8.self))")
    case "disk": try? j.write(to: URL(fileURLWithPath: "left"))
    case "stored": try? secrets.set("backup", j)
    case "memory": for _ in 0..<64 { held.append(Data([UInt8](j))) }
    default: break
    }
}

@main struct LeakWatch {
    static func main() {
        // `fault`: what the check has to see. log, disk, stored, memory (Leaks.swift); halves, deaf (Rough.swift).
        let fault = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "", secrets = Folder(CommandLine.arguments[1], halves: fault == "halves"), store = CosignerStore(secrets: secrets), out = Out(), link = WatchLink(out)
        guard case .ready(let me, _) = IdentityLoader.loadOrCreate(secrets, vaultHere: false) else { fatalError("no identity") }
        let watch = CosignWatch(link: link, identity: { me }, store: store, radio: Near(), hooks: .init(
            ask: { _ in "Al's watch" }, joined: { _ in }, changed: { if !fault.isEmpty { broken(fault, store, secrets) } }, event: { _ in }, foreground: { true }))
        let from = FileHandle.standardInput, deaf = fault == "deaf" && !store.all().isEmpty
        while let h = try? from.read(upToCount: 4), h.count == 4 {
            let n = h.reduce(0) { $0 << 8 | Int($1) }; var b = Data()
            while b.count < n { guard let x = try? from.read(upToCount: n - b.count), !x.isEmpty else { return }; b += x }
            switch b[0] {
            case 0: if !deaf { link.received(Data(b.dropFirst())) }
            case 3: watch.close()       // the app leaves the screen
            case 2: watch.stop(vaultKey: Data(b.dropFirst()))
            default: out.say(1, Data())
            }
        }
    }
}
