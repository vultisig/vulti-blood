Title: [tls] Verify server certificates on iOS: `TrustStore.system()` has no roots there
Labels: enhancement

**Problem**
`ios-arm64` and `ios-sim-arm64` are listed targets (docs/targets.md), but a TLS client cannot use the system's trust there. iOS shares the Darwin tag with macOS, so `TlsRoots.Live` takes the macOS path (std/sys/tls_roots.blood), which loads `SecTrustSettingsCopyCertificates` and `SecTrustSettingsCopyTrustSettings` (std/sys/darwin_tls_roots.blood). Those are macOS-only, so the lookup fails and `TrustStore.system()` ends in `ENOSYS, "macos keychain"`. Read at dev 50368496; NOT YET RUN on a simulator or device (this line is replaced by the observed error before posting).

iOS has no public call that lists the system's roots, so `system_roots()` cannot be filled there: an app can only ask the system to judge a chain.

**Proposed behavior**
On iOS, let the platform judge the server's chain, through the hook #372 describes, with `SecTrustEvaluateWithError`. Until then, a line in the `TlsRoots` docs that system trust is unavailable on iOS.

**Alternatives**
A bundled root list through `RootSource.Pem` or a custom `TlsRoots` layer: it goes stale and ignores roots the user or an administrator added or distrusted. Handing the chain to app code, which `ClientConfig` has no hook for today.

Only iOS was looked at; Catalyst, tvOS, visionOS and watchOS share the tag and were not checked.
