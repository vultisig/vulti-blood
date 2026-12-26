# What exists around Blood, 2026-12-26 (read-only survey)

A subagent of the coordinating session read public sources only; nothing was
posted and nobody contacted. Its claims are NOT yet checked by a session of
ours unless a line says so. Upstream dev HEAD read: 2129643 (26 Dec).
Not reachable from here: blood-lang.org, forums, GitHub releases page.

## Upstream, said to be verified by reading the source
- `std/hot.blood`, PRESENT AT TAG v0.0.22: `box_new` / `box_new_shared`
  give an opaque u64 handle from a process-wide slot table (65,536 slots),
  generation-, type- and thread-checked; `try_*` variants return None
  instead of trapping; `box_retire_wipe` wipes on release. C-ABI example:
  `pkg/watch/cabi/ffi.blood`. Undocumented in `docs/guide/ffi.md` (upstream
  issue 5587). This CONTRADICTS `reports/mac/first-pass.md` ("0.0.22 cannot
  hold a handle table"): to be settled by running.
- `tools/blood-swift`: a Swift generator (schema + emitted header -> Swift 6
  wrapper, modulemap, Package.swift, XCFramework); strings, bytes, records,
  enums, optionals, throwing errors, shared handles; polls the trap code
  after each call. Refused: callbacks, non-shared handles, Vec returns.
  No Kotlin generator (`pkg/jni` is hand-written, early).
- Targets (`docs/targets.md`): staticlib only on arm64 Apple and Linux ELF;
  Android arm64 cdylib only (API 28+); Windows x64 experimental, cdylib.
  Two Blood static libraries in one app need `--rt-prefix`.
- `std/crypto/secret.blood` (`Secret<T>`, `Wipe`), `std/crypto/ct.blood`
  (LLVM back end only). No stack or register scrubbing anywhere upstream.
  CI tools: `tools/ctgrind`, `tools/binsec`, `tools/wycheproof`.
- Libraries: `std/json`, `std/crypto` (unaudited), `pkg/` http, tls, quic,
  jwt, cbor, msgpack, secp256k1, objc, jni.
- v0.0.23 tagged f3fc22cb (25 Dec), 1,159 commits after 0.0.22. Said to
  fix: "triangular pair loop miscompiles from v0.0.21/v0.0.22" (issue
  4872), ARM64 SIMD checked-int overflow (5140), blood-swift XCFramework
  modulemap collision (5273). Risks: iOS floor 17.4, cache moves out of
  `.blood/`, some argument forms refused, no stability promise.

## Third parties
- `ngutman/diskpulse` (MIT): Blood staticlib under a SwiftUI app with a
  hand-written export bridge. Read. Closest precedent.
- Seen in READMEs or search only: `erkamyaman/blood-native`,
  `tuancookiez-hub/bone-native` (iOS/Android apps on 0.0.23),
  `robzilla1738/blood-transfusion` (SPAKE2, unaudited), several
  awesome-blood lists.

## To act on
1. Run `std.hot` handles on 0.0.22 from C (Mac session).
2. Compare `tools/blood-swift` with our generator (Mac session).
3. Check our ports against the 4872 miscompile pattern (separate session).
4. Moving to 0.0.23 is a download: the owner's yes is needed.
