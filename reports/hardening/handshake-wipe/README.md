# Handshake secrets left in freed memory (found on Linux, 2026-12-25)

Found by a diagnosing agent of the cloud coordinating session, on Linux
x86-64 (rustc 1.100.1), at `align-core` `3f6bfc16`. Every number here is that
agent's; the coordinator has reproduced only the two test failures. Nothing
is committed to Vulti yet: two drafted patches are beside this file.

**Keep private until the owner says otherwise: point 3 is in the released apps.**

## 1. `protocol_wipes` self-check fails in dev builds: a test artefact
`the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped`, line 90,
left 0. `[profile.dev.package.vulti-core] opt-level = 3` optimises the test
too; LLVM removes the copy of the secret into a `Vec` that is dropped at
once, so the allocator scans a block that never held it. With opt-level 0, or
`--release`, it passes. Fix, test only: `drop(std::hint::black_box(run()))`
in `freed_with` (`1-test-only-self-check.patch`).

## 2. `a_handshake_held_on_the_heap_is_wiped_when_dropped`, "responder": real bytes
The freed `Box<Responder>` (2392 bytes) holds 16 bytes of the offer's secret
at offset 1440, inside `pin: Option<Pin>` (2032 bytes). In a first pairing
`pin` is `None`; nobody writes its payload, and moving the struct copies
whatever the stack held, here a dead copy of the offer. The live
`offer.secret` (offset 2224) is wiped. Seen in dev at opt-level 3 only; not
in dev at opt-level 0, not in `--release`: it depends on stack layout, so it
can come back with any compiler change.

## 3. FFI session objects keep a finished handshake's secrets (release builds)
`SessionInitiator` and `SessionResponder` in `crates/vulti-ffi/src/lib.rs`
hold `Mutex<Option<Initiator/Responder>>` inline. `.take()` moves the value
out and wipes only the moved copy. In `--release` the call changes 1 byte of
the object: the secret stays (offset 288 of 312; offset 2256 of 2424) and the
block is freed unwiped. Inferred from the byte count, not shown: the
initiator's ephemeral P-384 scalar and the responder's shared x-coordinate
and ML-KEM seed stay too. No existing test catches it; the new
`crates/vulti-ffi/tests/handshake_wipe.rs` does, **only with `--release`**.
The desktop app creates both objects; tag v26.6 has the same fields (source
read, binary not examined). Severity: hardening. An attacker must already
read process memory, a core dump or swap.

Same pattern, NOT patched (it touches the signing API; for the owner):
`SshSignSession.nonces` (`Mutex<Option<frost::Nonces>>`): in release `finish`
changes 1 of 424 bytes, so used FROST nonces stay in memory. Callers found
only under `apple/`.

## The drafted fix (`2-responder-and-ffi-wipe.patch`)
`Responder.pin` becomes `Option<Box<Pin>>`; new `Initiator::finish_boxed` and
`Responder::complete_boxed` take `self: Box<Self>` and are wiped in place;
the FFI objects hold `Option<Box<…>>`. No primitive, format, derivation,
nonce or parameter changes; no exported FFI signature changes.
Agent's runs: `protocol_wipes` 2 failed before, 6 passed after (dev and
release); `handshake_wipe --release` 1 failed before, 3 passed after;
`cargo test -p vulti-core -p vulti-ffi` dev, clippy, fmt clean.

## Not checked
arm64, macOS, Windows, Android; the published v26.6 binary; Kotlin and Swift
suites against the patch; stack copies left by moves; `SessionInitiator.qr`
(a plain `String`, freed unwiped by reading). CI runs tests in dev only: it
needs a release run of `protocol_wipes` and `handshake_wipe`.
