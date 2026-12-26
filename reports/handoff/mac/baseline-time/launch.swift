// launch PROGRAM ARGS...   Starts it, says when its first window is on the
// screen (the window server's own list, every 2 ms), passes its output
// through and waits for it to end. After VULTI_BENCH_LIMIT + 5 seconds (40 + 5),
// or when it is itself told to stop, it ends it, by its own pid.
import CoreGraphics
import Darwin
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
var argv: [UnsafeMutablePointer<CChar>?] = args.map { strdup($0) } + [nil]
var pid: pid_t = 0
let t0 = DispatchTime.now().uptimeNanoseconds
guard posix_spawn(&pid, args[0], nil, nil, &argv, environ) == 0 else { print("FAILED to start"); exit(1) }
let limit = (Double(ProcessInfo.processInfo.environment["VULTI_BENCH_LIMIT"] ?? "") ?? 40) + 5
for s in [SIGINT, SIGTERM, SIGHUP, SIGQUIT] { signal(s) { _ in kill(pid, SIGKILL); _exit(4) } }
func ms() -> Double { Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6 }
var status: Int32 = 0, seen = false
while true {
    if waitpid(pid, &status, WNOHANG) == pid { break }
    if !seen {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        if list.contains(where: { w in
            w[kCGWindowOwnerPID as String] as? pid_t == pid && (w[kCGWindowLayer as String] as? Int ?? 99) <= 3   // 3: floating, as the driver sets it
                && ((w[kCGWindowBounds as String] as? [String: Any])?["Height"] as? Double ?? 0) > 400
        }) {
            seen = true
            print(String(format: "RESULT\t%@\tlaunch: window on the screen (window server)\t%.2f", ProcessInfo.processInfo.environment["VULTI_BENCH_N"] ?? "0", ms()))
            fflush(stdout)
        }
    }
    if ms() > limit * 1000 { kill(pid, SIGKILL); waitpid(pid, &status, 0); print("FAILED: ended after \(limit) s"); break }
    if getppid() == 1 { kill(pid, SIGKILL); exit(4) }   // its own starter is gone
    usleep(seen ? 50_000 : 2_000)
}
print("exit \(status)")
exit(status == 0 ? 0 : 1)
