// swift-tools-version:6.0
// The watch app's own engine on Linux: ../swift.sh puts the app's files, the drop-in and UniFFI's file into a copy
// of this folder and builds it. Apple's modules the files import have stand-ins here; CryptoKit is Apple's swift-crypto.
import PackageDescription

let old: [SwiftSetting] = [.swiftLanguageMode(.v5), .unsafeFlags(["-suppress-warnings"])]
let package = Package(
    name: "WatchTalk",
    dependencies: [.package(path: "swift-crypto")],
    targets: [
        .target(name: "CryptoKit", dependencies: ["Security", .product(name: "Crypto", package: "swift-crypto")], swiftSettings: old),
        .target(name: "Security", swiftSettings: old),
        .target(name: "Network", swiftSettings: old),
        .target(name: "os", swiftSettings: old),
        .systemLibrary(name: "vulti_ffiFFI"),        // Blood's header, under the name the drop-in imports
        .systemLibrary(name: "rust_ffiFFI"),         // UniFFI's header, renamed, so that both cores are in one program
        .target(name: "RustCore", dependencies: ["rust_ffiFFI"], swiftSettings: old),
        .target(name: "RustPhone", dependencies: ["RustCore", .product(name: "Crypto", package: "swift-crypto")], swiftSettings: old),
        .executableTarget(name: "WatchTalk", dependencies: ["CryptoKit", "Security", "Network", "os", "RustPhone", "vulti_ffiFFI"], swiftSettings: old),
        .executableTarget(name: "LeakBlood", dependencies: ["CryptoKit", "Security", "Network", "os", "vulti_ffiFFI"], swiftSettings: old),   // the engine alone: LeakWatch.swift
        .executableTarget(name: "LeakRust", dependencies: ["CryptoKit", "Security", "Network", "os", "rust_ffiFFI"], swiftSettings: old),
        .executableTarget(name: "SpeedBlood", dependencies: ["CryptoKit", "os", "vulti_ffiFFI"], swiftSettings: old),
        .executableTarget(name: "SpeedRust", dependencies: ["CryptoKit", "os", "rust_ffiFFI"], swiftSettings: old),
    ]
)
