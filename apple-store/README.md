# What the App Store asks of the bundles, as files

`PrivacyInfo.xcprivacy` and the notices are put into every bundle by `put.sh`; `carried.sh APP` looks into a built app, and `scripts/test-now/mac.sh` and
`iphone.sh` stop without them. The rest is prepared and wired into no build. Tried on no Mac yet; nothing here was signed, registered or uploaded. The why is in
`reports/production/store-rules.md`.

| File | Goes where | State |
|---|---|---|
| `PrivacyInfo.xcprivacy` | the root of the iPhone app and of each extension (`ios/ui_shell/build.sh`, `ios/ext/build.sh`, `ios/lab/project.yml` as a resource of all three targets); `Contents/Resources` of the Mac app and its extensions (`mac/ui-shell/bundle.sh`, `mac/ext/plugins.sh`); with `NOTICE` and `THIRD-PARTY-NOTICES.md` beside it. The watch app keeps the released manifest and has the notices in `words/` | `check.sh` compares it with the calls in this repository; a broken copy is caught |
| `ios/en.plist`, `mac/en.plist` | their keys replace the usage strings written by hand in `ios/lab/Info.plist:62-67`, `ios/ui_shell/build.sh:88-95`, `mac/ui-shell/bundle.sh:147-149` ("test vault", "Vulti Blood") | the released app's English; `NSPhotoLibraryAddUsageDescription` is new for the Blood iPhone app |
| `ios/<lang>.lproj/InfoPlist.strings`, `mac/<lang>.lproj/InfoPlist.strings` | beside the bundle's `Info.plist`, ten languages | the released app's translations, by `make.py`; `check.sh VULTI` compares |

Keys that are the owner's answer, not written into any file here:

- `ITSAppUsesNonExemptEncryption`: absent in every plist of the Blood apps. Without it App Store Connect asks at every
  upload. The cryptography is the app's own code (ChaCha20-Poly1305, P-256, P-384, ML-KEM, ML-DSA, TLS 1.3, WireGuard,
  QUIC), so the answer is a legal one.
- `NSHumanReadableCopyright` (Mac): absent in `mac/ui-shell/bundle.sh:124-156`; the holder's name is the owner's.
- Bundle ids, team, groups, versions: `ios/lab/project.yml`, both `build.sh`, `mac/ext/plugins.sh:53-54` write them by hand
  and they disagree (42, 41, 1, 26.6).

Run: `sh apple-store/check.sh [checkout of vultisig/vulti]`.
