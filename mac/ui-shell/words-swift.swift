// The lines that `ui-shell-probe words` prints first, as the Swift app makes them. Nothing personal is in them.
import Foundation

let now = Date(timeIntervalSince1970: 1_798_286_700)
for back in [0.0, 7 * 3600, 200 * 86400] as [Double] {
    let d = now.addingTimeInterval(-back)
    print(d.formatted(date: .abbreviated, time: .omitted))
    print(d.formatted(date: .omitted, time: .shortened))
    print(d.formatted(date: .abbreviated, time: .shortened))
    print(d.formatted(.dateTime.month(.wide).year()))
}
// `.relative` counts from the present, so its moments do too.
for back in [0.0, 59, 3600, 86400, 172800, 1_209_600, 5_184_000, 40_000_000, 5_400, 90, 82_800 + 3_000, 108_000, 604_800, 2_592_000, 29_000_000] as [Double] {
    print(Date().addingTimeInterval(-back).formatted(.relative(presentation: .named)))
}
for n: Int64 in [0, 1, 999, 1000, 2_100_000, 123_456_789_012] { print(ByteCountFormatter.string(fromByteCount: n, countStyle: .file)) }
for l in ["", "de", "fr", "ja", "ar"] { print(1_234_567.formatted(.number.locale(l.isEmpty ? .current : Locale(identifier: l)))) }
print(TimeZone.current.secondsFromGMT(for: now))
