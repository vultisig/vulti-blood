// A smoke run, NOT the speed entry (A2): three calls of the watch's that need no phone, made
// through the drop-in wrapper into the Blood library, as a plain program in the watch simulator
// (watch/smoke.sh). It prints lengths and public constants only, never the seed.
import Foundation

@main struct Smoke {
    static func main() {
        let clock = ContinuousClock()
        var seed = Data()
        let first = clock.measure { seed = newPqIdentitySeed() }     // the library is loaded and checked here
        var other = Data()
        let rounds = 1000
        let each = clock.measure { for _ in 0..<rounds { other = newPqIdentitySeed() } }
        let low = cosignerFirstId(), high = cosignerLastId()
        let ok = seed.count == 32 && other.count == 32 && seed != other && low == 6 && high == 15
        print("newPqIdentitySeed: \(seed.count) bytes, two differ: \(seed != other); first call \(first), then \(each / rounds) a call over \(rounds)")
        print("cosignerFirstId \(low), cosignerLastId \(high)")
        print(ok ? "smoke: ok" : "smoke: FAILED")
        exit(ok ? 0 : 1)
    }
}
