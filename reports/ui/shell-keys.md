# Secure Enclave keys without Swift: what differs, and what has to be decided

2026-12-26. For the owner and a cryptographer. **Nothing is decided or changed:** no app code uses `blood/ui_shell/enclave.blood`, and
it has only been compiled. Statements about Apple's interfaces are from memory unless a Swift line is named; the probes check them.

**Decided the same day (decision 36): way A.** Existing keys are opened by a small Swift file, key handling unchanged, which Blood
calls. Security's own keys are not used for existing vaults. 

| Written for it | |
|---|---|
| `mac/ui-shell/keys/DeviceKeys.swift` | makes, opens and uses the keys: the app's own framework calls and access flags, nothing else. It stores and logs nothing |
| `mac/ui-shell/keys/vulti_keys.h` | its C side, five functions |
| `blood/ui_keys` | which key is used, when one is made, and that a stored one is never replaced: the rules of the Swift's three loaders, tested on Linux |
| `mac/ui-shell/keys/real` | for the check: the app's own unchanged Swift makes test keys that this must open, and opens those that this makes |

- **The Swift has never been compiled:** there is no Swift compiler here.
- Software keys go the same way, because an existing device may have one as its fallback.
- **A vault that comes from the Swift app:** `blood/ui_keys/move.blood` moves the quick key and the main vault's files to the shared group, as `MacShared.migrate` does. The old key goes only after the new one was read back the same, and not from the login keychain. The app calls it before it opens the store.
- No cryptographer has read it.

The rest of this page is what the decision was made from.

**Seen on the Mac since** (`reports/handoff/mac/ui/shell-mac.md`): a key kept by the keychain does need the profile (-34018 without it). Security opened a
CryptoKit test key as the same key (way D), and CryptoKit one of Security's. It stays undocumented, and decision 36 stands.

## The question

The app keeps three kinds of Secure Enclave key: identity, quick key, SSH. Each is made by CryptoKit and stored as CryptoKit's
`dataRepresentation`, an encrypted handle, inside an ordinary keychain item. CryptoKit has only a Swift interface. **How shall a
program without Swift keep these keys?**

## What is the same through Security's C functions

| | Swift | Blood, `enclave.blood` |
|---|---|---|
| Kind | P-256 in the Secure Enclave | the same: `kSecAttrTokenIDSecureEnclave`, 256 bits |
| Access, identity | when unlocked, this device only; `.privateKeyUsage` (`Identity.swift:326`) | the same |
| Access, quick and SSH keys | and `.userPresence` (`DeviceKeys.swift:144`, `SshAgent.swift:158`) | the same |
| Signature | ECDSA over SHA-256 of the message, DER | `ECDSASignatureMessageX962SHA256`, DER |
| Key agreement | ECDH, the 32 bytes of the shared secret as they are | `ECDHKeyExchangeStandard`, no derivation |
| Public key | X9.63, 65 bytes | the same |

## What differs

| | Swift today | Security's documented way |
|---|---|---|
| **Where the key's handle is** | in the app's own item (`identity.enclave`, `quickkey.enclave`, `sshkey.…`) | the system keeps the key as an item of its own class, found by a tag |
| **Needs a provisioning profile** | no: the signed build without one made its keys | yes, I expect: such an item is only in the data-protection keychain. Without a profile the answer should be -34018 |
| **Old keys** | | **a key made by one is not opened by the other** in any way Apple documents |
| "Add, never replace" (the incident of 2026-12-20) | `SecItemAdd` refuses a second item | two keys under one tag may both be kept. The rule would have to be written again |
| Copy for the AutoFill extension | the blob is copied to the shared keychain | the key itself must be made in the shared access group |
| User check for several uses | `LAContext` given when the key is opened | `LAContext` given when the key is looked up |

## The ways

| | Same stored form | Swift in the app | State |
|---|---|---|---|
| **A. Keep a few lines of Swift** for these keys, behind a C interface | yes | one small file | not written; the least risk |
| **B. Security's own keys,** kept by the system | no | none | built, for probes only. Every existing install would have to be paired again. The experiment has test vaults only |
| **C. Call CryptoKit from C.** clang can call Swift functions (`swiftcall`), and CryptoKit is a system library with a stable binary interface | yes | none | not written. Undocumented to call this way: the names are compiled ones, the key's size must be asked for at run time. A mistake is a crash or worse, in key handling |
| **D. Give Security the CryptoKit blob** as the token's object id | perhaps | none | a probe asks (`cryptokit`), on a test key. Undocumented even if it works; Apple may change it |

**My recommendation:** A for anything that must open an existing key, B only for a new app that never had the Swift one, and only once
a build has a profile. C and D are not fit to hold a user's only identity key. "No Swift at all" and "existing keys stay" cannot both
be had in a documented way, as far as I know.

## Memory

- The shared secret of a key agreement is copied into a buffer that the caller wipes. The system's own copy (a `CFData`) is released, not wiped. The same holds for each secret read from the keychain. The Swift has the same copies, in `Data`.
- When Blood stores an item, Blood makes no copy: CoreFoundation is given Blood's own buffer. What the keychain service copies is its own.
- A trap ends the whole program. Key handles are then gone with it, but a user check that was given is not closed by us; macOS ends it with the process, I expect.

## Still open

If way B is ever used for new vaults: the rule that a stored key is never replaced needs its own design and tests.
