# Vulti Blood for a test iPhone

The app, AutoFill and Share targets use the org.vulti.blood identifiers and the test app group. Use test vaults only. The project generator builds the device libraries and writes a local Xcode project. It does not provision, sign or install the app.

Use Xcode with the iOS 26.2 SDK or later, XcodeGen, Python 3 and the Blood compiler of `release/pins`. `scripts/test-now/iphone.sh` builds that compiler and does all of this in one go. By hand: set BLOOD_SRC to a local clone of vultisig/blood containing the toolkit commit of `release/pins`, BLOOD_STD_STORE to the standard store built from the compiler's own commit, and VULTI to the reference checkout containing i18n/words and apple. Keep those checkouts available while using the generated project.

From the root of vulti-blood, choose a new output directory outside the repository.

```sh
sh ios/lab/project.sh "$HOME/VultiLabBuild"
open "$HOME/VultiLabBuild/xcode/VultiBlood.xcodeproj"
```

Select the VultiBlood scheme. Device deployment requires development signing for all three targets. Regenerate in a fresh output directory after changing Blood sources or updating the toolkit. Xcode compiles the native sources and links the generated Blood libraries.

### Updating an installed iPhone

Regenerate the project from the current checkout before building. The generator and Xcode check the app and extensions against the installed Vulti Blood identity. The project reads its version from `release/version`. No private naming patch is needed.

`VB_TRIAL=upgrade` makes the rehearsal of the update from the released app instead: "Vulti Upgrade Test", `org.vulti.blood.upgrade`, with its own folder, groups and Keychain services (`reports/upgrade/in-place-on-devices.md`). `project.sh` writes each build's names into its copies of the files here by `release/names.py`; no name is written by hand twice. `checks/upgrade/phone_names_test.py` holds both on Linux.

Keep the device folder at `Library/Application Support/Vulti Blood` and its Keychain service at `org.vulti.blood`. The simulator keeps its separate test folder. Signing checks alone cannot detect a different folder or service. A change to either requires an explicit migration.

Run the update regression check against a generated project with `python3 ios/lab/test-update.py "$HOME/VultiLabBuild"`. It alters only temporary copies and never connects to a phone.

### Two rights that only some builds have

`names.py` writes them into the copies of `App.entitlements` and `Info.plist`; `sh ios/lab/rights.sh` checks which build gets what, without Xcode. The profile of the app's id has to have each.

- **The links of vulti.org/c** (Associated Domains): only under the released name. The site's file names that app alone, and with it the Camera app opens Vulti at a code.
- **Joining a Wi-Fi network** (Hotspot Configuration): under the released name; for another id with `VB_WIFI_RIGHT=yes`, once its App ID has the capability. Without it the app has no Join.

### With the Apple Watch app

Run `watch/drop-in.sh` on a vultisig/vulti checkout at v26.9 with the target `watchos-arm64`, then give that checkout as `VULTI_WATCH`. The project has a fourth target then, VultiWatch, which needs signing and a profile too. `sh ios/lab/check.sh VULTI` checks the project without building it (reports/ios/watch-phone.md).
