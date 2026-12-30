# Vulti Blood download previews

Use test vaults. Keep signing material and artifacts outside the public repository. A preview has its own identity. It cannot update production Vulti.

## Mac

Build the native macOS application and its extensions for the same team and provisioned groups. Check the embedded versions, entitlements, AutoFill registration and signing requirements before packaging. The development image is only for provisioned Macs.

```sh
sh mac/ui-shell/dmg.sh --local "$SIGNED_APP" "$OUT/Vulti-Blood-$VERSION-$BUILD-arm64-local.dmg"
```

For a direct download, sign nested code and the host with Developer ID Application, hardened runtime, secure timestamps and appropriate distribution profiles. Set `VULTI_SECURE_TIMESTAMP=1` for the extension and app bundlers. The following command submits the signed disk image to Apple, waits for notarization, staples the ticket and verifies the result. Use only for a release authorized for submission.

```sh
sh mac/ui-shell/dmg.sh --notarize "$DEVELOPER_ID" "$NOTARY_PROFILE" "$SIGNED_APP" "$OUT/Vulti-$VERSION-$BUILD.dmg"
```

Check Gatekeeper on a clean Mac after downloading the image. Verify every advertised architecture and rehearse a populated upgrade with the existing app identifier, designated requirement, Keychain groups and app group. Keep preview identities separate.

A Mac App Store build needs App Sandbox and a separate App Store distribution upload. Test the container migration, file permissions, networking, AutoFill and helpers under sandbox restrictions before submission. Use the existing macOS version in App Store Connect or add macOS to the existing app if eligible. See [Apple packaging](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution), [App Sandbox](https://developer.apple.com/documentation/security/app-sandbox) and [adding platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/).

## Android

Use the [Android workspace instructions](../android/ui_shell/README.md) to produce an arm64 device library with the same toolkit as the Java host. Set `WORDS`, `VULTI_KEYSTORE`, `VULTI_ALIAS` and `VULTI_STORE_PASS_FILE`. The latter points to a private one-line password file. Set `VULTI_KEY_PASS_FILE` if the key uses another password.

```sh
sh android/ui_shell/apk.sh --sideload "$VERSION" "$BUILD" "$W/libapp.so" "$OUT/Vulti-Blood-Preview-$VERSION-$BUILD-arm64.apk"
```

This produces a non-debuggable package named `com.vulti.blood.preview`. Keep the preview key safe for updates and increase the build number on every release. Verify the certificate fingerprint against the previous build before publishing. Test a clean install and an update on physical hardware. Production updates require the production application ID and compatible signing lineage. See [Android app signing](https://developer.android.com/studio/publish/app-signing).

Create a checksum file in the clean release folder after signing and stapling.

```sh
(cd "$OUT" && shasum -a 256 ./*.dmg ./*.apk > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
```
