# Full Linux suites on `align-agent` at `6505d9a`

2026-12-25, Linux x86-64 cloud container, 4 cores, 15 GB, no swap. Run with `reports/handoff/cloud/suite.sh`, which now also has the parts `release`, `bindings` and `repeat`. No code on the branch was changed.

The independent review (`agent-review.md`) found this commit **not fit to merge**. Nothing here says otherwise: these are the tests the branch has, not the ones it lacks.

| Suite | Switch | Command (`suite.sh` part) | Result | Mac |
|---|---|---|---|---|
| fmt | | `cargo fmt --all --check` (rust) | exit 0 | ok |
| clippy | | `cargo clippy --locked --workspace --all-targets -- -D warnings` (rust) | exit 0 | clean |
| Rust, debug | | `cargo test --locked --workspace --no-fail-fast` (rust) | exit 101: **776 passed, 2 failed, 15 ignored** | not run |
| Rust, release | | `cargo test --locked --release --workspace --no-fail-fast` (release) | 784 passed, 0 failed, 8 ignored; **1 still running** (`every_gallery_picture_holds_a_key`) | 789 passed, 0 failed, 8 ignored |
| Long convergence test | | `cargo test --locked -p vulti-core --test convergence -- --ignored` (rust) | 1 passed, 108 s | not stated |
| Bindings | | as CI's "Bindings match the core" (bindings) | the same file, sha256 `4a968ce2...` | same |
| `tests/agent_tools.rs`, 10 times | | the built debug test program, run directly | 30 passed, 0 failed, 10 of 10 | |
| `AgentRotationTest`, 10 times | on | `./gradlew test --tests '*AgentRotationTest' --rerun -Pvulti.rust=on` | 9 of 10 runs clean (12 passed); **1 run: 11 passed, 1 failed**, F2 below | |
| `AgentRotationTest`, 10 times | off | the same, `off` | 12 passed, 10 of 10 | |
| Desktop | on | `desktop-on` | BUILD SUCCESSFUL: 429 passed, 0 failed | 428 |
| Desktop | off | `desktop-off` | **428 passed, 1 failed** of 429, F2 below; that class alone after: 9 passed, 3 of 3 | 428 |
| Android unit | on | `android-on` (`-x :vault:checkNativeLibs`, ONNX stand-in) | 39, 0 failed | 39 |
| Android unit | off | `android-off`, the same | 39, 0 failed | 39 |
| Engine all / retireddecoy / item | on | `engine-on` | **1 of 1494 failed**, F3 below / 107 passed / 112 passed | 1494 / 107 / 112 |
| Engine all / retireddecoy / item | off | `engine-off` | **1 of 1494 failed**, F3 below / 107 passed / 112 passed | 1494 / 107 / 112 |

## The counts against the Mac's

- **Rust**: the source has 797 tests. Linux x86-64 has 793: the four missing are all of `crates/vulti-core/tests/stack_wipe.rs` (`it_would_be_seen`, `a_hybrid_open_leaves_no_private_key`, `an_unlock_leaves_no_k_once_locked`, `a_passphrase_leaves_no_state_that_stands_for_it`), which is `#![cfg(target_arch = "aarch64")]`. No test is extra on Linux.
- **Ignored, 15 in debug and 8 in release**: seven are `#[cfg_attr(debug_assertions, ignore)]`: `picture_key_wipe::no_copy_of_a_picture_key_is_left`, and in `picture::hidden::tests` `a_picture_made_to_be_slow_is_given_up_on`, `a_picture_on_a_page_of_text_reads`, `every_gallery_picture_holds_a_key`, `hide_returns_only_pictures_the_key_reads_from`, `hide_then_find_after_print_and_screenshot`, `the_thinnest_pictures_taken_are_answered`. CI runs debug only, so **CI never runs these seven**.
- **Ignored in both**: `backup::a_backup_too_large_to_restore_is_not_written`, `convergence::devices_converge_without_duplicates_over_many_seeds` (run by itself, above), `hosts::sites_of_the_hosts_in_a_file`, `picture_key_quiet::read_one`, `protocol_wipes::a_commitment_leaves_no_copy_of_the_signing_share`, and `gallery_dump`, `gallery_refusals`, `measure` in `picture::hidden::tests`.
- **Desktop, 429 and not 428**: `AgentRotationTest.twoAgentsAtOnceLoseNothing`, added in `5438597`. The Mac's 428 is from `7d46538`.

## Failures

**F1. `protocol_wipes.rs`, 2 tests, debug only.** `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped` and `a_handshake_held_on_the_heap_is_wiped_when_dropped` fail in debug and **pass in release**. Known, on `align-core` too by the coordinator's run; another session has it. Not looked into.

**F2. A vault setup that fails at once, now and then. Not from this branch; cause not found.** `assertTrue(done is Outcome.SetupDone, "phone 1 set up")` (`TestSupport.kt:384`), in the setup every such test begins with, before any agent code.

- Seen in `RemoteAgentTest.askFirstNeedLoginsAndGet` (desktop, off) and `AgentRotationTest.aNewPasswordHandedToAPageIsNotDroppedWithoutWordOfIt` (run 1 of 10, on).
- It is no timeout: the first failed after 0.28 s, where the wait is 30 s. The desktop logged `setup: SocketException`.
- A probe that only sets vaults up, over and over: base `3f6bfc1` 1 of 99 failed (479 ms), this branch 1 of 93 (304 ms), both with `setup: RemoteError`. Between the two commits the engine's setup and `TestSupport.kt` have no change.
- A second probe, to print the phone's reason, had 0 failures in 151 (base) and 150 (branch), so **the reason is not known**. It skipped the drawing and reading of the code's picture.
- All of this ran with other suites beside it (load 5 to 20), which may make it likelier. Whether the fault is in the test's loopback or in the app's setup is **open**: if it is the app's, a user's setup would now and then fail and have to be begun again. Worth a session of its own.

**F3. "silent guest: the host stops waiting ...", engine test: this machine is too slow for its limit.** `PrevShareTests.kt:406` wants the host done in under 3,500 ms (a 2,000 ms wait and 1,500 ms for the work). With nothing else running, `run.sh prev`, switch on: base 3,824 and 3,805 ms, this branch 3,773 and 3,814 ms, so it fails on both. In these four runs the outcome was right and only the time was over. Under load the host at times had not answered by the 4,000 ms the test waits at most.

## How it was run, and what that means

- Several suites ran at once, to save time, on 4 cores. That was too many at first: a first switch-off engine run also failed two "Use for Get and Add on" checks and was stopped at about 700 checks. The full run after it, with less beside it, passed them. The table has only the full runs.
- The two desktop runs, and the first engine run, had each other and a release build beside them. The switch-off engine run had the repeats beside it.
- Maven Central answered 429 (too many requests) to the first builds; they were run again until the dependencies were there. No test had run in those. Gradle's own retry was set in `~/.gradle/gradle.properties` on this machine.
- Android compiles against the stand-in of `onnx-stub.sh`, not the real ONNX Runtime. `:vault:checkNativeLibs` was left out, as on the Mac.
- `libtailcat` was not built: the engine test says "local network only". `tailcat`, `iroh` and `netlab` are not in its full run.
- Two connections to `vulti.org` were refused by the machine's network rules while the desktop tests ran. No test failed for it.

## Needs a Mac

```
bash harness-agent-tools/suites/apple.sh $W /tmp/ap on     # typechecks and the harness on a copy; and off
bash harness-agent-tools/suites/real.sh  $W /tmp/real on   # the unmodified Apple harness, screen unlocked; and off
cargo test --locked --release -p vulti-core --test stack_wipe   # ARM64 only: any Apple silicon Mac
```

Also not run here: the apps, the browser extension, a device or an emulator, the deletion branch.

## Summary

1. Nothing found that this branch broke: every failure also happens on the base `align-core`, or by its nature comes before the branch's code.
2. fmt and clippy are clean, and the Kotlin bindings made again are the same file.
3. Rust debug: 776 passed, 2 failed, 15 ignored; the 2 are the known `protocol_wipes` tests, which pass in release.
4. Rust release: 784 passed, 0 failed, 8 ignored, 1 still running.
5. Against the Mac's 797 tests Linux x86-64 has 793: the 4 of `stack_wipe.rs` are for ARM64 only. CI never runs 7 picture tests, ignored in debug.
6. Desktop: on 429 passed; off 428 passed and 1 failed (F2), and that class alone passed 3 of 3. Android: 39 passed, on and off.
7. Engine: on and off, 1 of 1494 failed (F3, this machine's speed, the same on the base); 107 and 112 passed.
8. `agent_tools.rs` had no flake in 10 runs. `AgentRotationTest` had none in 10 with the switch off and 1 in 10 with it on (F2).
9. F2 is the thing to follow up: a vault setup fails at once now and then (2 of 493 probe setups, one on the base and one on the branch), reason unknown. It may be the app's.
10. Not run: everything Apple, `stack_wipe.rs`, the apps themselves. And the review's verdict stands: `6505d9a` is not fit to merge.
