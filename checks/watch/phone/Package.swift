// swift-tools-version:6.0
// The phone's engine in Blood against the released watch app's own Swift, on Linux: ../run-phone.sh puts the files together.
// The watch is there twice: on UniFFI's Swift and the Rust library, as released, and on the drop-in and Blood.
import PackageDescription

let old: [SwiftSetting] = [.swiftLanguageMode(.v5), .unsafeFlags(["-suppress-warnings"])]
let apple: [Target.Dependency] = ["CryptoKit", "Security", "Network", "os", "BloodPhone"]
let package = Package(
    name: "Wrist",
    dependencies: [.package(path: "swift-crypto")],
    targets: [
        .target(name: "CryptoKit", dependencies: ["Security", .product(name: "Crypto", package: "swift-crypto")], swiftSettings: old),
        .target(name: "Security", swiftSettings: old),
        .target(name: "Network", swiftSettings: old),
        .target(name: "os", swiftSettings: old),
        .systemLibrary(name: "vulti_ffiFFI"),
        .systemLibrary(name: "rust_ffiFFI"),
        .target(name: "BloodPhone", dependencies: ["vulti_ffiFFI", "os", "CryptoKit", .product(name: "Crypto", package: "swift-crypto")], swiftSettings: old),
        .executableTarget(name: "WristRust", dependencies: apple + ["rust_ffiFFI"], swiftSettings: old),
        .executableTarget(name: "WristBlood", dependencies: apple + ["vulti_ffiFFI"], swiftSettings: old),
    ]
)
