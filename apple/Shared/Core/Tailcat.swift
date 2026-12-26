// Reaching the vault's other devices over tailcat (docs/APP-PROTOCOL.md
// "Over tailcat (second choice)"): an encrypted connection from anywhere,
// direct when the networks allow, through a relay otherwise, with no
// account. tailcat only carries bytes: the frames and the pinned Vulti
// session are the same as on a local connection, and nothing is trusted
// because it came this way.
//
// A thin wrapper over the tailcat C API (bindings/ios/CTailcat.xcframework,
// built by scripts/build-tailcat.sh). Its calls are synchronous: each runs
// on a thread of its own, is bounded by a token, and every string it
// returns is released with `tc_free`. Built without the library (the
// extensions), or when its server cannot start, a device has no address and
// everything works over the local network as before.
import Foundation
import Network
#if canImport(CTailcat)
import CTailcat
#endif
#if canImport(CVultiNet)
import CVultiNet
#endif

enum Tailcat {
    /// Inside the tunnel: QR sessions (the guest speaks first, `hello`).
    static let qrPort: UInt16 = 47823
    /// Inside the tunnel: automatic sync (the host speaks first, `offer`).
    static let syncPort: UInt16 = 47824
    /// The relay map: empty is tailcat's default map. One constant, so a
    /// relay of our own can replace it.
    static let derpMapURL = ""
    /// A dial is given up after this long.
    static let dialTimeout: Double = 10
    /// The dial for a scanned code is given longer: someone is waiting on
    /// it, and on a slow network (a round trip of a second to the relay)
    /// a dial takes 5 to 10 seconds.
    static let qrDialTimeout: Double = 25
    /// A dial's next try (after tailcat's own 10 s wait for an answer) only with at least this much of its time left.
    static let retryLeft: Double = 2
    /// The local network goes first in automatic sync: a tailcat address is
    /// dialed this long after it starts browsing. Short: the device that
    /// just opened may be the one a code's piece waits for.
    static let headStart: Double = 1
    /// A guest that scanned a code dials tailcat and searches the local
    /// network at once; the `hello` over tailcat waits until this long after
    /// the start (less if the local search ends), so that the local network
    /// wins when both are there.
    static let helloHold: Double = 1
    /// A kept relay that takes longer than this to answer (`relayMs`) has
    /// the others measured at the next start, and is given up for one that
    /// is at least a third faster.
    static let slowRelayMs = 200

    /// How long `region`'s relay takes to answer from here, in milliseconds,
    /// or nil when it cannot be measured (no host name in it, or no answer:
    /// a start with the kept region then says whether it still works). It
    /// is the time of an HTTPS request on a connection already open, the
    /// better of two: one round trip to the relay itself. The time a bare
    /// TCP connection takes says nothing on a network that answers
    /// connections itself (a proxy: every relay then seems 5 ms away).
    /// `region` is a DERPRegion in its JSON form, as the address carries it.
    static func relayMs(_ region: Any?) async -> Int? {
        guard let r = region as? JSON, let nodes = r["Nodes"] as? [Any],
              let host = nodes.compactMap({ ($0 as? JSON)?["HostName"] as? String }).first(where: { !$0.isEmpty }),
              let url = URL(string: "https://\(host)/derp/probe") else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        func ask() async -> Bool {
            guard let (_, response) = try? await session.data(from: url) else { return false }
            return (response as? HTTPURLResponse)?.statusCode == 200
        }
        // The first request opens the connection (name lookup, TCP, TLS).
        guard await ask() else { return nil }
        var best: Int?
        for _ in 0..<2 {
            let t0 = Date()
            guard await ask() else { break }
            let ms = Int(Date().timeIntervalSince(t0) * 1000)
            best = min(best ?? ms, ms)
        }
        return best
    }

    /// The relay map `nearestRelay` reads when `derpMapURL` is empty:
    /// tailcat's own default map (its `DefaultDERPMapURL`), the relays it
    /// runs for this. Not Tailscale's general relay map.
    static let defaultRelayMapURL = "https://tailcat.dev/derpmap.json"
    /// The map a kept relay must have come from to be used again.
    static var relayMapURL: String { derpMapURL.isEmpty ? defaultRelayMapURL : derpMapURL }

    /// The domain of the relays in tailcat's default map: a relay under it
    /// may be dialed without asking the map (`knownRelay`). Counts only
    /// while `derpMapURL` is empty.
    static let defaultRelayDomain = "ipn.dev"
    /// A relay the map read last does not have: the map is read again if it is older than this.
    private static let mapAgain: Double = 60

    /// The host names (lower case) of the map read last, and when that was.
    private final class MapHosts: @unchecked Sendable {
        private let lock = NSLock()
        private var hosts: Set<String> = []
        private var at = Date.distantPast
        func has(_ host: String) -> Bool { lock.withLock { hosts.contains(host) } }
        func set(_ h: Set<String>) { lock.withLock { hosts = h; at = Date() } }
        var fresh: Bool { lock.withLock { (0..<Tailcat.mapAgain).contains(Date().timeIntervalSince(at)) } }
    }
    private static let mapHosts = MapHosts()

    /// The regions of the relay map, read now; nil when it cannot be read.
    private static func relayMap() async -> [JSON]? {
        guard let url = URL(string: relayMapURL) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let map = try? Wire.parse(data), let regions = map["Regions"] as? [String: Any] else { return nil }
        let all = regions.values.compactMap { $0 as? JSON }
        let hosts = relayHosts(all)
        if !hosts.isEmpty { mapHosts.set(hosts) }
        return all
    }

    /// The host names (lower case) of the relays in a map's `regions`.
    static func relayHosts(_ regions: [JSON]) -> Set<String> {
        Set(regions.flatMap { ($0["Nodes"] as? [Any]) ?? [] }
            .compactMap { ($0 as? JSON)?["HostName"] as? String }.filter { !$0.isEmpty }.map { $0.lowercased() })
    }

    /// Whether the app itself would use the relay at `host` (lower case):
    /// one under `defaultRelayDomain`, or one the relay map has. The map is
    /// read only for any other name, and not again within a minute.
    static func knownRelay(_ host: String) async -> Bool {
        if derpMapURL.isEmpty && host.hasSuffix("." + defaultRelayDomain) { return true }
        if mapHosts.has(host) { return true }
        if mapHosts.fresh { return false }
        _ = await relayMap()
        return mapHosts.has(host)
    }

    /// The relay region that answers soonest from here (`relayMs`), with
    /// its time, or nil (no map, or none answered). Every region of the map
    /// is tried at the same time.
    static func nearestRelay() async -> (JSON, Int)? {
        guard let regions = await relayMap() else { return nil }
        return await withTaskGroup(of: (JSON, Int)?.self) { group in
            for region in regions where (region["Avoid"] as? Bool) != true {
                group.addTask { await relayMs(region).map { (region, $0) } }
            }
            var best: (JSON, Int)?
            for await r in group { if let r, r.1 < (best?.1 ?? Int.max) { best = r } }
            return best
        }
    }

    /// A share code with an address in it is `qrWithTailcat` under this
    /// fixed name: the real vault's name is not for the other person.
    static let shareName = "share"
    /// A host about to show a code waits this long for its own address, when the server is not up yet.
    static let hostWait: Double = 4
    /// Automatic sync dials devices it has no link or session with this often.
    static let syncInterval: Double = 60

    /// The library is linked into this build.
    static var isLinked: Bool {
        #if canImport(CTailcat)
        return true
        #else
        return false
        #endif
    }

    /// A received `tc`: a string of 1 to 600 characters starting `tc`
    /// (or, in a build with iroh on trial, `vn`: Iroh.swift), else nil.
    static func address(_ any: Any?) -> String? {
        guard let s = any as? String, (1...600).contains(s.utf8.count),
              s.hasPrefix("tc") || (Iroh.isLinked && Iroh.isAddress(s)) else { return nil }
        return s
    }

    /// A received `tcs`: ids 1 to 3 (the vault's devices) to valid addresses.
    static func addresses(_ any: Any?) -> [UInt8: String] {
        guard let d = any as? [String: Any] else { return [:] }
        var out: [UInt8: String] = [:]
        for (k, v) in d {
            guard let id = UInt8(k), (1...3).contains(id), let a = address(v) else { continue }
            out[id] = a
        }
        return out
    }

    static func wire(_ m: [UInt8: String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: m.map { (String($0.key), $0.value) })
    }

    /// A received `tcs_at`: ids 1 to 3 to when that device started using
    /// the address beside it (Unix seconds, by its own clock).
    static func stamps(_ any: Any?) -> [UInt8: Int64] {
        guard let d = any as? [String: Any] else { return [:] }
        var out: [UInt8: Int64] = [:]
        for (k, v) in d {
            guard let id = UInt8(k), (1...3).contains(id), let n = v as? NSNumber,
                  CFNumberIsFloatType(n) == false, n.int64Value > 0 else { continue }
            out[id] = n.int64Value
        }
        return out
    }

    /// As a `tcs_at` field: the stamps of `tcs`'s addresses that have one; nil with none.
    static func wireAt(_ at: [UInt8: Int64], for tcs: [UInt8: String]) -> [String: Int]? {
        let w = Dictionary(uniqueKeysWithValues: at.filter { tcs[$0.key] != nil && $0.value > 0 }.map { (String($0.key), Int($0.value)) })
        return w.isEmpty ? nil : w
    }

    /// `tcs` and `tcs_at` for `tcs` (none: nothing).
    static func fields(_ tcs: [UInt8: String], at: [UInt8: Int64]) -> JSON {
        guard !tcs.isEmpty else { return [:] }
        var j: JSON = ["tcs": wire(tcs)]
        if let a = wireAt(at, for: tcs) { j["tcs_at"] = a }
        return j
    }

    /// A peer's `tc_at`: when it started using the `tc` beside it; 0: not said.
    static func stamp(_ m: JSON) -> Int64 {
        guard let n = m["tc_at"] as? NSNumber, CFNumberIsFloatType(n) == false, n.int64Value > 0 else { return 0 }
        return n.int64Value
    }
}

/// What a tailcat address must be before it is given to tailcat
/// (docs/APP-PROTOCOL.md "Over tailcat", **What is dialed**). An address
/// comes from a scanned code or another device and names, in full, the relay
/// to connect to; tailcat takes it at its word. Here it is read as tailcat
/// reads it (its wire.go, v0.8.0) and refused unless it is one a device's
/// server could have made: nothing in it may loosen the check of the relay's
/// certificate, and every relay must be one the app itself would use
/// (`Tailcat.knownRelay`). As engine/TailcatAddress.kt.
///
/// Only a dial asks. An address is kept and passed on as it came
/// (`Tailcat.address`), so nothing stored is ever dropped for this.
enum TailcatAddress {
    private struct Refused: Error {}
    private static let maxDepth = 4

    /// The host names (lower case) of the relays in `address`; nil when it
    /// is not one a device's server makes.
    static func hosts(_ address: String) -> [String]? {
        guard (3...600).contains(address.utf8.count), address.hasPrefix("tc") else { return nil }
        let text = String(address.dropFirst(2))
        guard text.utf8.allSatisfy({ letter($0) || $0 == 0x2d || $0 == 0x5f }) else { return nil }
        var b64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.utf8.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64) else { return nil }
        // One way to write the same bytes: no bits left over.
        guard data.base64EncodedString() == b64 else { return nil }
        var r = Reader(b: [UInt8](data))
        guard let hosts = try? r.address(), r.at == r.b.count else { return nil }
        return hosts
    }

    /// a-z, A-Z, 0-9.
    private static func letter(_ c: UInt8) -> Bool {
        (0x30...0x39).contains(c) || (0x41...0x5a).contains(c) || (0x61...0x7a).contains(c)
    }

    /// A name of two parts or more, each 1 to 63 letters, digits and hyphens.
    private static func isHost(_ s: String) -> Bool {
        let parts = s.utf8.split(separator: 0x2e, omittingEmptySubsequences: false)
        return s.utf8.count <= 253 && parts.count >= 2
            && parts.allSatisfy { (1...63).contains($0.count) && $0.allSatisfy { letter($0) || $0 == 0x2d } }
    }

    /// An address as text, or `none` (tailcat then leaves that kind out).
    private static func isV4(_ s: String) -> Bool {
        let parts = s.utf8.split(separator: 0x2e, omittingEmptySubsequences: false)
        return s == "none" || parts.count == 4
            && parts.allSatisfy { (1...3).contains($0.count) && $0.allSatisfy { (0x30...0x39).contains($0) } }
    }
    private static func isV6(_ s: String) -> Bool {
        s == "none" || (2...45).contains(s.utf8.count) && s.utf8.allSatisfy {
            (0x30...0x39).contains($0) || (0x41...0x46).contains($0) || (0x61...0x66).contains($0) || $0 == 0x3a || $0 == 0x2e
        }
    }

    /// Reads the CBOR: definite lengths and no tags, as tailcat writes it.
    private struct Reader {
        let b: [UInt8]
        var at = 0

        private mutating func byte() throws -> UInt8 {
            guard at < b.count else { throw Refused() }
            defer { at += 1 }
            return b[at]
        }

        /// An item's kind (the major type) and its number.
        private mutating func head() throws -> (UInt8, Int) {
            let first = try byte()
            let low = first & 0x1f
            if low < 24 { return (first >> 5, Int(low)) }
            guard low <= 27 else { throw Refused() }
            var n: UInt64 = 0
            for _ in 0..<(1 << Int(low - 24)) { n = n << 8 | UInt64(try byte()) }
            guard let v = Int(exactly: n) else { throw Refused() }
            return (first >> 5, v)
        }

        private mutating func count(_ kind: UInt8) throws -> Int {
            let (k, n) = try head()
            // Every item takes a byte at least.
            guard k == kind, n <= b.count - at else { throw Refused() }
            return n
        }

        private mutating func text() throws -> String {
            let n = try count(3)
            guard let s = String(bytes: b[at..<(at + n)], encoding: .utf8) else { throw Refused() }
            at += n
            return s
        }

        /// A key: 32 bytes, not all zero.
        private mutating func key() throws {
            guard try count(2) == 32, b[at..<(at + 32)].contains(where: { $0 != 0 }) else { throw Refused() }
            at += 32
        }

        private mutating func int(_ range: ClosedRange<Int>) throws {
            let (k, n) = try head()
            guard k <= 1, range.contains(k == 0 ? n : -1 - n) else { throw Refused() }
        }

        /// A map with text keys, none twice. `field` reads the value of a
        /// key it knows, else gives false. tailcat passes over a key it does
        /// not know (the iroh address is under one), but takes one that
        /// differs from its own only in case; all of its own are one
        /// character, so any other such key is refused.
        private mutating func map(_ field: (inout Reader, String) throws -> Bool) throws -> Set<String> {
            var seen = Set<String>()
            for _ in 0..<(try count(5)) {
                let key = try text()
                guard seen.insert(key).inserted else { throw Refused() }
                if try !field(&self, key) {
                    guard key.utf8.count >= 2, key.utf8.allSatisfy({ (0x20...0x7e).contains($0) }) else { throw Refused() }
                    try skip(0)
                }
            }
            return seen
        }

        private mutating func skip(_ depth: Int) throws {
            guard depth <= TailcatAddress.maxDepth else { throw Refused() }
            let start = at
            let (k, n) = try head()
            switch k {
            case 0, 1: break
            case 2:
                at = start
                let size = try count(2)
                at += size
            case 3:
                at = start
                _ = try text()
            case 4:
                at = start
                for _ in 0..<(try count(4)) { try skip(depth + 1) }
            case 5:
                at = start
                for _ in 0..<(try count(5)) { _ = try text(); try skip(depth + 1) }
            case 7:
                guard (20...22).contains(n) else { throw Refused() } // false, true, null
            default: throw Refused()
            }
        }

        /// The server's two public keys, the pre-shared key and one relay
        /// region. Not taken: the other handshake (`y`) and a region by its
        /// number alone (`i`), which no app's server gives out.
        mutating func address() throws -> [String] {
            var hosts: [String] = []
            let keys = try map { r, key in
                switch key {
                case "p", "k", "q": try r.key()
                case "r":
                    guard try r.count(4) == 1 else { throw Refused() }
                    hosts = try r.region()
                default: return false
                }
                return true
            }
            guard keys.isSuperset(of: ["p", "k", "q", "r"]) else { throw Refused() }
            return hosts
        }

        private mutating func region() throws -> [String] {
            var hosts: [String] = []
            _ = try map { r, key in
                guard key == "N" else { return false }
                for _ in 0..<(try r.count(4)) { hosts.append(try r.node()) }
                return true
            }
            guard !hosts.isEmpty else { throw Refused() }
            return hosts
        }

        /// A relay; its host name. Not taken: `x`, which turns the check of
        /// the relay's certificate off, and `t`, which has another
        /// certificate than the host's accepted.
        private mutating func node() throws -> String {
            var host: String?
            _ = try map { r, key in
                switch key {
                case "h":
                    let h = try r.text()
                    guard TailcatAddress.isHost(h) else { throw Refused() }
                    host = h.lowercased()
                case "4": guard TailcatAddress.isV4(try r.text()) else { throw Refused() }
                case "6": guard TailcatAddress.isV6(try r.text()) else { throw Refused() }
                case "s": try r.int(-1...65_535)
                case "d": try r.int(0...65_535)
                default: return false
                }
                return true
            }
            guard let host else { throw Refused() }
            return host
        }
    }
}

/// The other devices' tailcat addresses, by id, each with when its device
/// started using it (`tcs_at`, Unix seconds by that device's clock; none:
/// not said, as from an app before stamps). Kept inside the vault's slot
/// beside `names` and `addrs`, and copied beside the main vault's roster
/// for automatic sync while locked.
final class TailcatBook: @unchecked Sendable {
    private let lock = NSLock()
    private var tcs: [UInt8: String]
    private var at: [UInt8: Int64]
    init(_ tcs: [UInt8: String] = [:], at: [UInt8: Int64] = [:]) {
        self.tcs = tcs
        self.at = at.filter { tcs[$0.key] != nil && $0.value > 0 }
    }
    var all: [UInt8: String] { lock.withLock { tcs } }
    var stamps: [UInt8: Int64] { lock.withLock { at } }
    subscript(id: UInt8) -> String? { lock.withLock { tcs[id] } }

    /// Device `id`'s own address, as it sent it (`stamp`: its `tc_at`; 0:
    /// an older app, so now): the current one, whatever is known. True if
    /// it changed. None (or an invalid one) keeps what was known.
    @discardableResult
    func set(_ tc: String?, for id: UInt8, at stamp: Int64 = 0) -> Bool {
        guard let tc = Tailcat.address(tc) else { return false }
        return lock.withLock {
            if tcs[id] == tc && (stamp <= 0 || at[id] == stamp) { return false }
            tcs[id] = tc
            at[id] = stamp > 0 ? stamp : max(Int64(Date().timeIntervalSince1970), (at[id] ?? 0) + 1)
            return true
        }
    }

    /// Takes every address in `m` as current (setup, Add device: unstamped,
    /// so a stamped newer one still wins later); true if any changed.
    @discardableResult
    func merge(_ m: [UInt8: String]) -> Bool {
        lock.withLock {
            var changed = false
            for (id, v) in m {
                guard let tc = Tailcat.address(v), tcs[id] != tc else { continue }
                tcs[id] = tc
                at[id] = nil
                changed = true
            }
            return changed
        }
    }

    /// The other devices' addresses as a peer knows them (its `tcs` and
    /// `tcs_at`), for the ids `keep` allows: one replaces a known address
    /// only when stamped later (an unstamped one only fills a gap), so a
    /// stale copy never undoes a newer one. True if any changed.
    @discardableResult
    func hear(_ m: [UInt8: String], at heard: [UInt8: Int64], keep: (UInt8) -> Bool) -> Bool {
        lock.withLock {
            var changed = false
            for (id, v) in m where keep(id) {
                guard let tc = Tailcat.address(v) else { continue }
                let h = heard[id] ?? 0
                if tcs[id] != nil && h <= (at[id] ?? 0) { continue }
                if tcs[id] == tc && at[id] == (h > 0 ? h : nil) { continue }
                tcs[id] = tc
                at[id] = h > 0 ? h : nil
                changed = true
            }
            return changed
        }
    }

    /// The same addresses and stamps as `other` (the decoy vault's copy); true if any changed.
    @discardableResult
    func copy(from other: TailcatBook) -> Bool {
        let (t, a) = (other.all, other.stamps)
        return lock.withLock {
            guard tcs != t || at != a else { return false }
            tcs = t
            at = a
            return true
        }
    }

    /// The addresses (with their stamps) of the ids `keep` allows.
    func filtered(_ keep: (UInt8) -> Bool) -> TailcatBook {
        let (t, a) = lock.withLock { (tcs, at) }
        return TailcatBook(t.filter { keep($0.key) }, at: a.filter { keep($0.key) })
    }

    func json() -> [String: String] { Tailcat.wire(all) }
    /// The `tcs_at` field, or nil with no stamp.
    func jsonAt() -> [String: Int]? { Tailcat.wireAt(stamps, for: all) }
    /// `tcs` and `tcs_at` for the ids `keep` allows (none: nothing), as gossip sends them.
    func fields(_ keep: (UInt8) -> Bool) -> JSON { Tailcat.fields(all.filter { keep($0.key) }, at: stamps) }
    static func parse(_ any: Any?, at: Any? = nil) -> TailcatBook { TailcatBook(Tailcat.addresses(any), at: Tailcat.stamps(at)) }
}

/// Where a guest dials over tailcat: the host's address, through this
/// device's node. An empty address: nothing to dial, only this device's
/// node (for its own `tc` in what it sends).
struct TailcatTarget: Sendable {
    let node: TailcatNode
    let address: String
}

/// The harness's network lab (apple/Harness/NetLab.swift): stands in for
/// tailcat and iroh between simulated devices, offline, with latency,
/// bandwidth, silence and cuts. Never set in the apps.
protocol TailcatLab: AnyObject, Sendable {
    /// `node` is up: its address ("tc..."), or nil when it has no network.
    func join(_ node: TailcatNode) -> String?
    func leave(_ node: TailcatNode)
    /// A connection from `node` to `port` at `address`, delivered to the
    /// node there by `labAccepted`; throws as a failed dial does.
    func dial(from node: TailcatNode, to address: String, port: UInt16, timeout: Double) async throws -> FramedConnection
}

/// This device's tailcat node: its identity, its server (listening on the
/// two ports while it runs) and the dials it makes. One per device; the
/// apps set `shared` at launch, the harness makes one per simulated device.
final class TailcatNode: @unchecked Sendable {
    /// The app's node (nil in the extensions and the harness).
    nonisolated(unsafe) static var shared: TailcatNode?

    private let secrets: SecretStore
    private let account: String
    private let lock = NSLock()
    private var server: UInt64 = 0
    private var _address: String?
    private var _addressAt: Int64 = 0
    private var starting: Task<String?, Never>?
    private var qrHosts: [ObjectIdentifier: Weak<HostServer>] = [:]
    private var syncHosts: [ObjectIdentifier: WeakSyncHost] = [:]
    private var listeners: [UInt64] = []
    /// Tests: refuse every dial (as if the library failed).
    var disabled = false
    /// This device uses iroh (Iroh.swift) and tailcat: it listens on each
    /// one that is on, and dials through each. Both, unless the trial's
    /// switch (or a test) turns one off.
    let iroh: Bool
    let tailcat: Bool
    /// The tailcat server's own address and the iroh endpoint's; `_address`
    /// is the one given out, made of both (`Iroh.join`).
    private var _tc: String?
    private var _vn: String?
    private var irohStarting = false
    #if canImport(CVultiNet)
    private var endpoint: IrohEndpoint?
    private var irohAccepting = false
    #endif

    /// Tests only (the harness's network lab): an in-memory network in
    /// place of tailcat and iroh, with the faults a real one has. Nil in
    /// the apps.
    let lab: TailcatLab?

    init(secrets: SecretStore, account: String = "tailcat.identity", iroh: Bool = Iroh.enabled, tailcat: Bool = true,
         lab: TailcatLab? = nil) {
        self.secrets = secrets
        self.account = account
        self.iroh = iroh && Iroh.isLinked
        self.tailcat = tailcat && Tailcat.isLinked
        self.lab = lab
    }

    /// A connection the lab brings in on `port`: handled as one tailcat accepted.
    func labAccepted(_ conn: FramedConnection, port: UInt16) {
        if port == Tailcat.qrPort { acceptedQR(conn) } else if port == Tailcat.syncPort { acceptedSync(conn) } else { conn.close() }
    }

    /// This device's address once its server has started, else nil.
    /// A secret from other people: never logged or shown.
    var address: String? {
        refreshIrohAddress()
        return lock.withLock { disabled ? nil : _address }
    }

    /// When this device started using `address` (Unix seconds), its
    /// `tc_at`; 0 with no address.
    var addressAt: Int64 { lock.withLock { disabled || _address == nil ? 0 : _addressAt } }

    /// The stamp for `address`: kept beside the identity, and now for a new
    /// one (another relay region), so the newer address wins wherever the
    /// other devices pass it on.
    private func stamp(_ address: String) -> Int64 {
        // Beside the tailcat identity when there is one, else the iroh one.
        let withTailcat = tailcat
        guard var j = withTailcat ? identity() : irohIdentity() else { return 0 }
        if j["address"] as? String == address, let t = (j["address_at"] as? NSNumber)?.int64Value, t > 0 { return t }
        let now = Int64(Date().timeIntervalSince1970)
        j["address"] = address
        j["address_at"] = Int(now)
        if let d = try? Wire.json(j) { try? secrets.set(withTailcat ? account : irohAccount, d) }
        return now
    }

    /// Gives out the address made of whichever of the two this device has
    /// now, stamped when it is a new one.
    private func publish() {
        let (tc, vn, was) = lock.withLock { (_tc, _vn, _address) }
        let now = Iroh.join(tailcat: tc, iroh: vn)
        guard now != was else { return }
        let at = now.map { stamp($0) } ?? 0
        lock.withLock {
            guard _tc == tc, _vn == vn else { return }
            _address = now
            _addressAt = at
        }
    }

    // MARK: iroh (on trial: Iroh.swift)

    private var irohAccount: String { account + ".iroh" }

    /// The iroh identity: a 32-byte key made once and kept, like the
    /// tailcat one, with the app's own secrets on this device.
    private func irohIdentity() -> JSON? {
        if let d = secrets.get(irohAccount), let j = try? Wire.parse(d), let k = j["key"] as? String,
           Data(base64Encoded: k)?.count == 32 {
            return j
        }
        #if canImport(CVultiNet)
        let kept: JSON = ["key": IrohEndpoint.newKey().base64EncodedString()]
        do { try secrets.set(irohAccount, try Wire.json(kept)) } catch { return nil }
        return kept
        #else
        return nil
        #endif
    }

    #if canImport(CVultiNet)
    /// This device's iroh endpoint, made at the first need (its start as
    /// a host, or a dial to an iroh address). Blocks briefly the first time.
    private func irohEndpoint() -> IrohEndpoint? {
        if let e = lock.withLock({ endpoint }) { return e }
        guard let k = irohIdentity()?["key"] as? String, let key = Data(base64Encoded: k),
              let made = IrohEndpoint(key: key) else { return nil }
        return lock.withLock {
            if let e = endpoint { made.close(); return e }
            endpoint = made
            return made
        }
    }
    #endif

    /// Starts the iroh endpoint if it has no address yet (one attempt at
    /// a time), and gives the new address out.
    private func startIroh() async {
        #if canImport(CVultiNet)
        let go: Bool = lock.withLock {
            guard iroh, !disabled, _vn == nil, !irohStarting else { return false }
            irohStarting = true
            return true
        }
        guard go else { return }
        defer { lock.withLock { irohStarting = false } }
        let started: (IrohEndpoint, String)? = await Iroh.blocking { [self] in
            guard let e = irohEndpoint(), let a = e.address(wait: Iroh.startWait) else { return nil }
            return (e, a)
        }
        guard let (e, address) = started, Tailcat.address(address) != nil else {
            Log.net("iroh: no address (no relay answered)")
            return
        }
        let accept: Bool = lock.withLock {
            _vn = address
            defer { irohAccepting = true }
            return !irohAccepting
        }
        Log.net("iroh: started")
        if accept {
            e.acceptLoop(kind: UInt8(VN_KIND_QR)) { [weak self] conn in self?.acceptedQR(conn) ?? conn.close() }
            e.acceptLoop(kind: UInt8(VN_KIND_SYNC)) { [weak self] conn in self?.acceptedSync(conn) ?? conn.close() }
        }
        publish()
        #endif
    }

    /// An iroh address names the device's relay, and the device moves to
    /// another when its network does: the address is read again whenever
    /// it is asked for, and a new one is stamped now so that it wins.
    private func refreshIrohAddress() {
        #if canImport(CVultiNet)
        guard iroh, let (e, was) = lock.withLock({ endpoint.flatMap { e in _vn.map { (e, $0) } } }),
              let now = e.address(wait: 0), now != was, Tailcat.address(now) != nil else { return }
        lock.withLock { if _vn == was { _vn = now } }
        Log.net("iroh: the relay changed, and the address with it")
        publish()
        #endif
    }

    /// The app is in front again or the network changed: iroh checks its
    /// sockets and relay at once. Nothing for tailcat.
    func networkChanged() {
        #if canImport(CVultiNet)
        lock.withLock { endpoint }?.networkChanged()
        #endif
    }

    // MARK: identity

    /// The identity: private key and pre-shared key made once by
    /// `tc_key_generate`, and the relay region (as embedded in the address)
    /// the first start chose, so the address is the same every run. Kept with the app's own secrets
    /// on this device, never in a vault, never synced.
    private func identity() -> JSON? {
        if let d = secrets.get(account), let j = try? Wire.parse(d), j["private_key"] is String, j["preshared_key"] is String {
            return j
        }
        #if canImport(CTailcat)
        guard let text = try? TC.string({ tc_key_generate($0, $1) }), let j = try? Wire.parse(Data(text.utf8)),
              let priv = j["private_key"] as? String, let psk = j["preshared_key"] as? String else { return nil }
        let kept: JSON = ["private_key": priv, "preshared_key": psk]
        do { try secrets.set(account, try Wire.json(kept)) } catch { return nil }
        return kept
        #else
        return nil
        #endif
    }

    /// Keeps (or with nil, drops) the region a start used.
    private func keepRegion(_ region: Any?) {
        guard var j = identity() else { return }
        j["region"] = region
        j["region_map"] = region == nil ? nil : Tailcat.relayMapURL
        if let d = try? Wire.json(j) { try? secrets.set(account, d) }
    }

    // MARK: server

    /// Starts the server if it is not running (one attempt at a time; a
    /// failed start is tried again at the next call). Returns the address,
    /// or nil: no library, no internet, or the start failed.
    @discardableResult
    func start() async -> String? {
        if let lab {
            guard !disabled else { return nil }
            if let a = lock.withLock({ _address }) { return a }
            let a = lab.join(self)
            lock.withLock { _address = a; _addressAt = a == nil ? 0 : Int64(Date().timeIntervalSince1970) }
            return a
        }
        let task: Task<String?, Never> = lock.withLock {
            if let s = starting { return s }
            // Up on everything it uses: nothing to start. With one of the
            // two still missing, that one is tried again.
            if let a = _address, !tailcat || _tc != nil, !iroh || _vn != nil { return Task { a } }
            let t = Task.detached { [self] in await self.startOnce() }
            starting = t
            return t
        }
        let a = await task.value
        lock.withLock { starting = nil }
        return disabled ? nil : a
    }

    /// Starts whichever of the two is not up, at the same time. tailcat
    /// is waited for; iroh for `Iroh.extraWait` longer at most (all of its
    /// own time when tailcat gave nothing), and joins the address when it
    /// is up later.
    private func startOnce() async -> String? {
        guard !disabled else { return nil }
        let irohUp = OneShot<Void>()
        Task.detached { [self] in
            await startIroh()
            irohUp.resolve(())
        }
        var tc = lock.withLock { _tc }
        if tailcat, tc == nil { tc = await startTailcatServer() }
        if tc == nil {
            _ = try? await irohUp.wait()
        } else {
            _ = try? await withTimeout(Iroh.extraWait) { try await irohUp.wait() }
        }
        publish()
        return lock.withLock { _address }
    }

    private func startTailcatServer() async -> String? {
        #if canImport(CTailcat)
        guard !disabled, let id = identity() else { return nil }
        // A relay kept from another map (or before the map was noted) is
        // not used again: one of this map's is chosen.
        if let region = id["region"], (id["region_map"] as? String) == Tailcat.relayMapURL {
            // A kept relay that has become slow from here (the device moved,
            // or the first choice was a poor one) makes every session
            // through it slow: the nearest one is chosen again. The address
            // changes when it is another relay; the other devices learn it
            // at the next session, and every code carries it.
            let ms = await Tailcat.relayMs(region)
            if let ms, ms > Tailcat.slowRelayMs {
                // Measured here, over TCP: tailcat's own choice needs UDP,
                // and on a network without it settles on its first relay.
                if let (near, nearMs) = await Tailcat.nearestRelay(), nearMs * 3 < ms * 2,
                   (near["RegionID"] as? Int) != ((region as? JSON)?["RegionID"] as? Int) {
                    Log.net("tailcat: kept relay is slow (\(ms) ms); the nearest takes \(nearMs) ms")
                    if let a = await startOnce(id, region: near, keep: true) { return a }
                } else {
                    Log.net("tailcat: kept relay is slow (\(ms) ms); none much nearer")
                }
            }
            if let a = await startOnce(id, region: region) { return a }
            // The kept relay no longer works: pick one again.
            Log.net("tailcat: kept region failed; choosing again")
        }
        // No relay kept (or it is gone): the nearest as measured here, else
        // whichever tailcat settles on.
        if let (near, ms) = await Tailcat.nearestRelay() {
            Log.net("tailcat: nearest relay takes \(ms) ms")
            if let a = await startOnce(id, region: near, keep: true) { return a }
        }
        return await startOnce(id, region: nil)
        #else
        return nil
        #endif
    }

    /// `keep`: a region given here is kept for the next start (one the
    /// start chose itself always is).
    private func startOnce(_ id: JSON, region: Any?, keep: Bool = false) async -> String? {
        #if canImport(CTailcat)
        var config: JSON = ["key": id["private_key"]!, "preshared_key": id["preshared_key"]!]
        if let region { config["region"] = region }
        if !Tailcat.derpMapURL.isEmpty { config["derp_map_url"] = Tailcat.derpMapURL }
        guard let json = try? String(decoding: Wire.json(config), as: UTF8.self) else { return nil }
        let started: (UInt64, String, [UInt64])? = await TC.blocking { () -> (UInt64, String, [UInt64])? in
            var handle: UInt64 = 0
            do {
                try json.withCString { c in try TC.check { tc_server_new(UnsafeMutablePointer(mutating: c), &handle, $0) } }
                let token = try TC.Token(seconds: 20)
                defer { token.close() }
                try TC.check { tc_server_start(handle, token.handle, $0) }
                let info = try TC.info(handle, token.handle)
                guard let address = Tailcat.address(info["address"]) else { throw TC.Failure(status: -1, message: "no address") }
                var ls: [UInt64] = []
                for port in [Tailcat.qrPort, Tailcat.syncPort] {
                    var l: UInt64 = 0
                    try TC.check { tc_server_listen(handle, token.handle, port, Int32(TC_TCP), &l, $0) }
                    ls.append(l)
                }
                return (handle, address, ls)
            } catch {
                Log.net("tailcat: server did not start (\(TC.describe(error)))")
                if handle != 0 { TC.close(handle) }
                return nil
            }
        }
        guard let (handle, address, ls) = started else { return nil }
        // The region the start chose, as the address carries it: kept, so
        // the next start uses it as it is and the address does not move.
        // (A start that chose again keeps its choice the same way.)
        if region == nil, let parsed = try? address.withCString({ c in try TC.string { tc_address_parse(UnsafeMutablePointer(mutating: c), $0, $1) } }),
           let j = try? Wire.parse(Data(parsed.utf8)), let regions = j["regions"] as? [Any], regions.count == 1 {
            keepRegion(regions[0])
        } else if keep, let region {
            keepRegion(region)
        }
        lock.withLock {
            server = handle
            _tc = address
            listeners = ls
        }
        publish()
        Log.net("tailcat: server started")
        acceptLoop(ls[0]) { [weak self] conn in self?.acceptedQR(conn) ?? conn.close() }
        acceptLoop(ls[1]) { [weak self] conn in self?.acceptedSync(conn) ?? conn.close() }
        return address
        #else
        return nil
        #endif
    }

    /// Closes the server, its listeners and every connection it accepted.
    func stop() {
        if let lab {
            lab.leave(self)
            lock.withLock { _address = nil; _addressAt = 0 }
            return
        }
        #if canImport(CVultiNet)
        let e: IrohEndpoint? = lock.withLock {
            defer { endpoint = nil; irohAccepting = false; _vn = nil; _address = nil; _addressAt = 0 }
            return endpoint
        }
        e?.close()
        #endif
        #if canImport(CTailcat)
        let h: UInt64 = lock.withLock {
            defer { server = 0; _tc = nil; _address = nil; _addressAt = 0; listeners = [] }
            return server
        }
        if h != 0 { TC.closeLater(h) }
        #endif
    }

    // MARK: hosting

    /// A QR host (HostServer) is running: connections on `qrPort` go to it.
    func host(qr s: HostServer) { lock.withLock { qrHosts[ObjectIdentifier(s)] = Weak(s) } }
    func stopHosting(qr s: HostServer) { _ = lock.withLock { qrHosts.removeValue(forKey: ObjectIdentifier(s)) } }
    /// The automatic-sync host (unlocked or locked) is running: connections
    /// on `syncPort` go to it.
    func host(sync h: any SyncHosting) { lock.withLock { syncHosts[ObjectIdentifier(h)] = WeakSyncHost(h) } }
    func stopHosting(sync h: any SyncHosting) { _ = lock.withLock { syncHosts.removeValue(forKey: ObjectIdentifier(h)) } }

    var hostsQR: Bool { lock.withLock { qrHosts.values.contains { $0.value != nil } } }
    var hostsSync: Bool { lock.withLock { syncHosts.values.contains { $0.value != nil } } }

    private func acceptedQR(_ conn: FramedConnection) {
        let servers: @Sendable () -> [HostServer] = { [weak self] in
            self?.lock.withLock { self?.qrHosts.values.compactMap(\.value) } ?? []
        }
        // A port whose kind is not hosted: closed.
        guard !servers().isEmpty, !disabled else { conn.close(); return }
        HostServer.serve(conn, name: conn.stream.wayName, among: servers)
    }

    private func acceptedSync(_ conn: FramedConnection) {
        let host = lock.withLock { syncHosts.values.compactMap(\.value).first }
        guard let host, !disabled else { conn.close(); return }
        host.accept(conn)
    }

    #if canImport(CTailcat)
    /// Accepts on `listener` until it or the server closes, on a thread of its own.
    private func acceptLoop(_ listener: UInt64, _ handle: @escaping @Sendable (FramedConnection) -> Void) {
        let t = Thread {
            while true {
                var conn: UInt64 = 0
                do {
                    try TC.check { tc_listener_accept(listener, 0, &conn, $0) }
                } catch {
                    if conn != 0 { TC.close(conn) }
                    // Closed with the server; anything else: try again shortly.
                    if let f = error as? TC.Failure, f.status == Int32(TC_CLOSED) { return }
                    Thread.sleep(forTimeInterval: 1)
                    continue
                }
                handle(FramedConnection(stream: TailcatStream(conn: conn, owner: nil)))
            }
        }
        t.name = "vulti.tailcat.accept"
        t.start()
    }
    #endif

    // MARK: dialing

    /// Dials `port` at `address` (a client of its own, closed with the
    /// connection). Fails after `timeout` seconds, on cancellation, or at
    /// once without the library.
    func dial(_ address: String, port: UInt16, timeout: Double = Tailcat.dialTimeout) async throws -> FramedConnection {
        guard !disabled, Tailcat.address(address) != nil else { throw ProtocolError.noHub }
        if let lab { return try await lab.dial(from: self, to: address, port: port, timeout: timeout) }
        let parts = Iroh.split(address)
        let tc = tailcat ? parts.tailcat : nil
        let vn = iroh ? parts.iroh : nil
        switch (tc, vn) {
        case (let tc?, let vn?): return try await race(tailcat: tc, iroh: vn, port: port, timeout: timeout)
        case (let tc?, nil): return try await dialTailcat(tc, port: port, timeout: timeout)
        case (nil, let vn?): return try await dialIroh(vn, port: port, timeout: timeout)
        case (nil, nil): throw ProtocolError.noHub
        }
    }

    /// Dials both ways at once: the first to connect is the connection.
    /// The other is given `Iroh.raceGrace` more seconds, only to be counted
    /// (`NetTrial`), and closed. Fails when both have failed, which counts
    /// nothing: the other device is away, and that says nothing of either way.
    private func race(tailcat tc: String, iroh vn: String, port: UInt16, timeout: Double) async throws -> FramedConnection {
        let started = Date()
        let first = OneShot<FramedConnection>()
        let state = RaceState()
        func run(_ way: NetTrial.Way, _ dial: @escaping @Sendable () async throws -> FramedConnection) -> Task<Void, Never> {
            Task.detached {
                do {
                    let conn = try await dial()
                    let ms = Int(Date().timeIntervalSince(started) * 1000)
                    switch state.connected() {
                    case .first(let otherFailed):
                        Log.net("any network: \(way.rawValue) connected first, \(ms) ms")
                        NetTrial.count(way, .first)
                        if otherFailed { NetTrial.count(way == .iroh ? .tailcat : .iroh, .failed) }
                        first.resolve(conn)
                    case .second:
                        Log.net("any network: \(way.rawValue) connected too, \(ms) ms")
                        NetTrial.count(way, .also)
                        conn.close()
                    case .unwanted:
                        conn.close()
                    }
                } catch {
                    switch state.failed() {
                    // Counted only if the other connects (`connected`).
                    case .alone: break
                    case .afterWinner(let late): NetTrial.count(way, late ? .late : .failed)
                    case .both: first.fail(error)
                    case .unwanted: break
                    }
                }
            }
        }
        let a = run(.tailcat) { [self] in try await dialTailcat(tc, port: port, timeout: timeout) }
        let b = run(.iroh) { [self] in try await dialIroh(vn, port: port, timeout: timeout) }
        do {
            let conn = try await first.wait()
            Task.detached {
                try? await Task.sleep(nanoseconds: UInt64(Iroh.raceGrace * 1_000_000_000))
                state.graceOver()
                a.cancel()
                b.cancel()
            }
            return conn
        } catch {
            // Given up (cancelled, or both failed): nothing more is wanted.
            state.abandon()
            a.cancel()
            b.cancel()
            first.value?.close()
            throw error
        }
    }

    /// What a race's two dials have come to so far.
    private final class RaceState: @unchecked Sendable {
        enum Connected { case first(otherFailed: Bool), second, unwanted }
        enum Failed { case alone, afterWinner(late: Bool), both, unwanted }
        private let lock = NSLock()
        private var won = false, lost = false, abandoned = false, grace = true
        func connected() -> Connected {
            lock.withLock {
                if abandoned { return .unwanted }
                if won { return .second }
                won = true
                return .first(otherFailed: lost)
            }
        }
        func failed() -> Failed {
            lock.withLock {
                if abandoned { return .unwanted }
                if won { return .afterWinner(late: !grace) }
                if lost { return .both }
                lost = true
                return .alone
            }
        }
        func graceOver() { lock.withLock { grace = false } }
        func abandon() { lock.withLock { abandoned = true } }
    }

    private func dialIroh(_ address: String, port: UInt16, timeout: Double) async throws -> FramedConnection {
        #if canImport(CVultiNet)
        guard let e = await Iroh.blocking({ [self] in irohEndpoint() }) else { throw ProtocolError.noHub }
        let kind = UInt8(port == Tailcat.qrPort ? VN_KIND_QR : VN_KIND_SYNC)
        return try await e.dial(address, kind: kind, timeout: timeout)
        #else
        throw ProtocolError.noHub
        #endif
    }

    /// The tailcat dial alone. `address` is a tailcat address; one with an
    /// iroh address inside it is dialed the same (tailcat passes over what
    /// it does not know), as an app from before iroh does.
    func dialTailcat(_ address: String, port: UInt16, timeout: Double = Tailcat.dialTimeout) async throws -> FramedConnection {
        #if canImport(CTailcat)
        guard !disabled else { throw ProtocolError.noHub }
        // From a code or another device: only what a device's server could
        // have made goes to tailcat.
        guard let relays = TailcatAddress.hosts(address) else {
            Log.net("tailcat: address refused")
            throw ProtocolError.noHub
        }
        for host in relays where !(await Tailcat.knownRelay(host)) {
            Log.net("tailcat: address refused (its relay is not one of the map's)")
            throw ProtocolError.noHub
        }
        guard !Task.isCancelled else { throw ProtocolError.cancelled }
        var config: JSON = ["address": address]
        if !Tailcat.derpMapURL.isEmpty { config["derp_map_url"] = Tailcat.derpMapURL }
        let json = String(decoding: try Wire.json(config), as: UTF8.self)
        let token = try TC.Token(seconds: timeout)
        defer { token.close() }
        let end = Date().addingTimeInterval(timeout)
        let result: Result<(UInt64, UInt64), Error> = await withTaskCancellationHandler {
            await TC.blocking { () -> Result<(UInt64, UInt64), Error> in
                var client: UInt64 = 0
                do {
                    try json.withCString { c in try TC.check { tc_client_new(UnsafeMutablePointer(mutating: c), &client, $0) } }
                    var conn: UInt64 = 0
                    // tailcat waits 10 s for the host's answer whatever the time given. The relay
                    // connection that a first try opened stays up in this client, so on a slow
                    // network (a plane's: a second or more a round trip) the next try can get through.
                    while true {
                        do {
                            try TC.check { tc_client_dial(client, token.handle, port, Int32(TC_TCP), &conn, $0) }
                            break
                        } catch let f as TC.Failure where f.status == Int32(TC_TIMEOUT)
                                    && end.timeIntervalSinceNow > Tailcat.retryLeft && !token.isCancelled {
                            Log.net("tailcat: no answer yet; trying again")
                        }
                    }
                    return .success((client, conn))
                } catch {
                    if client != 0 { TC.closeLater(client) }
                    return .failure(error)
                }
            }
        } onCancel: {
            token.cancel()
        }
        switch result {
        case .success(let (client, conn)):
            if Task.isCancelled { TC.close(conn); TC.closeLater(client); throw ProtocolError.cancelled }
            return FramedConnection(stream: TailcatStream(conn: conn, owner: client))
        case .failure(let e):
            Log.net("tailcat: dial failed (\(TC.describe(e)))")
            throw e
        }
        #else
        throw ProtocolError.noHub
        #endif
    }
}

/// A weak reference to an automatic-sync host (unlocked or locked).
final class WeakSyncHost: @unchecked Sendable {
    weak var value: (any SyncHosting)?
    init(_ value: any SyncHosting) { self.value = value }
}

/// A weak reference, for the hosts a node routes to.
final class Weak<T: AnyObject>: @unchecked Sendable {
    weak var value: T?
    init(_ value: T) { self.value = value }
}

#if canImport(CTailcat)
/// The C API's calls, statuses and strings.
enum TC {
    struct Failure: Error, CustomStringConvertible {
        let status: Int32
        let message: String
        var description: String { "tailcat status \(status): \(message)" }
    }

    /// Never logs an address: tailcat's own messages do not echo secrets,
    /// and only the status and that text are shown.
    static func describe(_ e: Error) -> String { (e as? Failure)?.description ?? "\(e)" }

    static func check(_ body: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32) throws {
        var err: UnsafeMutablePointer<CChar>?
        let status = body(&err)
        let text = err.map { String(cString: $0) } ?? ""
        tc_free(err)
        guard status == Int32(TC_OK) else { throw Failure(status: status, message: text) }
    }

    /// A call that returns an allocated string (released here).
    static func string(_ body: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>,
                                UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32) throws -> String {
        var out: UnsafeMutablePointer<CChar>?
        defer { tc_free(out) }
        try check { body(&out, $0) }
        guard let out else { throw Failure(status: -1, message: "no output") }
        return String(cString: out)
    }

    static func info(_ handle: UInt64, _ token: UInt64) throws -> JSON {
        let text = try string { tc_info(handle, token, $0, $1) }
        return try Wire.parse(Data(text.utf8))
    }

    /// Retires a handle; interrupts and waits for its calls.
    static func close(_ handle: UInt64) { _ = tc_close(handle, nil) }

    /// `close` on a thread that is never one of the blocked ones.
    static func closeLater(_ handle: UInt64) { teardown.async { close(handle) } }
    private static let teardown = DispatchQueue(label: "vulti.tailcat.teardown")

    /// Runs a blocking call on a thread of its own.
    static func blocking<T>(_ body: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { c in
            let t = Thread { c.resume(returning: body()) }
            t.name = "vulti.tailcat.call"
            t.start()
        }
    }

    /// A deadline and a way to cancel; closed when done.
    final class Token: @unchecked Sendable {
        let handle: UInt64
        init(seconds: Double) throws {
            var h: UInt64 = 0
            try TC.check { tc_token_new(Int64(seconds * 1_000_000_000), &h, $0) }
            handle = h
        }
        private let flag = NSLock()
        private var cancelledNow = false
        var isCancelled: Bool { flag.lock(); defer { flag.unlock() }; return cancelledNow }
        func cancel() {
            flag.lock(); cancelledNow = true; flag.unlock()
            _ = tc_token_cancel(handle, nil)
        }
        func close() { _ = tc_close(handle, nil) }
    }
}

/// One tailcat TCP connection as a `ByteStream`. A reader thread fills a
/// buffer; writes go out one at a time, in order, on a queue of their own;
/// closing retires the handle (and the dialing client), which interrupts both.
final class TailcatStream: ByteStream, @unchecked Sendable {
    let viaTailcat = true
    /// Only the dialer can ask tailcat how the connection goes (`watchRoute`);
    /// the accepting side has the dialer's word, from its `ping`s.
    var direct: Bool? { lock.withLock { route } }
    var tellsRoute: Bool { owner != nil }
    func told(direct: Bool) { if owner == nil { lock.withLock { route = direct } } }
    private var route: Bool?
    /// How often the dialer asks: soon after the dial, when the direct
    /// path is usually found, then now and then.
    static let routeChecks: [Double] = [1, 3, 6]
    static let routeEvery: Double = 15
    private let conn: UInt64
    /// The client that dialed it, closed with it (nil: accepted by our server).
    private let owner: UInt64?
    private let lock = NSLock()
    private var buffer = Data()
    private var failure: Error?
    private var waiting: (count: Int, done: OneShot<Data>)?
    private var closed = false
    private let writes = DispatchQueue(label: "vulti.tailcat.write")

    init(conn: UInt64, owner: UInt64?) {
        self.conn = conn
        self.owner = owner
        let t = Thread { [weak self] in self?.readLoop() }
        t.name = "vulti.tailcat.read"
        t.start()
        if let owner { watchRoute(owner) }
    }

    /// Asks tailcat, for as long as the connection lives, whether it goes
    /// direct or through a relay (the same ping also has tailcat look for
    /// a direct path). Never the endpoint itself, in the log or anywhere.
    private func watchRoute(_ client: UInt64) {
        #if canImport(CTailcat)
        let t = Thread { [weak self] in
            var n = 0
            while true {
                Thread.sleep(forTimeInterval: n < Self.routeChecks.count ? Self.routeChecks[n] : Self.routeEvery)
                n += 1
                guard let self, !self.lock.withLock({ self.closed }) else { return }
                guard let token = try? TC.Token(seconds: 5) else { return }
                let text = try? TC.string({ tc_client_disco_ping(client, token.handle, $0, $1) })
                token.close()
                guard let text, let j = try? Wire.parse(Data(text.utf8)) else { continue }
                let now = !((j["endpoint"] as? String) ?? "").isEmpty
                let was: Bool? = self.lock.withLock { let was = self.route; self.route = now; return was }
                if was != now {
                    Log.net("tailcat path: " + (now ? "direct" : "relay \(j["derp_region_code"] as? String ?? "?")")
                        + ", \(Int(((j["latency"] as? Double) ?? 0) * 1000)) ms")
                }
            }
        }
        t.name = "vulti.tailcat.path"
        t.start()
        #endif
    }

    var peerName: String { "tailcat" }

    func start(timeout: Double) async throws {
        if let e = lock.withLock({ failure }) { throw e }
    }

    private func readLoop() {
        let size = 65536
        let buf = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 1)
        defer { buf.deallocate() }
        let conn = self.conn
        while true {
            var n = 0
            var err: UnsafeMutablePointer<CChar>?
            let status = tc_conn_read(conn, 0, buf, size, &n, &err)
            let text = err.map { String(cString: $0) } ?? ""
            tc_free(err)
            let chunk = n > 0 ? Data(bytes: buf, count: n) : Data()
            let stop: Error? = status == Int32(TC_OK) ? nil
                : status == Int32(TC_EOF) ? ProtocolError.closed as Error : TC.Failure(status: status, message: text) as Error
            let ready: (OneShot<Data>, Result<Data, Error>)? = lock.withLock {
                buffer.append(chunk)
                if let stop, failure == nil { failure = stop }
                return takeLocked()
            }
            if let (done, r) = ready { done.complete(r) }
            if stop != nil { return }
        }
    }

    /// The waiting read, if it can complete now. Under `lock`.
    private func takeLocked() -> (OneShot<Data>, Result<Data, Error>)? {
        guard let w = waiting else { return nil }
        if buffer.count >= w.count {
            let out = buffer.prefix(w.count)
            buffer = Data(buffer.dropFirst(w.count))
            waiting = nil
            return (w.done, .success(Data(out)))
        }
        if let failure {
            waiting = nil
            return (w.done, .failure(failure))
        }
        return nil
    }

    func read(_ count: Int) async throws -> Data {
        let done = OneShot<Data>()
        let ready: (OneShot<Data>, Result<Data, Error>)? = lock.withLock {
            waiting = (count, done)
            return takeLocked()
        }
        if let (d, r) = ready { d.complete(r) }
        do {
            return try await done.wait()
        } catch {
            lock.withLock { if waiting?.done === done { waiting = nil } }
            throw error
        }
    }

    func write(_ data: Data, final: Bool, completion: @escaping @Sendable (Error?) -> Void) {
        let conn = self.conn
        writes.async { [weak self] in
            var error: Error?
            data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                var off = 0
                while off < raw.count {
                    var n = 0
                    var err: UnsafeMutablePointer<CChar>?
                    let status = tc_conn_write(conn, 0, UnsafeMutableRawPointer(mutating: raw.baseAddress! + off),
                                               raw.count - off, &n, &err)
                    let text = err.map { String(cString: $0) } ?? ""
                    tc_free(err)
                    off += n
                    if status != Int32(TC_OK) { error = TC.Failure(status: status, message: text); return }
                    if n == 0 { error = ProtocolError.closed; return }
                }
            }
            completion(error)
            if final {
                DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { self?.cancel() }
            }
        }
    }

    func cancel() {
        let (was, w): (Bool, OneShot<Data>?) = lock.withLock {
            let was = closed
            closed = true
            if failure == nil { failure = ProtocolError.closed }
            let w = waiting?.done
            waiting = nil
            return (was, w)
        }
        w?.fail(ProtocolError.closed)
        guard !was else { return }
        TC.closeLater(conn)
        if let owner { TC.closeLater(owner) }
    }

    deinit {
        if !closed {
            TC.closeLater(conn)
            if let owner { TC.closeLater(owner) }
        }
    }
}
#endif
