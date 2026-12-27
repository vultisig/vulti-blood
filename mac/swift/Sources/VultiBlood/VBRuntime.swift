#if VULTI_BLOOD
// The runtime every generated Vb<module>.swift shares (bindgen/README.md).
// Written by hand; `vbgen swift` copies it.

import Foundation

/// A call that trapped inside a Blood library: a failure of the port,
/// never an answer.
public struct VBTrap: Error, Equatable, Sendable, CustomStringConvertible, CustomReflectable {
    public let function: String
    /// `blood_last_trap_code()`; 0 when the call returned 0 and the library
    /// keeps no trap record (the Rust reference).
    public let code: Int32
    /// The library's words, which can have values of the call in them, secrets too: for a debugger, never to print
    /// or log. Whatever prints the error itself leaves them out.
    public let message: String

    public var description: String { "\(function): trap \(code)" }
    /// What `dump` prints.
    public var customMirror: Mirror { Mirror(self, children: ["function": function, "code": code] as KeyValuePairs<String, Any>, displayStyle: .struct) }
}

/// Every other way a call fails.
public enum VBError: Error, Equatable, Sendable {
    /// The seam's "none" where the schema does not allow for one: invalid input.
    case noResult(function: String)
    /// The result is not framed as the schema says.
    case malformedResult(function: String)
    /// -3, of a library that holds objects: none of the kind has this number (it was ended), or no more can be held.
    case notHeld(function: String)
    /// The result is past `VBLibrary.maxCapacity`.
    case resultTooLarge(function: String)
    /// A byte string or list past the frame's u32 length.
    case inputTooLarge
}

/// The reader ran off the frame, or met a value the schema does not have.
struct VBMalformed: Error {}

@inline(__always)
func vbWipe(_ p: UnsafeMutableRawPointer, _ n: Int) {
    if n > 0 { _ = memset_s(p, n, 0, n) }
}

// MARK: - The library and its call loop

/// One thread's output buffer, and the libraries whose runtime it entered.
private final class VBThread {
    var buffer: UnsafeMutablePointer<UInt8>
    var capacity: Int
    var entered: [Bool] = []
    var leave: [@convention(c) () -> Void] = []

    init(capacity: Int) {
        self.capacity = capacity
        buffer = .allocate(capacity: capacity)
    }

    deinit {
        buffer.deallocate()
        for f in leave { f() }
    }

    func resize(to n: Int) {
        buffer.deallocate()
        buffer = .allocate(capacity: n)
        capacity = n
    }

    private static let key: pthread_key_t = {
        var k = pthread_key_t()
        // Runs when the thread ends.
        let r = pthread_key_create(&k) { Unmanaged<VBThread>.fromOpaque($0).release() }
        precondition(r == 0, "pthread_key_create: \(r)")
        return k
    }()

    @inline(__always)
    static var current: VBThread {
        if let p = pthread_getspecific(key) { return Unmanaged<VBThread>.fromOpaque(p).takeUnretainedValue() }
        let t = VBThread(capacity: VBLibrary.firstCapacity)
        pthread_setspecific(key, Unmanaged.passRetained(t).toOpaque())
        return t
    }
}

/// The library behind one module's C functions.
final class VBLibrary: @unchecked Sendable {
    /// A thread's output buffer at first; four times as much on VB_TOO_SMALL, when the call is made again.
    /// Memory that is never written is never taken, so a generous first size costs nothing.
    static let firstCapacity = 1 << 20
    /// Past this a callee that keeps asking for more is wrong.
    static let maxCapacity = 1 << 30
    /// A buffer that grew past this is given back after the call.
    static let keptCapacity = 4 << 20

    private static let lock = NSLock()
    nonisolated(unsafe) private static var count = 0

    private static func nextIndex() -> Int {
        lock.withLock {
            defer { count += 1 }
            return count
        }
    }

    let module: String
    private let index: Int
    private let trapCode: (@convention(c) () -> Int32)?
    private let trapMessage: (@convention(c) () -> UnsafePointer<CChar>?)?
    private let threadEnter: (@convention(c) () -> Int32)?
    private let threadLeave: (@convention(c) () -> Void)?

    /// Whether the library keeps a trap record (it is a Blood library).
    var reportsTraps: Bool { trapCode != nil }

    /// `anchor` is the address of one of the module's functions. Every Blood
    /// library exports the same `blood_*` names with a record of its own, so
    /// they are looked up in the image `anchor` is in, not by linking.
    init(module: String, anchor: UnsafeRawPointer) {
        self.module = module
        index = Self.nextIndex()
        var info = Dl_info()
        var handle: UnsafeMutableRawPointer?
        let found = dladdr(anchor, &info) != 0
        if found, let name = info.dli_fname { handle = dlopen(name, RTLD_LAZY | RTLD_NOLOAD) }
        func own(_ name: String) -> UnsafeMutableRawPointer? {
            guard let handle, let p = dlsym(handle, name) else { return nil }
            var at = Dl_info()
            // dlsym also searches the image's dependencies.
            return dladdr(p, &at) != 0 && at.dli_fbase == info.dli_fbase ? p : nil
        }
        trapCode = own("blood_last_trap_code").map { unsafeBitCast($0, to: (@convention(c) () -> Int32).self) }
        trapMessage = own("blood_last_trap_msg").map {
            unsafeBitCast($0, to: (@convention(c) () -> UnsafePointer<CChar>?).self)
        }
        threadEnter = own("blood_thread_enter").map { unsafeBitCast($0, to: (@convention(c) () -> Int32).self) }
        threadLeave = own("blood_thread_leave").map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) }
    }

    /// A library linked statically, built with `--rt-prefix vb_<module>` so
    /// that its runtime's names are its own (`vbgen swift --link static`).
    init(
        module: String,
        threadEnter: @escaping @convention(c) () -> Int32,
        threadLeave: @escaping @convention(c) () -> Void,
        trapCode: @escaping @convention(c) () -> Int32,
        trapMessage: @escaping @convention(c) () -> UnsafePointer<CChar>?
    ) {
        self.module = module
        index = Self.nextIndex()
        self.threadEnter = threadEnter
        self.threadLeave = threadLeave
        self.trapCode = trapCode
        self.trapMessage = trapMessage
    }

    nonisolated(unsafe) private static var runtimes: [String: VBLibrary] = [:]

    /// One archive with several modules in it (`vbgen swift --rt-prefix NAME`):
    /// they share a runtime and its trap record, so a thread enters it once.
    static func shared(
        module: String,
        threadEnter: @escaping @convention(c) () -> Int32,
        threadLeave: @escaping @convention(c) () -> Void,
        trapCode: @escaping @convention(c) () -> Int32,
        trapMessage: @escaping @convention(c) () -> UnsafePointer<CChar>?
    ) -> VBLibrary {
        // Outside the lock: `init` takes it too.
        let new = VBLibrary(module: module, threadEnter: threadEnter, threadLeave: threadLeave,
                            trapCode: trapCode, trapMessage: trapMessage)
        return lock.withLock {
            if let there = runtimes[module] { return there }
            runtimes[module] = new
            return new
        }
    }

    private func enter(_ t: VBThread, _ function: String) throws {
        while t.entered.count <= index { t.entered.append(false) }
        if let threadEnter {
            let r = threadEnter()
            if r != 0 { throw VBTrap(function: function, code: r, message: "blood_thread_enter failed") }
            if let threadLeave { t.leave.append(threadLeave) }
        }
        t.entered[index] = true
    }

    /// One seam call: `body(out, out_cap)` with this thread's buffer, again
    /// with a bigger one while it says VB_TOO_SMALL, then `read` on what it
    /// wrote. `nil` for VB_NONE. The buffer is wiped of the result.
    /// `body` and `read` must not make a seam call themselves.
    /// `room`: how long the result may well be, so that the first call has it
    /// (a call that is told VB_TOO_SMALL has done its work for nothing).
    func call<R>(
        _ function: String,
        room: Int = 0,
        _ body: (UnsafeMutablePointer<UInt8>, Int) -> Int32,
        read: (inout VBReader) throws -> R
    ) throws -> R? {
        let t = VBThread.current
        if t.entered.count <= index || !t.entered[index] { try enter(t, function) }
        if t.capacity < room { t.resize(to: min(room, Self.maxCapacity)) }
        while true {
            let n = Int(body(t.buffer, t.capacity))
            let code = trapCode?() ?? 0
            if n == 0 || code != 0 {
                vbWipe(t.buffer, t.capacity)
                let message = code == 0 ? "the call returned 0" : trapMessage?().map { String(cString: $0) } ?? ""
                throw VBTrap(function: function, code: code, message: message)
            }
            if n > 0 {
                guard n <= t.capacity else { throw VBError.malformedResult(function: function) }
                defer {
                    vbWipe(t.buffer, n)
                    if t.capacity > Self.keptCapacity { t.resize(to: Self.firstCapacity) }
                }
                var r = VBReader(UnsafeRawBufferPointer(start: t.buffer, count: n))
                do {
                    let v = try read(&r)
                    try r.finish()
                    return v
                } catch is VBMalformed {
                    throw VBError.malformedResult(function: function)
                }
            }
            if n == -1 { return nil }
            guard n != -3 else { throw VBError.notHeld(function: function) }
            guard n == -2 else { throw VBError.malformedResult(function: function) }
            guard t.capacity < Self.maxCapacity else { throw VBError.resultTooLarge(function: function) }
            t.resize(to: t.capacity * 4)
        }
    }

    /// `call` where VB_NONE is an error.
    @inline(__always)
    func require<R>(
        _ function: String,
        room: Int = 0,
        _ body: (UnsafeMutablePointer<UInt8>, Int) -> Int32,
        read: (inout VBReader) throws -> R
    ) throws -> R {
        guard let r = try call(function, room: room, body, read: read) else { throw VBError.noResult(function: function) }
        return r
    }
}

// MARK: - Input slices

/// A string's UTF-8, or no bytes for `nil`.
@inline(__always)
func vbSlice<R>(_ s: String?, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    guard var s else { return try body(nil, 0) }
    return try s.withUTF8 { try body($0.baseAddress, $0.count) }
}

@inline(__always)
func vbSlice<R>(_ d: Data?, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    guard let d else { return try body(nil, 0) }
    return try d.withUnsafeBytes { try body($0.bindMemory(to: UInt8.self).baseAddress, $0.count) }
}

@inline(__always)
func vbSlice<R>(_ f: VBFrame, _ body: (UnsafePointer<UInt8>?, Int) throws -> R) rethrows -> R {
    try withExtendedLifetime(f) { try body(UnsafePointer(f.bytes), f.count) }
}

// MARK: - Framing

/// Writes the seam's framing: the twin of vb-kit's `Frame`. Its memory is
/// wiped when it grows and when it goes.
final class VBFrame {
    fileprivate(set) var bytes: UnsafeMutablePointer<UInt8>
    fileprivate(set) var count = 0
    private var capacity: Int

    init(capacity: Int = 256) {
        self.capacity = capacity
        bytes = .allocate(capacity: capacity)
    }

    deinit {
        vbWipe(bytes, count)
        bytes.deallocate()
    }

    var data: Data { Data(bytes: bytes, count: count) }

    /// The bytes written so far, handed over without a copy: they are wiped
    /// when the last `Data` that shares them goes. The frame is empty after.
    func handOver() -> Data {
        let n = count, room = capacity
        let d = Data(bytesNoCopy: bytes, count: n, deallocator: .custom { p, _ in
            vbWipe(p, n)
            p.deallocate()
        })
        bytes = .allocate(capacity: room)
        count = 0
        return d
    }

    @inline(__always)
    private func room(_ n: Int) -> UnsafeMutableRawPointer {
        if capacity - count < n { grow(n) }
        defer { count += n }
        return UnsafeMutableRawPointer(bytes + count)
    }

    private func grow(_ n: Int) {
        let bigger = max(capacity * 2, count + n)
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: bigger)
        p.update(from: bytes, count: count)
        vbWipe(bytes, count)
        bytes.deallocate()
        bytes = p
        capacity = bigger
    }

    private func integer<T: FixedWidthInteger>(_ v: T) {
        room(MemoryLayout<T>.size).storeBytes(of: v.littleEndian, as: T.self)
    }

    func u8(_ v: UInt8) { integer(v) }
    func u32(_ v: UInt32) { integer(v) }
    func u64(_ v: UInt64) { integer(v) }
    func bool(_ v: Bool) { integer(v ? 1 : 0 as UInt8) }
    func f32(_ v: Float) { integer(v.bitPattern) }
    func f64(_ v: Double) { integer(v.bitPattern) }

    private func length(_ n: Int) throws {
        guard let n = UInt32(exactly: n) else { throw VBError.inputTooLarge }
        u32(n)
    }

    private func raw(_ p: UnsafeRawPointer?, _ n: Int) {
        if n > 0, let p { room(n).copyMemory(from: p, byteCount: n) }
    }

    func string(_ v: String) throws {
        var v = v
        try v.withUTF8 {
            try length($0.count)
            raw($0.baseAddress, $0.count)
        }
    }

    func bytes(_ v: Data) throws {
        try length(v.count)
        restBytes(v)
    }

    func restString(_ v: String) {
        var v = v
        v.withUTF8 { raw($0.baseAddress, $0.count) }
    }

    func restBytes(_ v: Data) { v.withUnsafeBytes { raw($0.baseAddress, $0.count) } }

    func list<T>(_ v: [T], _ item: (T) throws -> Void) throws {
        try length(v.count)
        for x in v { try item(x) }
    }

    /// In whatever order the dictionary has: the other side sorts.
    func map<K, V>(_ v: [K: V], _ item: (K, V) throws -> Void) throws {
        try length(v.count)
        for (k, x) in v { try item(k, x) }
    }

    func optional<T>(_ v: T?, _ item: (T) throws -> Void) throws {
        u8(v == nil ? 0 : 1)
        if let v { try item(v) }
    }
}

/// Reads what `VBFrame` wrote: the twin of vb-kit's `Reader`. Valid only
/// inside the closure it is given to.
struct VBReader {
    private let src: UnsafeRawBufferPointer
    private var at = 0

    init(_ src: UnsafeRawBufferPointer) { self.src = src }

    var remaining: Int { src.count - at }

    func finish() throws { if remaining != 0 { throw VBMalformed() } }

    private mutating func raw(_ n: Int) throws -> UnsafeRawBufferPointer {
        guard n <= remaining else { throw VBMalformed() }
        defer { at += n }
        return UnsafeRawBufferPointer(rebasing: src[at..<at + n])
    }

    private mutating func integer<T: FixedWidthInteger>(_: T.Type) throws -> T {
        T(littleEndian: try raw(MemoryLayout<T>.size).loadUnaligned(as: T.self))
    }

    mutating func u8() throws -> UInt8 { try integer(UInt8.self) }
    mutating func u32() throws -> UInt32 { try integer(UInt32.self) }
    mutating func u64() throws -> UInt64 { try integer(UInt64.self) }
    mutating func f32() throws -> Float { Float(bitPattern: try u32()) }
    mutating func f64() throws -> Double { Double(bitPattern: try u64()) }

    mutating func bool() throws -> Bool {
        let v = try u8()
        guard v <= 1 else { throw VBMalformed() }
        return v == 1
    }

    private func text(_ b: UnsafeRawBufferPointer) throws -> String {
        var s = String(decoding: b, as: UTF8.self)
        // `decoding` repairs what is not UTF-8: then the bytes differ.
        let same = s.withUTF8 { $0.count == b.count && (b.isEmpty || memcmp($0.baseAddress!, b.baseAddress!, b.count) == 0) }
        guard same else { throw VBMalformed() }
        return s
    }

    mutating func string() throws -> String { try text(raw(Int(try u32()))) }
    mutating func bytes() throws -> Data { Data(try raw(Int(try u32()))) }
    mutating func restString() throws -> String { try text(raw(remaining)) }
    mutating func restBytes() throws -> Data { Data(try raw(remaining)) }

    mutating func list<T>(_ item: (inout VBReader) throws -> T) throws -> [T] {
        let n = Int(try u32())
        // An item is at least one byte: a wrong count must not allocate.
        guard n <= remaining else { throw VBMalformed() }
        var v: [T] = []
        v.reserveCapacity(n)
        for _ in 0..<n { v.append(try item(&self)) }
        return v
    }

    /// A key that is there twice is malformed.
    mutating func map<K: Hashable, V>(_ key: (inout VBReader) throws -> K, _ item: (inout VBReader) throws -> V) throws -> [K: V] {
        let n = Int(try u32())
        guard n <= remaining else { throw VBMalformed() }
        var v: [K: V] = [:]
        v.reserveCapacity(n)
        for _ in 0..<n {
            let k = try key(&self)
            guard v.updateValue(try item(&self), forKey: k) == nil else { throw VBMalformed() }
        }
        return v
    }

    mutating func optional<T>(_ item: (inout VBReader) throws -> T) throws -> T? {
        try bool() ? try item(&self) : nil
    }

    /// An optional whose value is there (as zero) even for none.
    mutating func optionalFixed<T>(_ item: (inout VBReader) throws -> T) throws -> T? {
        let some = try bool()
        let v = try item(&self)
        return some ? v : nil
    }
}
#endif
