# What the App Store asks of the bundles, as files

`privacy.py` is part of every iPhone build; the usage strings are partly so. Nothing here was signed, registered or
uploaded, and no Mac has run it yet. The why is in `reports/production/store-rules.md`.

| File | Goes where | State |
|---|---|---|
| `privacy.py` | writes `PrivacyInfo.xcprivacy` into the iPhone app, each extension and `VultiFill.framework`, from what that very program calls of Apple's list (`ios/ui_shell/build.sh`, `ios/ext/build.sh`, `ios/lab/project.yml`), and stops at a call that is private or has no reason written. The watch app keeps the released app's own manifest and is held to it. **The Mac has none**: Apple asks for it on iOS and watchOS, and the released Mac app has none | `check.sh`: made-up bundles, broken ones among them |
| `ios/en.plist`, `mac/en.plist` | their keys replace the usage strings written by hand in `ios/lab/Info.plist:62-67`, `ios/ui_shell/build.sh:88-95`, `mac/ui-shell/bundle.sh:147-149` ("test vault", "Vulti Blood") | the released app's English; `NSPhotoLibraryAddUsageDescription` is new for the Blood iPhone app |
| `ios/<lang>.lproj/InfoPlist.strings`, `mac/<lang>.lproj/InfoPlist.strings` | beside the bundle's `Info.plist`, ten languages | the released app's translations, by `make.py`; `check.sh VULTI` compares |

Keys that are the owner's answer, not written into any file here:

- `ITSAppUsesNonExemptEncryption`: absent in every plist of the Blood apps. Without it App Store Connect asks at every
  upload. The cryptography is the app's own code (ChaCha20-Poly1305, P-256, P-384, ML-KEM, ML-DSA, TLS 1.3, WireGuard,
  QUIC), so the answer is a legal one.
- `NSHumanReadableCopyright` (Mac): absent in `mac/ui-shell/bundle.sh:124-156`; the holder's name is the owner's.
- Bundle ids, team, groups, versions: `ios/lab/project.yml`, both `build.sh`, `mac/ext/plugins.sh:53-54` write them by hand
  and they disagree (42, 41, 1, 26.6).

Run: `sh apple-store/check.sh [checkout of vultisig/vulti]` (Linux: clang-18, lld-18, llvm-18).
