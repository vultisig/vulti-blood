// For the check only: what Vulti's Identity.swift and DeviceKeys.swift, and the device-key part of SshAgent.swift, need from
// the rest of the app. Those files themselves are compiled as they are, from a checkout at 3f6bfc16 (keys/build.sh).
import CryptoKit
import Foundation

enum VultiError: Error { case DeviceKey(reason: String) }
protocol IdentityKeyProvider: AnyObject, Sendable {
    func publicKey() throws -> Data
    func sign(message: Data) throws -> Data
    func pqSeed() throws -> Data
}
protocol DeviceKeyProvider: AnyObject, Sendable { func ecdh(peerPublicKey: Data) throws -> Data }
enum Log { static func net(_ s: String) {} }
func tr(_ en: String, _ values: Any...) -> String { en }
func shown(_ en: String) -> String { en }
func ownIdentity(identity: IdentityKeyProvider) throws -> Data { try identity.publicKey() }
/// 32 random bytes, as the core's.
func newPqIdentitySeed() -> Data { SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) } }
/// The SSH public key blob of a P-256 point, as the core's (`ssh::ecdsa_p256_blob`).
func sshDeviceKey(x963: Data) throws -> Data {
    guard x963.count == 65 else { throw VultiError.DeviceKey(reason: "length") }
    var d = Data()
    for part in [Data("ecdsa-sha2-nistp256".utf8), Data("nistp256".utf8), x963] {
        withUnsafeBytes(of: UInt32(part.count).bigEndian) { d.append(contentsOf: $0) }
        d.append(part)
    }
    return d
}
