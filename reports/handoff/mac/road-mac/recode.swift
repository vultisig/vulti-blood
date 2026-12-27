// recode.swift DIR LIMIT: each DIR/raw/N.png the Swift app saved is read as that app reads one (CIDetector) and its text handed on as DIR/N.png, for the walk's stand-in reader. Nothing is printed but sizes.
import CoreImage
import Foundation
let d = URL(fileURLWithPath: CommandLine.arguments[1]), end = Date().addingTimeInterval(Double(CommandLine.arguments[2])!)
let reader = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])!
while Date() < end {
    for f in (try? FileManager.default.contentsOfDirectory(at: d.appendingPathComponent("raw"), includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "png" {
        guard let i = CIImage(contentsOf: f), let t = reader.features(in: i).compactMap({ ($0 as? CIQRCodeFeature)?.messageString }).first else { print(f.lastPathComponent, "no code"); try? FileManager.default.removeItem(at: f); continue }
        try? (Data("RECODED:".utf8) + Data(t.utf8)).write(to: d.appendingPathComponent(f.lastPathComponent), options: .atomic)
        try? FileManager.default.removeItem(at: f); print(f.lastPathComponent, t.utf8.count, "characters"); fflush(stdout)
    }
    usleep(20000)
}
