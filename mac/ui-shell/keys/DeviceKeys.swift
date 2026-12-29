// The one Swift file of the Blood app (decision 36). It makes, opens and uses the three device keys with the calls of
// Vulti's own Swift at 3f6bfc16 and nothing else:
//   identity   apple/Shared/Core/Identity.swift    EnclaveIdentity, SoftwareIdentity, IdentityLoader.make
//   quick key  apple/Shared/Core/DeviceKeys.swift  EnclaveQuickKey, SoftwareQuickKey, QuickKeyLoader.load
//   SSH key    apple/Shared/Core/SshAgent.swift    EnclaveSshKey, SoftwareSshKey, SshDeviceKeys.create
// Which key is used, kept or never replaced is decided in Blood (blood/ui_keys/keys.blood), as is the keychain.
// The C side is vulti_keys.h.
import CryptoKit
import Foundation
import LocalAuthentication
import Security

private let refused: Int32 = -1, noRoom: Int32 = -2, wrong: Int32 = -3
private let identity: Int32 = 1, quick: Int32 = 2, ssh: Int32 = 3
private let enclave: Int32 = 1, software: Int32 = 2

private func bytes(_ p: UnsafePointer<UInt8>?, _ n: Int32) -> Data? {
    guard let p, n >= 0 else { return nil }
    return Data(bytes: p, count: Int(n))
}

private func give(_ d: some ContiguousBytes, _ out: UnsafeMutablePointer<UInt8>?, _ room: Int32) -> Int32 {
    d.withUnsafeBytes { b in
        guard let out, b.count <= Int(room) else { return noRoom }
        if let from = b.baseAddress { memcpy(out, from, b.count) }
        return Int32(b.count)
    }
}

private func borrowed(_ context: UnsafeRawPointer?) -> LAContext? {
    context.map { Unmanaged<LAContext>.fromOpaque($0).takeUnretainedValue() }
}

/// The access control each kind is made with.
private func access(_ kind: Int32) throws -> SecAccessControl {
    let flags: SecAccessControlCreateFlags = kind == identity ? .privateKeyUsage : [.privateKeyUsage, .userPresence]
    var error: Unmanaged<CFError>?
    guard let ac = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, flags, &error) else {
        throw error!.takeRetainedValue() as Error
    }
    return ac
}

@_cdecl("vulti_keys_enclave")
public func vultiKeysEnclave() -> Int32 { SecureEnclave.isAvailable ? 1 : 0 }

@_cdecl("vulti_keys_make")
public func vultiKeysMake(_ kind: Int32, _ place: Int32, _ out: UnsafeMutablePointer<UInt8>?, _ room: Int32) -> Int32 {
    #if os(iOS) && !targetEnvironment(simulator)
    guard place == enclave else { return refused }
    #endif
    do {
        switch (place, kind) {
        case (enclave, identity):
            let key = try SecureEnclave.P256.Signing.PrivateKey(accessControl: try access(kind))
            // Prove it signs before relying on it.
            _ = try key.signature(for: Data("vulti".utf8))
            return give(key.dataRepresentation, out, room)
        case (enclave, ssh):
            return give(try SecureEnclave.P256.Signing.PrivateKey(accessControl: try access(kind)).dataRepresentation, out, room)
        case (enclave, quick):
            return give(try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: try access(kind)).dataRepresentation, out, room)
        case (software, identity), (software, ssh):
            return give(P256.Signing.PrivateKey().rawRepresentation, out, room)
        case (software, quick):
            return give(P256.KeyAgreement.PrivateKey().rawRepresentation, out, room)
        default: return wrong
        }
    } catch { return refused }
}

@_cdecl("vulti_keys_public")
public func vultiKeysPublic(_ kind: Int32, _ place: Int32, _ stored: UnsafePointer<UInt8>?, _ storedLen: Int32,
                            _ out: UnsafeMutablePointer<UInt8>?, _ room: Int32) -> Int32 {
    #if os(iOS) && !targetEnvironment(simulator)
    guard place == enclave else { return refused }
    #endif
    guard let blob = bytes(stored, storedLen) else { return wrong }
    do {
        switch (place, kind) {
        case (enclave, identity), (enclave, ssh):
            return give(try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob).publicKey.x963Representation, out, room)
        case (enclave, quick):
            return give(try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: blob).publicKey.x963Representation, out, room)
        case (software, identity), (software, ssh):
            return give(try P256.Signing.PrivateKey(rawRepresentation: blob).publicKey.x963Representation, out, room)
        case (software, quick):
            return give(try P256.KeyAgreement.PrivateKey(rawRepresentation: blob).publicKey.x963Representation, out, room)
        default: return wrong
        }
    } catch { return refused }
}

@_cdecl("vulti_keys_sign")
public func vultiKeysSign(_ kind: Int32, _ place: Int32, _ stored: UnsafePointer<UInt8>?, _ storedLen: Int32,
                          _ context: UnsafeRawPointer?, _ message: UnsafePointer<UInt8>?, _ messageLen: Int32,
                          _ out: UnsafeMutablePointer<UInt8>?, _ room: Int32) -> Int32 {
    #if os(iOS) && !targetEnvironment(simulator)
    guard place == enclave else { return refused }
    #endif
    guard let blob = bytes(stored, storedLen), let data = bytes(message, messageLen) else { return wrong }
    do {
        switch (place, kind) {
        case (enclave, identity):
            let key = try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob)
            return give(try key.signature(for: data).derRepresentation, out, room)
        case (enclave, ssh):
            let key = try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: blob, authenticationContext: borrowed(context))
            return give(try key.signature(for: data).derRepresentation, out, room)
        case (software, identity), (software, ssh):
            return give(try P256.Signing.PrivateKey(rawRepresentation: blob).signature(for: data).derRepresentation, out, room)
        default: return wrong
        }
    } catch { return refused }
}

@_cdecl("vulti_keys_agree")
public func vultiKeysAgree(_ place: Int32, _ stored: UnsafePointer<UInt8>?, _ storedLen: Int32, _ context: UnsafeRawPointer?,
                           _ peer: UnsafePointer<UInt8>?, _ peerLen: Int32,
                           _ out: UnsafeMutablePointer<UInt8>?, _ room: Int32) -> Int32 {
    #if os(iOS) && !targetEnvironment(simulator)
    guard place == enclave else { return refused }
    #endif
    guard let blob = bytes(stored, storedLen), let point = bytes(peer, peerLen) else { return wrong }
    do {
        switch place {
        case enclave:
            let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: blob, authenticationContext: borrowed(context))
            let peer = try P256.KeyAgreement.PublicKey(x963Representation: point)
            return give(try key.sharedSecretFromKeyAgreement(with: peer), out, room)
        case software:
            let peer = try P256.KeyAgreement.PublicKey(x963Representation: point)
            return give(try P256.KeyAgreement.PrivateKey(rawRepresentation: blob).sharedSecretFromKeyAgreement(with: peer), out, room)
        default: return wrong
        }
    } catch { return refused }
}
