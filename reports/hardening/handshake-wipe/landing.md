# Handshake wipes: landing the hardening

Linux x86-64, rustc 1.100.1, 2026-12-25. Base: `align-core` `3f6bfc16`.
Branch: `vulti-wip/harden-handshake-wipe` in this repo only, tip `800ff81`.

**Keep private until the owner says otherwise: claim (c) is in the released
apps (tags v26.6 and v26.7 have the same three fields; source read, binaries
not examined).**

State: done on Linux; not merged. The Mac list and the owner's points are open.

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
- The dev line of (c) "3 passed" is luck: the test sees the initiator only
  where the stack held nothing there. After commit 2 it fails in dev too.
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

## Suites, branch against base
Same machine, same scripts. The new tests are 2 in `protocol_wipes` and 5 in
`handshake_wipe`: 743 + 2 + 7 = 752.

| Run | Base `3f6bfc16` | Branch `800ff81` |
|---|---|---|
| `cargo test --locked --workspace --no-fail-fast` | 743 passed, **2 failed**, 15 ignored | 752 passed, 0 failed, 15 ignored |
| the same with `--release` | 752 passed, 0 failed, 8 ignored | 759 passed, 0 failed, 8 ignored |
| convergence, `--ignored` | not run | 1 passed |
| fmt, clippy `-D warnings` | not run | clean, clean |
| `suite.sh native`; bindings as CI makes them | exit 0; same as committed | exit 0; same as committed |
| `desktop-on` | 424 tests, 1 failed (F2) | 424 tests, 0 failed |
| `desktop-off` | 424 tests, 0 failed | 424 tests, 1 failed (F2); that class alone after, 9 passed, 3 of 3 |
| `android-on` / `android-off` | 39 / 39, 0 failed | 39 / 39, 0 failed |
| `engine-on`: all / retireddecoy / item | 1494 / 107 / 112 passed | first run 1 of 1494 failed (E1), second 2 failed (E2, F3), third, with nothing beside it, 1494 passed; 107 / 112 passed each time |
| `engine-off`: all / retireddecoy / item | 1 of 1494 failed (E2) / 107 / 112 passed | 1494 / 107 / 112 passed |

The two Rust failures at the base are claims (a) and (b).

None of the other failures looks like the branch's:
- **F2**, "phone 1 set up", after 0.23 to 0.25 s: once on each side here
  (`sharePutsEveryOwnerTicketOnTheMember`, `idsBatchLabelsStatusAndCancel`), and
  known on the base from `reports/handoff/cloud/agent-suites.md`. Cause unknown.
- **F3**, "silent guest", 3,670 ms against a limit of 3,500: known, same file.
- **E2**, "host rebuilt its quick store under the approval it gave for Unlock":
  once on the base, once on the branch.
- **E1**, "ask, locked: A's Send code sends its piece with the ask": once, on
  the branch only. The checks after it passed (the code arrived). The `auto`
  part it is in, run in turn against the two cores with one jar, passed 8 of 8
  on each. Taken for a race in the test; not proven.

Several suites ran beside each other, which makes such failures likelier.
Maven Central answered 429 for about an hour, and one run used a copy of
`suite.sh` without `onnx-stub.sh`; no test ran in those, and they were run
again. Android compiles against the ONNX stand-in; no libtailcat was built.

## CI
- Dev runs catch each issue now (table above), so `suite.sh` was not changed.
- The size tests only guard these two objects. What a *new* secret leaves can
  still differ by profile, so `proposed-ci.patch` (not applied) adds a
  `--release` run of the three wipe test files to `desktop.yml`. It has run on
  Linux x86-64 only; on Windows and arm64 it may show something new.
- A whole release workspace run takes about half an hour on 4 cores: the
  picture-key sweeps, which dev builds skip.

## Not checked
- macOS, arm64, Windows, a device; Swift callers were read only; no published binary.
- Refused handshakes and panics; registers; core dumps or swap as such.
- ML-DSA and ECDSA private keys while signing, on heap or stack.
- `proposed-ssh-nonces.patch` and `proposed-qr-arguments.patch` in release;
  the cost of `proposed-stack.patch` (96 KiB overwritten per call).

## Needs a Mac
On `vulti-wip/harden-handshake-wipe`, on Apple silicon and on Intel:

    cargo test --locked -p vulti-core -p vulti-ffi --test protocol_wipes --test handshake_wipe
    cargo test --locked --release -p vulti-core -p vulti-ffi --test protocol_wipes --test handshake_wipe
    cargo test --locked --release -p vulti-core --test stack_wipe

The first two also at `3f6bfc16` (`protocol_wipes` only) to see whether (a) and
(b) show there. Then the Apple harness unmodified, `VULTI_RUST` on and off
(`reports/alignment/agent-tools.md`, "How to run"): it exercises every Swift
caller above. With `proposed-stack.patch` applied, `--test handshake_stack`,
dev and release, as the 96 KiB was measured on arm64 for other calls.

## For the owner
1. Claim (c) is in released apps. An attacker must already read the process's
   memory, a core dump or swap. When to publish the branch is your call; it
   should not precede a fixed release.
2. `read_offer(qr)` and `SessionResponder::new(qr, ..)` free the code's text
   unwiped (`left` 1, dev). It is the buffer the app hands over.
   `proposed-qr-arguments.patch`: two lines and a test, 1 failed before, 6
   passed after, dev. Not on the branch because it was not asked for.
   `qr_with_vault` and `qr_with_tailcat` take the same text; not measured.
3. The copy `qr()` returns crosses in a UniFFI buffer that is freed unwiped, and
   the app then holds its own text (known: `main-session.md`, finding 5).

## For the owner and a cryptographer
Nothing here is changed on the branch.

### SSH signing nonces (`SshSignSession.nonces`)
In release `finish` changes 1 of the object's 808 bytes: both used FROST nonces
stay (offsets 392 and 424) until the object is freed, and are freed unwiped.
Why it matters more than the handshake: a nonce of a finished signature, with
that signature share, gives the signing share of the key. The share itself
lies in the same object while it lives (`root`), so this adds most after that.
Callers: Apple only (`SshAsks.swift:115`).
`proposed-ssh-nonces.patch` boxes them and adds `sign_share_boxed`, which signs
in place; `sign_share` keeps its signature and its body, and the lending form
stays private so nonces cannot be used twice. Dev only: its size test fails
before (5 passed; 1 failed) and passes after (6 passed); `ssh_tests` 7,
`frost` 7, `protocol_fuzz` 9 and `protocol_model` 4 passed.
Question: is it right that nothing about how nonces are made or used changes?

### What a pairing leaves on the stack
Asked for by the coordinator, after `reports/crypto/pairing.md`. Confirmed.
**Through the bindings, as the apps call it** (`handshake_stack.rs` in the
patch): whole copies in the dead stack below the call, as code's secret /
key the initiator sends with / key the responder sends with:

| Step | Base, dev | Base, release | Branch, dev | Branch, release | With the patch, dev and release |
|---|---|---|---|---|---|
| `SessionInitiator::new` | 9 / 0 / 0 | 5 / 0 / 0 | 5 / 0 / 0 | 3 / 0 / 0 | 0 |
| `SessionResponder::new` | 13 / 0 / 0 | 3 / 0 / 0 | 10 / 0 / 0 | 3 / 0 / 0 | 0 |
| `finish` | 5 / 8 / 8 | 1 / 4 / 3 | 0 / 8 / 8 | 0 / 4 / 3 | 0 |
| `complete` | 5 / 7 / 7 | 1 / 3 / 4 | 0 / 7 / 7 | 0 / 3 / 4 | 0 |
| `seal` | 0 / 1 / 0 | 0 | 0 / 1 / 0 | 0 | 0 |
| `open` | 0 / 1 / 0 | 0 | 0 / 1 / 0 | 0 | 0 |

So the branch does not make the stack side worse, and does not solve it.

**The core alone**, with every secret (`stack_pairing.rs` here; fixed seeds;
copies found, and how far below the caller in release on the branch):

| Call | Secret (bytes) | Base dev / release | Branch dev / release | Depth in bytes |
|---|---|---|---|---|
| `Initiator::new` | code's secret (16) | 2 / 0 | 2 / 0 | |
| | ephemeral scalar (48) | 4 / 3 | 4 / 3 | 232 to 3112 |
| `respond` | code's secret (16) | 4 / 4 | 4 / 5 | 24 to 13360 |
| | ECDH x (48) | 5 / 5 | 5 / 5 | 272 to 13975 |
| | ML-KEM seed (64) | 4 / 3 | 3 / 4 | 368 to 13704 |
| `finish` | key, initiator sends (32) | 5 / 2 | 5 / 2 | 80, 2264 |
| | key, responder sends (32) | 4 / 2 | 3 / 2 | 40, 2224 |
| | ECDH x (48) | 0 / 1 | 0 / 1 | 23159 |
| | ML-KEM shared secret (32) | 0 / 1 | 0 / 1 | 18696 |
| `complete` | key, initiator sends (32) | 1 / 1 | 1 / 1 | 2176 |
| | key, responder sends (32) | 2 / 2 | 2 / 2 | 56, 2216 |
| `seal` then `open` | key, responder sends (32) | 1 / 0 | 1 / 1 | 1424 |

The responder's ephemeral scalar, and the initiator's after `finish`, were
looked for and not found. Counts are lower bounds: the search itself uses the
top few hundred bytes.

**Who writes them** (hardware watchpoints, branch, release, last writer of the
place; `who.sh`, `who.py`):
- `vulti-core` itself, by moving values: `Initiator::new` (the scalar into the
  struct), `Responder::respond` (building and returning the `Responder`: code's
  secret, x, seed), and `Session` returned by value and moved by its caller
  (both keys, in `finish` and `complete`). The caller here was the test; in the
  apps it is `SecureSession::wrap`.
- Dependencies: `primefield` 0.14.0 (the scalar while drawn; x while written
  out as bytes), `libcrux-ml-kem` 0.0.12 (its shared secret, in
  `encapsulate`), `chacha20` 0.9.1 (the key, setting up a cipher in `open`).
- Not attributed: copies less than about 700 bytes below the caller, which the
  tool's own printing wrote over.

**Would `off_the_stack` remove them?** At the pairing functions of the core,
only partly: every deep copy went, but what they return by value was still
left in the caller's frame (`new` 1, `respond` 6, `finish` 4, `complete` 3
copies in release). At the bindings, where only an `Arc` comes back, all of
them: `proposed-stack.patch` wraps the six calls above, unchanged inside, and
makes `off_the_stack` public. Its test fails on the base and on the branch
(1 passed; 1 failed) and passes with it (2 passed), dev and release. It adds
`chacha20poly1305`, already in `Cargo.lock`, as a test dependency.

Severity: as for the heap, for somebody who already reads the process's memory.
With recorded traffic, a session key left there opens that session, which the
handshake's forward secrecy is meant to prevent. The stack is written over by
later work, sooner or later.
Questions: is wrapping at the bindings the place you want, and are 96 KiB
enough there on arm64 and Windows (deepest secret seen here: 25151 bytes)?

## A note on the commits
The assignment asked for the trailer "Co-Authored-By: Claude Fable 5.2". The
commits name Claude Opus 5.6, which made them, as `RULES.md` has it ("the
attribution your own instructions give").

## Summary
1. All three claims reproduce at `3f6bfc16`; (c) also leaves the ephemeral scalar, the shared x-coordinate and the ML-KEM seed.
2. `vulti-wip/harden-handshake-wipe` (`800ff81`, this repo only) has four commits: the self-check, `Responder.pin`, the session objects, the shown code.
3. Each has a test that failed before and passes after, and dev runs catch every one of them now.
4. Nothing changes in primitives, formats, derivations, nonces, parameters or exported signatures; the Kotlin bindings are the same file.
5. Rust: dev 752 passed, 0 failed (base 743 and 2 failed); release 759 passed, 0 failed (base 752); fmt, clippy, convergence clean.
6. Desktop 424, Android 39, engine 1494 / 107 / 112, on and off: a few single failures under load on both sides; those rerun alone on the branch passed.
7. Old and new app paths both use these objects, so released apps are affected and the fix needs no app change.
8. SSH signing nonces have the same fault: measured, proposed patch, not changed.
9. The stack keeps session keys and handshake secrets too, on the base and on the branch: measured, traced to the code that writes them, proposed patch at the bindings leaves none of the ones searched for.
10. Open: macOS and arm64 runs, the CI step, the owner's three points, and the two for a cryptographer.
