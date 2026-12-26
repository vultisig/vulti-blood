// For the `keychain-put` and `keychain-get` probes only, never part of an app: the queries of Vulti's Swift
// (apple/Shared/Core/Identity.swift, `KeychainStore`), on the probe's own test item.
//   swiftc keychain-swift.swift -o keychain-swift && ./keychain-swift put|get|clean [GROUP]
import Foundation
import Security

let what = CommandLine.arguments.dropFirst().first ?? ""
let group = CommandLine.arguments.dropFirst(2).first
let value = Data([0, 1, 254, 255])

func base(_ dataProtection: Bool) -> [String: Any] {
    var q: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "org.vulti.blood.probe",
        kSecAttrAccount as String: "cross",
        kSecAttrSynchronizable as String: kCFBooleanFalse!,
    ]
    if let group, dataProtection { q[kSecAttrAccessGroup as String] = group }
    if dataProtection { q[kSecUseDataProtectionKeychain as String] = true }
    return q
}

switch what {
case "put":
    for dp in [true, false] { SecItemDelete(base(dp) as CFDictionary) }   // a refusal shows in the add below, as -25299
    var last: OSStatus = errSecSuccess
    for dp in [true, false] {
        var q = base(dp)
        q[kSecValueData as String] = value
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        last = SecItemAdd(q as CFDictionary, nil)
        if last == errSecSuccess { print("Swift wrote an item: yes\(dp ? "" : ", in the login keychain (no entitlement)")"); exit(0) }
        if last != errSecMissingEntitlement { break }
    }
    print("Swift wrote an item: no (\(last))")
case "get":
    var last: OSStatus = errSecItemNotFound
    for dp in [true, false] {
        var q = base(dp)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        last = SecItemCopyMatching(q as CFDictionary, &out)
        if last == errSecSuccess, let d = out as? Data { print("Swift reads the item, and it is the same: \(d == value ? "yes" : "no")"); exit(0) }
    }
    print("Swift reads the item: no (\(last))")
case "clean":
    let said = [true, false].map { SecItemDelete(base($0) as CFDictionary) }
    let bad = said.first { $0 != errSecSuccess && $0 != errSecItemNotFound && $0 != errSecMissingEntitlement }
    print("Swift deleted the item: \(bad.map { "no (\($0)), and it is still there" } ?? (said.contains(errSecSuccess) ? "yes" : "there was none"))")
default: print("put, get or clean")
}
