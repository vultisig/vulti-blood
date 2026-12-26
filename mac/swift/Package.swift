// swift-tools-version:5.9
// WRITTEN AND READ ONLY, NEVER COMPILED (README.md).
//
// Needs the library: mac/blood-ffi/build.sh, which puts libvulti_blood.a in
// <repo>/target/mac. The app does not use this package: its targets compile the
// same files themselves (reports/mac/first-pass.md). It is for the tests.
import Foundation
import PackageDescription

let library = ProcessInfo.processInfo.environment["VB_LIB_DIR"] ?? "\(Context.packageDirectory)/../../target/mac"

let package = Package(
    name: "VultiBlood",
    platforms: [.macOS(.v14)],
    products: [.library(name: "VultiBlood", targets: ["VultiBlood"])],
    targets: [
        .systemLibrary(name: "CVbMac", path: "Sources/CVbMac"),
        .target(
            name: "VultiBlood",
            dependencies: ["CVbMac"],
            swiftSettings: [.define("VULTI_BLOOD")],
            linkerSettings: [.unsafeFlags(["-L\(library)"]), .linkedLibrary("vulti_blood")]
        ),
        .testTarget(name: "VultiBloodTests", dependencies: ["VultiBlood"]),
    ]
)
