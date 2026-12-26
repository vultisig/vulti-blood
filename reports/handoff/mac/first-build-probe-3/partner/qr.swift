import CoreImage; import AppKit
// qr IN OUT: reads the code in a picture, draws it again clean. Says only the length.
let a=CommandLine.arguments; let im=CIImage(contentsOf: URL(fileURLWithPath:a[1]))!.transformed(by:.init(scaleX:3,y:3))
let d=CIDetector(ofType:CIDetectorTypeQRCode,context:nil,options:[CIDetectorAccuracy:CIDetectorAccuracyHigh])!
guard let s=d.features(in:im).compactMap({($0 as? CIQRCodeFeature)?.messageString}).first else {print("no code");exit(1)}
let f=CIFilter(name:"CIQRCodeGenerator")!; f.setValue(Data(s.utf8),forKey:"inputMessage"); f.setValue("M",forKey:"inputCorrectionLevel")
let o=f.outputImage!.transformed(by:.init(scaleX:8,y:8)); let r=NSBitmapImageRep(ciImage:o)
let tmp=a[2]+".part"; try! r.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:tmp)); try! FileManager.default.moveItem(atPath:tmp,toPath:a[2]); print("code read,",s.count,"characters")
