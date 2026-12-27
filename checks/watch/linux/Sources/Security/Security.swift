// What Identity.swift and Wire.swift name of Apple's Security. No keychain: every item is missing and no write is taken.
import Foundation

public typealias OSStatus = Int32
public typealias CFDictionary = [String: Any]
public typealias CFTypeRef = Any
public typealias CFString = String
public struct SecAccessControl: Sendable {}
public struct SecAccessControlCreateFlags: Sendable { public static let privateKeyUsage = SecAccessControlCreateFlags() }
public func SecAccessControlCreateWithFlags(_: Any?, _: CFString, _: SecAccessControlCreateFlags, _: Any?) -> SecAccessControl? { nil }

public let errSecSuccess: OSStatus = 0, errSecItemNotFound: OSStatus = -25300, errSecMissingEntitlement: OSStatus = -34018, errSecNotAvailable: OSStatus = -25291
nonisolated(unsafe) public let kCFBooleanFalse: Any? = false
public let kSecClass = "class", kSecClassGenericPassword = "genp", kSecAttrService = "svce", kSecAttrAccount = "acct", kSecAttrSynchronizable = "sync"
public let kSecAttrAccessGroup = "agrp", kSecReturnData = "r_Data", kSecMatchLimit = "m_Limit", kSecMatchLimitOne = "m_LimitOne", kSecReturnAttributes = "r_Attributes"
public let kSecAttrCreationDate = "cdat", kSecValueData = "v_Data", kSecAttrAccessible = "pdmn"
public let kSecAttrAccessibleWhenUnlockedThisDeviceOnly = "aku", kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly = "akpu"
public func SecItemCopyMatching(_: CFDictionary, _: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus { errSecItemNotFound }
public func SecItemAdd(_: CFDictionary, _: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus { errSecNotAvailable }
public func SecItemUpdate(_: CFDictionary, _: CFDictionary) -> OSStatus { errSecItemNotFound }
@discardableResult public func SecItemDelete(_: CFDictionary) -> OSStatus { errSecItemNotFound }
nonisolated(unsafe) public let kSecRandomDefault: Any? = nil
public func SecRandomCopyBytes(_: Any?, _ n: Int, _ p: UnsafeMutableRawPointer) -> OSStatus {
    var g = SystemRandomNumberGenerator()
    for i in 0..<n { p.storeBytes(of: g.next(), toByteOffset: i, as: UInt8.self) }
    return errSecSuccess
}
