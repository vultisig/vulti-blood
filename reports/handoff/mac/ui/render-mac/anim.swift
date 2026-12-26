import SwiftUI
let all: [(String, Animation)] = [("default", .default), ("snappy(duration: 0.2)", .snappy(duration: 0.2)), ("easeOut(duration: 0.2)", .easeOut(duration: 0.2)),
    ("easeInOut(duration: 0.2)", .easeInOut(duration: 0.2)), ("linear(duration: 0.2)", .linear(duration: 0.2)), ("smooth(duration: 0.4)", .smooth(duration: 0.4)), ("smooth", .smooth), ("snappy", .snappy),
    ("spring(response: 0.4, dampingFraction: 0.55)", .spring(response: 0.4, dampingFraction: 0.55))]
for (n, a) in all { print(n, "=>", a, "|", a.base) }
for (n, s) in [("Spring()", Spring()), ("Spring.smooth(0.2)", Spring.smooth(duration: 0.2)), ("Spring.snappy(0.2)", Spring.snappy(duration: 0.2)), ("Spring(response 0.4, ratio 0.55)", Spring(response: 0.4, dampingRatio: 0.55))] {
    print(n, "duration", s.duration, "bounce", s.bounce, "response", s.response, "dampingRatio", s.dampingRatio, "stiffness", s.stiffness, "damping", s.damping, "settling", s.settlingDuration)
}
let c = UnitCurve.easeOut, i = UnitCurve.easeInOut
print("easeOut at .25 .5 .75:", [0.25, 0.5, 0.75].map { c.value(at: $0) }, "easeInOut:", [0.25, 0.5, 0.75].map { i.value(at: $0) })
