// For the `cryptokit` probe only, never part of an app: a TEST key made as Vulti's Swift makes its identity key
// (apple/Shared/Core/Identity.swift, `make`), with its blob and its public key put in two files.
//   swiftc cryptokit-key.swift -o cryptokit-key && ./cryptokit-key BLOB PUBLIC
// The blob is a handle that only this Mac's Secure Enclave can use. Delete both files afterwards.
import CryptoKit
import Foundation

guard CommandLine.arguments.count == 3 else { print("needs two file names"); exit(2) }
print("CryptoKit has a Secure Enclave: \(SecureEnclave.isAvailable ? "yes" : "no")")
do {
    guard let ac = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .privateKeyUsage, nil)
    else { print("access control: no"); exit(1) }
    let key = try SecureEnclave.P256.Signing.PrivateKey(accessControl: ac)
    try key.dataRepresentation.write(to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)
    try key.publicKey.x963Representation.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: .atomic)
    let again = try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: key.dataRepresentation)
    print("CryptoKit opens its own blob: \(again.publicKey.x963Representation == key.publicKey.x963Representation ? "yes" : "no")")
    print("the blob's length: \(key.dataRepresentation.count)")
} catch { print("a test key: no (\((error as NSError).code))"); exit(1) }
