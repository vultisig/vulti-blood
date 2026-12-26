Title: [tls] Verify server certificates on iOS: `TrustStore.system()` has no roots there
Labels: enhancement

**Problem**
`ios-arm64` and `ios-sim-arm64` are listed targets (docs/targets.md), but a TLS client cannot use the system's trust there. iOS shares the Darwin tag with macOS, so `TlsRoots.Live` takes the macOS path (std/sys/tls_roots.blood), which loads `SecTrustSettingsCopyCertificates` and `SecTrustSettingsCopyTrustSettings` (std/sys/darwin_tls_roots.blood). Those are macOS-only (the iOS SDK has no `SecTrustSettings.h`), so the lookup fails.

Observed in the iOS 27.2 simulator (`ios-sim-arm64`, Xcode 27.2), with a few-line program that calls `TrustStore.system()`, two runs each:

| Compiler, built from source | Simulator | Same program on macOS |
|---|---|---|
| v0.0.23 at f3fc22cb | `Error.Io { fault: macos keychain: Function not implemented }` | 156 roots |
| dev at 47d6856c | `Error.Io { fault: macos keychain: Function not implemented }` | 156 roots |

Not run: the released binary, a device.

iOS has no public call that lists the system's roots, so `system_roots()` cannot be filled there: an app can only ask the system to judge a chain.

**Proposed behavior**
On iOS, let the platform judge the server's chain, through the hook #372 describes, with `SecTrustEvaluateWithError`. Until then, a line in the `TlsRoots` docs that system trust is unavailable on iOS.

**Alternatives**
A bundled root list through `RootSource.Pem` or a custom `TlsRoots` layer: it goes stale and ignores roots the user or an administrator added or distrusted. Handing the chain to app code, which `ClientConfig` has no hook for today.

Only iOS was looked at; Catalyst, tvOS, visionOS and watchOS share the tag and were not checked.
