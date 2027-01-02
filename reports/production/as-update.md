# When the Blood apps take the released app's place (decision 74)

2026-12-30, release session. Today they are separate apps (decision 73, `identifiers.md`). This page is what a
package must carry for each system to treat it as **an update of the released Vulti (26.6 to 26.9)**, what the
owner must give, and what follows. By reading the released repository (`vultisig/vulti` v26.9) and this one;
**nothing of it was built or tried**. The data side (a released store opened in place and left readable for the
released app: the hard rule) is the upgrade session's proof, not shown here.

The switch: `REPLACES_RELEASED=yes` in the release environment, set by the owner alone; without it a release build
refuses every name below (`release/lib.sh`).

| Platform | The system updates only if | From the owner | Not there yet in the Blood tree |
|---|---|---|---|
| iPhone, watch | bundle id `org.vulti.app` (`.autofill`, `.share`, `.watch`), the same team, a higher build number in the same App Store record; group `group.org.vulti.app.shared`, keychain group `<team>.org.vulti.app.shared`, services `org.vulti.app`, `org.vulti.app.shared` to reach the stored keys | the team's distribution certificate and the existing profiles | the watch app, whose lowest watchOS is 10.4 against the released 10.0 (a watch on 10.0 to 10.3 gets no update), and iPhone 17.4; the Secure Enclave keys are bound to the app id and group: same ids, same keys, to be shown on a phone |
| Mac | bundle id `org.vulti.app`, Developer ID of the same team (the keychain's designated requirement names both), group `<team>.org.vulti.shared`, `/Users/Shared/Vulti`, helpers `org.vulti.mcp`, `org.vulti.native-host`, host `com.vulti.host` | Developer ID certificate, profiles | `LSMinimumSystemVersion` is 15.0 against the released 14.0: people on macOS 14 would get no update |
| Android | application id `org.vulti.app`, signed in the same Play App Signing lineage, versionCode above 9 (the released counts 1 to 9) | the upload key of the existing Play app | the AutoFill and passkey services have other class names (`com.vulti.blood.Fill` against `com.vulti.app.VultiAutofillService`): Android keeps the person's choice by component, so **AutoFill would be switched off by the update** until the classes carry the released names; x86-64 (the released bundle has it) |
| Wear | the phone's id, versionCode above 1,000,000,009, arm64-v8a and armeabi-v7a | the same key | armeabi-v7a |
| Windows | an **MSI** with upgrade code `6f3b1d2e-5a41-4c8e-9b77-2f0e8d1c4a90`, per user, a higher version, in `%LOCALAPPDATA%\Programs\Vulti`; data in `%LOCALAPPDATA%\Vulti` | the Authenticode certificate | there is no MSI, only an NSIS installer: it would install beside the released app, not over it. An NSIS installer that first removes the MSI is possible and is not an update in Windows' sense |
| Linux | package `vulti` with a higher version (27.0 is above 26.9), files under `/opt/vulti`, `vulti.desktop`, polkit action `org.vulti.desktop.verify`, `/var/lib/vulti/shared`, the keyring's attributes | the repository's or packages' signing key | every one of these names is a constant in the Linux sources and package files (`vulti-blood`), not yet taken from the environment; arm64 |
| Browser extensions | the same store listings (the stores keep the ids `lpoabb…`, `cdjidh…`, `vulti@vulti.app`), a version above 26.9, host `com.vulti.host` | the store accounts | - |
| Nearby | `_vulti._tcp` (decided for the separate apps too) | - | announced since `vulti-wip/nearby`; run against the released engine on Linux only |

## What follows from it

- An update cannot be taken back by the person on iPhone, Android or the browser stores; on the desktops the
  released installer can be put back. So the hard rule (what the released app stored stays readable by the
  released app) is what protects them, and it has to be shown per platform before the first update goes out.
- The first update should go to a test track only (TestFlight, Play internal testing), on devices that hold a
  copy of a real released store.
- **Android:** since 27.11 `android/ui_shell/apk.sh` builds it with `REPLACES_RELEASED=yes`, the owner's switch. It refused before, as the
  Blood app did not read the vault slots that the released app keeps by a key of its own; it reads them now (`slot_key_tests.blood`), and
  `checks/android/takeover` takes 26.9's place on an Android 16 emulator with test vaults. AutoFill, passkeys and the icon keep the released app's names.
- A build cannot be both: the names are compiled in. The owner chooses per build with `REPLACES_RELEASED`.
- Before that day, in this order: Windows MSI; Linux names from the environment; Android class names; macOS 14.
