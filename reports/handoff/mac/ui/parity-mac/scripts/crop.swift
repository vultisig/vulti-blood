import AppKit
let a = CommandLine.arguments, n = a[3...6].map { Int(Double($0)! * 2) }
let i = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
try! NSBitmapImageRep(cgImage: i.cropping(to: CGRect(x: n[0], y: n[1], width: n[2], height: n[3]))!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
