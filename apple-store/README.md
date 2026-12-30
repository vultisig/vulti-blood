# What the App Store asks of the bundles, as files

Prepared, wired into no build and tried on no Mac: nothing here was signed, registered or uploaded. The why is in
`reports/production/store-rules.md`.

| File | Goes where | State |
|---|---|---|
| `ios/PrivacyInfo.xcprivacy`, `mac/PrivacyInfo.xcprivacy` | the root of the iPhone app and of each extension (`ios/ui_shell/build.sh`, `ios/ext/build.sh`, `ios/lab/project.yml` as a resource of all three targets); `Contents/Resources` of the Mac app and its extensions (`mac/ui-shell/bundle.sh`, `mac/ext/plugins.sh`) | `check.sh` compares each with its platform's calls; a broken copy is caught. When the iPhone's `NSUserDefaults` calls leave `ios/ui_shell/main.m` (branch `vulti-wip/ios-first-page`) the check turns red until the iPhone manifest drops UserDefaults: no other iPhone caller was found (CFPreferences in `blood/ui_shell/settings.blood` is not in the iPhone library, by the shell session's symbol search of a build; its `@target(os: "macos")` does not show that, being true on iOS too) |
| `ios/en.plist`, `mac/en.plist` | their keys replace the usage strings written by hand in `ios/lab/Info.plist:62-67`, `ios/ui_shell/build.sh:88-95`, `mac/ui-shell/bundle.sh:147-149` ("test vault", "Vulti Blood") | the released app's English; `NSPhotoLibraryAddUsageDescription` is new for the Blood iPhone app |
| `ios/<lang>.lproj/InfoPlist.strings`, `mac/<lang>.lproj/InfoPlist.strings` | beside the bundle's `Info.plist`, ten languages | the released app's translations, by `make.py`; `check.sh VULTI` compares |

Keys by decision 74 (the released app's answers), in `ios/keys.plist` and `mac/keys.plist`, to merge into the bundles' `Info.plist`:

- `ITSAppUsesNonExemptEncryption` false: iPhone app (and the watch, which has it already as the released target).
- `NSHumanReadableCopyright` "© 2026 The Vulti contributors": Mac app.

Still by hand and not settled here:

- Bundle ids, team, groups, versions: `ios/lab/project.yml`, both `build.sh`, `mac/ext/plugins.sh:53-54` write them by hand
  and they disagree (42, 41, 1, 26.6).

Run: `sh apple-store/check.sh [checkout of vultisig/vulti]`.
