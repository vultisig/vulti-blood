# Handshake wipes: landing the hardening

Linux x86-64, rustc 1.100.1, 2026-12-25. Base: `align-core` `3f6bfc16`.
Branch: `vulti-wip/harden-handshake-wipe` in this repo only, tip `800ff81`.

**Keep private until the owner says otherwise: claim (c) is in the released
apps (tags v26.6 and v26.7 have the same three fields; source read, binaries
not examined).**

State: INTERIM. The four commits are pushed; the full suites are running.

## Reproduced at `3f6bfc16`, before any change

| Claim | dev | `--release` |
|---|---|---|
| (a) self-check, line 90 | FAILED, left 0 right 1 | ok |
| (b) "responder", line 130 | FAILED, left 1 right 0 | ok |
| `protocol_wipes` as a whole | 4 passed; 2 failed; 1 ignored | 6 passed; 0 failed; 1 ignored |
| (c) drafted `handshake_wipe.rs` on the unfixed code | 3 passed; 0 failed | 2 passed; 1 failed ("initiator", left 1 right 0) |

- (a) is a test artefact: with only `black_box` added it passes, and with
  `vulti-core` at opt-level 0 the unchanged file passes (6 passed; 0 failed).
- (b) is real: the freed block of 2392 bytes holds the code's secret at
  offset 1440, inside `pin` (offsets 0 to 2032), which is `None`; the live
  secret is at 2224 and is wiped.
- (c) is real, and wider than the drafted test shows. Object bytes before and
  after the call, measured with accessors in a throwaway worktree:

| Object | Bytes | Changed by the call, release | Left in the object afterwards, release |
|---|---|---|---|
| `SessionInitiator`, `finish` | 312 | 1 | code's secret (offset 288), ephemeral P-384 scalar (48) |
| `SessionResponder`, `complete` | 2424 | 1 | code's secret (2256), shared x-coordinate (2312), ML-KEM seed (2360) |
| `SshSignSession`, `finish` | 808 | 1 | hiding nonce (392), binding nonce (424) |

  In dev all of these are gone after the call, but only because the old place
  is overwritten with whatever the stack held.
- Corrections to `README.md`: `Pin` is 2024 bytes (2032 as an `Option`);
  `SshSignSession` is 808 bytes, not 424. What it inferred about the scalar,
  the x-coordinate and the seed is now measured.

## Commits

1. `6ce8ccd` Tests: the wipe tests' own check holds in dev builds too
2. `1e25ff1` Pairing: a waiting responder keeps no room for a pin it has not got
3. `541ba56` Bindings: a finished handshake is wiped where it lies
4. `800ff81` Bindings: the code a session shows is wiped when the session goes

"Before" is the new test on the commit before.

| Commit | Test | Before | After |
|---|---|---|---|
| 1 | the self-check | dev FAILED (left 0) ; release ok | ok, ok |
| 2 | `a_handshake_held_on_the_heap_is_wiped_when_dropped` | dev FAILED (left 1); release ok | ok, ok |
| 2 | `a_waiting_responder_has_no_unwritten_room_for_a_pin` (new) | FAILED in both | ok, ok |
| 3 | `the_sessions_hold_no_handshake_inline` (new) | FAILED in both | ok, ok |
| 3 | `a_finished_handshake_leaves_no_copy_of_the_codes_secret` (new) | dev FAILED ("responder"), release FAILED ("initiator") | ok, ok |
| 3 | `a_handshake_held_on_the_heap_is_wiped_when_finished` (new; "before" calls `finish`/`complete` on the box, as `finish_boxed` did not exist) | FAILED in both ("initiator") | ok, ok |
| 4 | `the_code_shown_is_wiped_with_its_session` (new) | FAILED in both (left 1) | ok, ok |

`protocol_wipes` went from 4 passed; 2 failed to 8 passed; 0 failed in dev;
`handshake_wipe` is 5 passed; 0 failed, dev and release.

### Review of the drafted patches
- Patch 2 split into commits 2 and 3. Its FFI test alone would not have caught
  (c) in dev at the base; the size tests do, in every profile, whatever the
  stack holds. So `cargo test --workspace` in dev now catches each issue.
- `finish` and `complete` keep their signatures and call the same body, which
  is unchanged and now takes `&self`. The object is still used up by the call,
  also when it fails. No primitive, format, derivation, nonce or parameter is
  touched.
- `finish_boxed` and `complete_boxed` are new public functions of the Rust
  crate `vulti-core`, not of the bindings.

## Both app paths use these objects
Read, not run on Apple. The switch chooses `android/vault/src/rust/on` or
`off` (one file each, `RustCore.kt`; neither names a session object) and, in
Swift, `VULTI_RUST` conditions; none is in the files below. So released apps,
with the switch off, run the same Rust handshake, and the fix reaches them
without any Kotlin or Swift change.
- Kotlin: `GuestHost.kt:166` (desktop), and the shared engine, which the
  desktop app compiles too: `AutoSync.kt:685,783,1628,3488`, `Engine.kt`,
  `Cosigner.kt`, `CosignPhone.kt`.
- Swift: `HostServer.swift:25`, `AutoSync.swift:52,2168,2723`, `Setup.swift`,
  `Unlock.swift`, `AddDevice.swift`, `ShareSession.swift`, `Cosigner.swift`,
  `CosignWatch.swift`.
- `GuestHost.kt` and `AutoSync.kt` never close a session object, so its memory
  waits for the garbage collector. Commit 3 therefore also matters before the
  free: the secrets now go at `finish`/`complete`.
- In an automatic sync the code's text is sent in a plain `offer` frame by
  design, so there its secret is no secret; the scalar, x-coordinate and seed
  are.
