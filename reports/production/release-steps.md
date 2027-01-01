# Release steps: the owner's part

2026-12-30, release session. **Nothing here says the apps are ready**: that is `ledger.md`'s to say, and no
cryptographer has reviewed them. This page is what only the owner can do, once the ledger allows it: identifiers,
certificates, signing, notarization, upload, the stores' forms. Agents prepare the packages and never do a step
below. What the build is and how far it runs today: `release.md`.

Every package comes from one command, on a clean checkout of the release commit, and is unsigned:

    sh release/build.sh <platform> <new folder>     # ends with the check; a red check is not a release

## 0. Once, before any build

1. **Decide the names**: `identifiers.md` (one page; proposals in its right column) and the version in
   `release/version`: one number, YY.BUILD (26.64 and up, decision 103), which every build that lands raises by one; the whole number below it, for the systems, is made from it.
2. **Register them** (step 1 of each platform below).
3. **A cryptographer's sign-off**, on `for-the-cryptographer.md` (the coordinator prepares it). Until you set
   `VULTI_REVIEWED=yes` in the release environment, every package's texts keep "an experiment, for test vaults".
   Set it only after the sign-off; nobody else sets it.
4. **Export compliance** (Apple's question, and US rules for a download): the apps carry their own ChaCha20,
   P-256/384, ML-KEM, ML-DSA, TLS 1.3, WireGuard. By decision 74 the answer is the released app's:
   `ITSAppUsesNonExemptEncryption = false` (the file is on `vulti-wip/review-store`, wired into no build yet).
   Open, yours or counsel's: whether "exempt" still holds for cryptography written in the app's own code.
   Also from the released app: copyright "© 2026 The Vulti contributors", Apache 2.0. Closed: the BIP-39 word
   list is MIT (`store-rules.md`).
5. Put the names in a file of your own, outside the repository, and read it before each build:

       export VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host
       export VULTI_TEAM=<team id> VULTI_ANDROID_ID=org.vulti.blood
       export VULTI_CHROME_ID=<from step B2, or - > VULTI_EDGE_ID=<from step B2, or - > VULTI_WINDOWS_UPGRADE_CODE=<a GUID, made once: uuidgen>

Screenshots: `release/capture` says `allowed` for every build named Vulti Blood (decision 90). For the store release, if you say so, one word in
that one file: `blocked`; then build. A build in the released app's place is blocked without it.

No key, password or profile is ever given to a build; signing takes the finished, unsigned package.
The day the Blood apps take the released app's place: `as-update.md`, and `REPLACES_RELEASED=yes` with the released
names in the lines above; never before you say so.
(Android cannot yet: its build refuses, because the vaults of the released app would not be found; `as-update.md`.)

For every store's network and data form: the hosts are in `store-rules.md` section 4; iroh's four relays
(`use1-1`, `usw1-1`, `euc1-1`, `aps1-1` `.relay.n0.iroh.link`, HTTPS 443, run by n0) see addresses, the devices'
public iroh keys and traffic sizes, never contents; iroh is on in every Blood
app, and the privacy text has to say so: `store-rules.md` section 4, "For the privacy text".

## B. Browser extensions (first: the apps need the ids)

Have: accounts at the Chrome Web Store, Microsoft Partner Center (Edge Add-ons), addons.mozilla.org.

1. `sh release/build.sh extensions OUT` → `vulti-blood-chrome-27.0.1.zip`, `-edge-…zip`, `-firefox-…xpi`. **Runs
   today; twice, same bytes; check green.**
2. Upload each as a draft; note the id Chrome and Edge give. Set `VULTI_CHROME_ID`, `VULTI_EDGE_ID`.
3. Forms (the store session's answers, `store-rules.md` "Browser stores"): single purpose "fill and save logins
   from the Vulti app on this computer"; permissions `nativeMessaging`, `activeTab`, `scripting`, `storage`, each
   used; the `https://*/*` host permission needs the written justification from the released extension's store
   notes; remote code: none; data collected: none.
5. The copy of the extension that a desktop app carries in its bundle (loaded unpacked) has a key of its own that fixes
   its id; by the coordinator's decision the private half is **discarded on purpose**: nobody can pack another
   extension under that id, and a store's copy has the store's id. The tree's `mac/ui-shell/extension/key.pub` is such
   a key already (made 2026-12-26, its private half never written down; id `giombcne…`). Nothing for you to keep.
4. Publish only after the desktop apps built with these ids are out: the app's host file allows the copy in its
   bundle and these two ids, no other. The Firefox id is the app's own constant (`vulti-blood@vulti.app`).

## L. Linux (.deb and .rpm, as the released app offers; no store)

Have: a GPG key for the packages, if you sign them; where they are downloaded from.

1. `sh release/build.sh linux-amd64 OUT` → `vulti-blood_27.0-1_amd64.deb`, `vulti-blood-27.0-1.x86_64.rpm`,
   `SHA256SUMS`. **Runs today as a rehearsal; twice, same bytes; check red on one thing** (`release.md`).
2. Sign: `dpkg-sig --sign builder OUT/*.deb` (or a signed apt repository); `rpmsign --addsign OUT/*.rpm`;
   `gpg --detach-sign --armor OUT/SHA256SUMS`.
3. Upload the three files and the signature to the download place.
   arm64: not built yet (the released app ships it).

## W. Windows (installer; download only, as the released app; no Microsoft Store)

Have: an Authenticode certificate (EV, or one with reputation, or Azure Trusted Signing), `signtool` on a PC or
`osslsigncode` on Linux.

1. `sh release/build.sh windows-x64 OUT` and `windows-arm64 OUT` → the unsigned installer, and under `OUT/work`
   the programs inside it. *In work; see `release.md`.*
2. Sign the three programs, rebuild the installer round them, sign the installer (one script, to come:
   `release/owner/windows-sign.sh OUT`), each with
   `signtool sign /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 /n "<certificate subject>" <file>`.
3. Run it once on a clean Windows 11 PC (TPM, Windows Hello: never run on a real PC yet), then upload.
   SmartScreen will warn until the certificate has reputation.

## A. Android (Play: the bundle; and the APK for download)

Have: the Play Console app `org.vulti.blood` with Play App Signing switched on; an upload key in a keystore of
your own (`keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg EC -groupname secp256r1 -validity 9125`).

1. `sh release/build.sh android OUT` → the unsigned `.aab` and `.apk`. *In work; see `release.md`.*
2. Sign: `jarsigner -keystore upload.jks OUT/<name>.aab upload`;
   `apksigner sign --ks upload.jks --ks-key-alias upload --out <name>-signed.apk OUT/<name>.apk`.
3. Upload the `.aab` to an internal test track first. Forms (`store-rules.md` "Google Play"): data safety "Device
   or other IDs, collected and shared, ephemeral", nothing else; no account; target 36; declare the autofill and
   credential-provider services; content rating as the released app's.
4. `https://vulti.org/c` links: add the new app's certificate to the site's `assetlinks.json`, or they open the
   released app only.

## WO. Wear OS (Play: the bundle, in the phone app's listing; and the APK for a test on a watch)

Have: the Android listing of A with its key. The watch app has **the phone app's application id and its key**: only so do the two share a
listing. Its version code is made from the same `release/version`, plus 1,000,000,000.

1. `sh release/build.sh wear OUT` → `watch-unsigned.aab`, `watch-unsigned.apk`, `watch-mapping.txt`, `SHA256SUMS`, `BUILT-WITH`; on a new
   machine `checks/ci/tools.sh` first, then `. /opt/vt-gate/env.sh`. It is the released app's Kotlin (26.9) over the Blood core, arm64-v8a
   only. What has been run and what has not: `watch-wear.md`; **no real watch has run it that we know of.**
2. Sign: `jarsigner -keystore upload.jks OUT/watch-unsigned.aab upload`; for a watch in the hand
   `apksigner sign --ks upload.jks --ks-key-alias upload --out watch.apk OUT/watch-unsigned.apk`, then `adb install -r watch.apk`.
3. First on a watch of your own: the steps in `TEST-NOW.md`, "Wear OS".
4. Play Console: under "Advanced settings", "Form factors", add Wear OS and accept its review; then the `.aab` in the **Wear OS** track, an internal
   test first. Forms: as A's; permissions "Nearby devices" (connect, scan; scan never for location). Keep `watch-mapping.txt`: it reads R8's stack traces.
5. A 32-bit watch (armeabi-v7a, which the released app serves) is offered nothing until a pinned compiler builds for it.

## M. Mac (download, as the released app: Developer ID, notarized .dmg)

Have: a Developer ID Application certificate in the keychain of a Mac; the app id with its groups registered and a
Developer ID provisioning profile for the app and one for the AutoFill extension;
`xcrun notarytool store-credentials vulti-notary --apple-id … --team-id … --password <app-specific>` done once.

1. On the Mac: `sh release/build.sh mac OUT` → `OUT/<name>.app` (signed for that Mac only), `OUT/sign/` (the
   entitlements, the order). *Asked of the Mac agent; not run.*
2. Sign inside out, make the image, notarize, staple, one command:
   `VULTI_SECURE_TIMESTAMP=1 sh release/owner/mac-sign.sh OUT "Developer ID Application: <name> (<team>)" vulti-notary`
   (to come with step 1; it ends with `mac/ui-shell/dmg.sh --notarize`, which submits to Apple and waits).
3. Open the stapled .dmg on another Mac; upload it.
   The Mac App Store is not prepared: the app has no App Sandbox, as the released one.

## I. iPhone and watch (App Store)

Have: on a Mac with Xcode, the team signed in; in App Store Connect a new app record for `org.vulti.blood`;
registered: the app id (AutoFill Credential Provider, App Groups, Keychain Sharing; Associated Domains if
`vulti.org/c` links are wanted), `.autofill`, `.share`, `.watch`, the group `group.org.vulti.blood.shared`.

1. On the Mac: `sh release/build.sh ios OUT` → `OUT/xcode/VultiBlood.xcodeproj` with the app's library, both
   extensions and the words in it. *Asked of the iOS agent; not run. The watch app is not in it yet.*
2. Archive, export and upload, one command:
   `xcodebuild -project OUT/xcode/VultiBlood.xcodeproj -scheme VultiBlood -configuration Release -destination generic/platform=iOS -archivePath OUT/VultiBlood.xcarchive -allowProvisioningUpdates archive && xcodebuild -exportArchive -archivePath OUT/VultiBlood.xcarchive -exportOptionsPlist release/owner/ExportOptions.plist -exportPath OUT/export -allowProvisioningUpdates`
   (`ExportOptions.plist`: method `app-store-connect`, destination `upload`; to come with step 1).
3. The privacy text online first: it must carry the line on iroh's relays (`store-rules.md` section 4, "For the privacy text").
   Forms (`store-rules.md` "Apple"): privacy "Data not collected", no tracking; the privacy manifest and usage
   texts are files on `vulti-wip/review-store` (not wired into the build yet); export compliance from step 0.4;
   the AutoFill and passkey capability; age rating as the released app's; TestFlight before review.

## Not prepared by anyone yet

Linux arm64; a Windows MSI (the released app has MSI and EXE); Android x86-64; Wear OS for 32-bit watches; the watch's arm64_32 slice;
the Safari extension outside the lab's probe; the privacy manifest and usage texts in the Apple builds, and
`THIRD-PARTY-NOTICES.md` with `NOTICE` in every package (both are files on `vulti-wip/review-store`, not on main:
the release builds carry them once it lands, and `checks/notices/check.sh` joins the release check then).
