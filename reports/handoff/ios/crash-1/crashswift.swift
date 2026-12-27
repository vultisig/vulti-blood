// crashswift KIND MODES MARKERFILE     KIND fatal | fatalmsg | oob | nil      MODES plain | handlers
// A Swift process that holds the marked (fake) secret as bytes and as a String, then ends by Swift's own traps.
import Foundation

let a = CommandLine.arguments
guard a.count >= 4, let data = FileManager.default.contents(atPath: a[3]), data.count == 32 else { exit(2) }
if a[2].contains("handlers") {
    for n in [SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT] {
        var s = sigaction()
        s.__sigaction_u.__sa_handler = { n in _exit(n) }
        sigemptyset(&s.sa_mask)
        sigaction(n, &s, nil)
    }
}
let bytes = [UInt8](data)
let text = String(decoding: bytes, as: UTF8.self)
let none: [UInt8]? = a.count > 99 ? bytes : nil
switch a[1] {
case "fatal": fatalError("a fixed message")
case "fatalmsg": fatalError("message with \(text)")        // what the checklist forbids
case "oob": print(bytes[Int(a[1].count) + 40])
case "nil": print(none!.count)
default: break
}
print(text.count)
