// ocr <folder>: the words of every png, one line each: file | text | text
import AppKit
import Vision
let d = CommandLine.arguments[1]
for f in try! FileManager.default.contentsOfDirectory(atPath: d).filter({ $0.hasSuffix(".png") }).sorted() {
    let i = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: d + "/" + f)))!.cgImage!
    let q = VNRecognizeTextRequest(); q.recognitionLevel = .accurate; q.usesLanguageCorrection = false; try! VNImageRequestHandler(cgImage: i).perform([q])
    let b = (q.results ?? []).filter { $0.boundingBox.minY > 0.03 && $0.boundingBox.maxY < 0.94 }.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
    print(f + " | " + b.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | "))
}
