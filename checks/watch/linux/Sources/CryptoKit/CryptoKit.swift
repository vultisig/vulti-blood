// Apple's CryptoKit on Linux: swift-crypto, and a Secure Enclave that is not there.
@_exported import Crypto
import Foundation
import Security

public enum SecureEnclave {
    public static let isAvailable = false
    public struct Absent: Error {}
    public enum P256 { public enum Signing {
        public struct PrivateKey: Sendable {
            public init(dataRepresentation: Data) throws { throw Absent() }
            public init(accessControl: SecAccessControl) throws { throw Absent() }
            public var dataRepresentation: Data { Data() }
            public var publicKey: Crypto.P256.Signing.PublicKey { fatalError("no Secure Enclave") }
            public func signature<D: DataProtocol>(for data: D) throws -> Crypto.P256.Signing.ECDSASignature { throw Absent() }
        }
    } }
}
