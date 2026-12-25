// What apple/Harness/HelpersTest.swift uses of the app and of its harness, as it is there.
import Foundation

struct StorageError: Error { let message: String }

func check(_ ok: Bool, _ what: String) {
    print(ok ? "ok   " : "FAIL ", what)
    if !ok { exit(1) }
}

func eventually(_ seconds: Double = 10, _ cond: () async -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        if await cond() { return true }
        try? await Task.sleep(nanoseconds: 50_000_000)
    }
    return await cond()
}

final class Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var v: T?
    var value: T? { get { lock.withLock { v } } set { lock.withLock { v = newValue } } }
}
