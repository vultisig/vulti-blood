# Queue entry 17, the build only: main for a real iPhone, development-signed, NOT installed (device-build-1) — DRAFT

2026-12-30. Mac (arm64), Xcode 27.2, iOS 27.2 SDK, XcodeGen 2.49.0 (already here). Main at **8935479c**. Compiler `blood 0.0.25
(#54359f13)`, fork f81cf33e; std store made from fork commit f29d7ce1 (the same `libapp.a` bytes came out with the
coordinator's `std-cab85ffb9` in the simulator build, see `first-page-1.md`). Nothing committed or pushed. **Nothing was
installed, started or read on the phone; no `devicectl` call was made.** Files: `device-build-1/`.

## In short

- Built and signed: `<scratch>/e15/devbuild/VultiBlood.app`, `org.vulti.blood`, **version 26.6 build 42**, with
  `VultiAutoFill.appex`, `VultiShare.appex` and `VultiFill.framework` inside. `codesign --verify --deep --strict`: **passes**
  ("valid on disk", "satisfies its Designated Requirement").
- Signed with what was already on this Mac: the team's valid "Apple Development" identity and three Xcode-managed iOS profiles
  found in `~/Library/Developer/Xcode/UserData/Provisioning Profiles`. No `-allowProvisioningUpdates`, nothing registered, no
  call to Apple's developer services: Xcode built WITHOUT signing, and `codesign` signed a copy by hand, offline.
- **Three things to know before it replaces the app on the phone** (26.45 build 4420), below.

## How the app on the phone was made, as far as the repository says

Main has no line with "26.45" or "4420" and no report of that install. What main has for a phone is `ios/lab`
(`project.sh` makes an Xcode project with XcodeGen: `CODE_SIGN_STYLE: Automatic`, team 243DQ8379V; its README: "It does not
provision, sign or install the app"; then "Run" in Xcode). The profiles on this Mac are Xcode-managed ones made on 29 December
for exactly the lab's three ids, so the other agent's build went this way. I took the same project and left the signing to
`codesign`, so that Xcode had no reason to talk to Apple.

## Steps

```sh
. <env of 0.0.25>; export BLOOD_SRC=<blood-ios-src> VULTI=<vulti-watch, vulti at 3f6bfc16>
nice -n 15 sh ios/lab/project.sh $S/lab                       # exit 0; check-device.sh passed inside it
cd $S/lab/xcode && nice -n 15 xcodebuild -project VultiBlood.xcodeproj -scheme VultiBlood -configuration Release \
    -sdk iphoneos -destination generic/platform=iOS -derivedDataPath $S/lab/dd \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= build      # ** BUILD SUCCEEDED **
# a copy of the product; each profile as embedded.mobileprovision; then, inside out:
codesign --force --timestamp=none --sign <identity> VultiFill.framework
codesign --force --timestamp=none --sign <identity> --entitlements autofill.plist VultiAutoFill.appex
codesign --force --timestamp=none --sign <identity> --entitlements share.plist   VultiShare.appex
codesign --force --timestamp=none --sign <identity> --entitlements app.plist     VultiBlood.app
```

The entitlement files are `ios/lab/*.entitlements` plus what Xcode adds for a development build (`application-identifier`,
`com.apple.developer.team-identifier`, `get-task-allow`): `device-build-1/*.plist`. `codesign` asked for nothing on screen.

Warnings of the Xcode build (`device-build-1/lab-xcodebuild-warnings.txt`), none from `main.m`:

```
metal_mac.m:2969:51, 4746:55, 4864:55, 7428:52: warning: bitwise operation between different enumeration types ('enum CGBitmapInfo' and 'enum CGImageAlphaInfo') [-Wenum-enum-conversion]
appintentsmetadataprocessor: warning: Metadata extraction skipped, no AppIntents.framework dependency found
```

## What is on this Mac for it (read, not changed; `device-build-1/profiles.py` prints this without device ids)

| | |
|---|---|
| Identities | 3 "Apple Development"; one the keychain calls REVOKED; the team's valid one is in every profile below |
| `243DQ8379V.org.vulti.blood` (iOS) | Xcode-managed, expires 2027-12-29, 3 devices; app group `group.org.vulti.blood.shared`, AutoFill provider, keychain `243DQ8379V.*`, `get-task-allow` |
| `…org.vulti.blood.autofill` (iOS) | the same, with the AutoFill provider |
| `…org.vulti.blood.share` (iOS) | the same, without it |
| also there | iOS profiles for `org.vulti.blood.restore` (+ `.autofill`, `.share`) and `org.vulti.phone` (+2); macOS ones. Not used. No watch profile |

## The built app

| | |
|---|---|
| Path | `/private/tmp/claude-501/s/190793729218/scratchpad/e15/devbuild/VultiBlood.app` (scratch: a restart may clear it; the steps above make it again in about two minutes) |
| Id, name | `org.vulti.blood`; display name "Vulti Blood"; CFBundleName "Vulti Blood Screens" |
| Version | **26.6 (42)**, as `ios/lab/project.yml` has it; extensions the same |
| Size | 27,167,009 bytes in files (26,628 KiB on disk). Program `VultiBlood` 19,819,568 (Xcode's Release, not stripped), `VultiFill` 2,325,728, AutoFill 98,400, Share 91,616 |
| SHA-256 of the program | `22f8bd9e47932fcec8d56152dd9ff1eca1d88c732a4b67d57c4d80b2c2026ed8` |
| Minimum iOS, SDK | 17.4; built with 27.2 |
| `codesign --verify --deep --strict` | passes; TeamIdentifier 243DQ8379V on app and both extensions |

Entitlements as signed (`codesign -d --entitlements -`):

| | App | AutoFill | Share |
|---|---|---|---|
| application-identifier | 243DQ8379V.org.vulti.blood | ….autofill | ….share |
| team-identifier | 243DQ8379V | 243DQ8379V | 243DQ8379V |
| application-groups | group.org.vulti.blood.shared | the same | the same |
| keychain-access-groups | 243DQ8379V.org.vulti.blood, 243DQ8379V.org.vulti.blood.shared | 243DQ8379V.org.vulti.blood.shared | 243DQ8379V.org.vulti.blood.shared |
| autofill-credential-provider | true | true | absent |
| get-task-allow | true | true | true |

## Before it goes onto the phone (for the owner and the coordinator)

1. **Its version is below the one installed**: 26.6 (42) against 26.45 (4420). Nothing on main makes 26.45 or 4420, so the
   app on the phone was built from something that is not main, or with numbers set by hand. Whether iOS takes the lower build
   over the higher one without removing the app first was not tried.
2. **Whether main finds that app's vault is unknown.** Main keeps its data under `Library/Application Support/Vulti Blood
   Screens/enclave` and the shared group; `check-device.sh` has a second set of rules for an app named "Vulti Blood". If the
   installed app is of that name, main's build would start as a fresh install beside its data, or show "Vault unavailable".
   Test vault only either way; say which is wanted.
3. **Is the owner's iPhone one of the profile's 3 devices?** Not checked: that needs the phone's id, and I was told not to
   touch the phone. If it is not, the install is refused and a new profile would be needed (the owner's step, not mine).

Also: this is a hand-signed Release build with `get-task-allow`, not Xcode's own Debug "Run"; the shaders compile at the first
start (no metallib in this toolkit pin); `ios/ui_shell/build.sh device` makes another, unsigned app without the extensions
(26.6 build 41, 13,634,360 bytes), which was not signed.

## Not done

Install, launch, anything on the phone. A check of the profile against the phone. A Debug build. An archive. The try-it row.
