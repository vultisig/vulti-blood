# Agent tools, the deletion branch on Linux

2026-12-25. `vulti-wip/align-agent-delete-r1` at `adb9b1e`, against `align-agent` at `6505d9a`.
Linux x86-64, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. Nothing Apple was compiled or run.

## Answer

INTERIM: the deletion is complete and only a deletion; the desktop and Android suites are still to run.

## What was run

INTERIM: fmt and clippy clean; convergence passed; the rest follows.

## What "off" means here

The branch takes `RustCore.agent` away, so the agent's tools are the core's **whatever the switch says**. The switch still builds and still
chooses for the other three: the site rule, the importer, the vault list. So:

- "On" and "off" were both run for desktop, Android and engine. For the agent tools the two are the same code; off tests them together
  with the old site, import and list code, which is what a release build of this branch would be.
- **For the owner:** merging this branch turns the core's agent tools on in release builds. "Release builds keep the switch off" then no
  longer covers them. That is what the deletion is for, but it is a release decision.
- There is no second path left for the agent tools on this branch, so "holds in both paths" is checked on `6505d9a` (below, `off`).

## Is it complete, and only a deletion

`git range-diff 5438597..21f7bc7 6505d9a..adb9b1e` says `=`: the rebase changed nothing in the commit. 13 files, +11 -2,560. `crates/`,
`bindings/`, the desktop tests and the engine test are untouched.

| File | What went | Judged |
|---|---|---|
| `AgentMCPBefore.swift`, `AgentRotationBefore.swift`, `AgentMcpBefore.kt`, `AgentRotationsBefore.kt` | the whole files | Kotlin: it compiles without them. Swift, by reading: nothing they declare at file level (`agentNoteLineMax`, `agentNoteMax`, `AgentLogin.json/.problems/.weakestFirst`, `AgentFillReport.json`, `AgentAfterSubmit.json`) is named anywhere else in `apple/` |
| `AgentRotations.kt` | `before` and its five branches | each line left is the switch-on branch, word for word |
| `AgentRotation.swift` | the same; `AgentAllowed.mayFill`, used only by the old code | the same. `filled` is no longer `async` and `grant` no longer `get async`: both are on an actor, and every caller outside it already says `await` |
| `QuickTier.swift`, `on/` and `off/RustCore.kt` | the `agent` flag | no reader left |
| `AgentTest.swift`, `main.swift` | `listing()`, which called `AgentMCPBefore` directly, and its call | covered in the core by `a_big_vault_is_listed_worst_first_a_page_at_a_time` (230 logins; counts, pages, order, the limit, site, problem and label filters, a wrong problem) |
| `project.pbxproj` | 28 lines, each naming one of the two Swift files | parsed at both commits: no id without an object, brackets balanced, every listed Swift file exists and every one in `apple/` is listed. Also four random `TEMP_` ids, renamed throughout by xcodegen |
| `SPEC.md` | the sentence on the `Before` files | right |

`git grep` for the four names and `RustCore.agent` finds nothing. Gradle takes whole folders, so no source set named the files.
Nothing else changed behaviour. No fix was needed, so **the branch was not touched**: its tip is still `adb9b1e`.

## Differential, the Kotlin side

Core as pinned (`5438597`; `6505d9a` differs from it only in one test file). Swift side not run. `threeway`, 20,000 sessions each.

| Runner | Seed | Ops | Not decided | Fills | Rule broken | 23 attacks |
|---|---|---|---|---|---|---|
| the wrapper at `6505d9a`, switch on | 41 | 791,676 | 0 | 12,808 | 0 | 0 worked |
| the wrapper at `adb9b1e`, switch on | 41 | 791,676 | 0 | 12,808 | 0 | 0 worked |
| the same | 51 | 790,442 | 0 | 12,872 | 0 | 0 worked |
| the old Kotlin at `6505d9a`, switch off | 42 | 790,515 | 0 | 12,487 | 0 | 0 worked |
| the same | 52 | 788,290 | 0 | 12,601 | 0 | 0 worked |

- Seed 41 gives the numbers of the Mac's report to the digit, before and after the deletion.
- Seed 42 had 790,524 ops and 12,488 fills on the Mac with both sides on. With Kotlin alone a session ends at a decided difference that Swift would have
  carried on past, so a small gap is expected; I did not trace it.
- Decided differences in seed 42, all in the report's table: 2,441 "one change, not two in a second", 156 dots at the end of an address, 1 retire.
- Fuzz, seed 44: "2000040 messages: 135406 done, 985308 refused, 414329 no JSON, 166985 with no reply; no panic, no password in a reply".
- Model: "20000 states (stopped at the most), 440000 acts tried, at most 8 in a row; the site has a new password in 6038; in all of them Vulti has the
  site's password".
- Fuzz and model are the core alone.

The harness needed three changes for this, committed in `harness-agent-tools`: `build-runners.sh` works on Linux and has a mode `off` (the wrappers with
the switch off: its `rule` mode fits only commits from before the wrappers, and does not compile at `6505d9a`); `attacks` takes `kotlin`; the Kotlin runner
is told UTF-8, as in a container without a locale it read ASCII and stopped with `MalformedInputException`.

## Found on the way, not from this branch

**Two checks of `crates/vulti-core/tests/protocol_wipes.rs` fail in a debug build**, in all 10 runs, and pass with `--release` (one run, on `6505d9a`). The same two fail
on `6505d9a`, and the deletion changes no Rust. The Mac's runs were `--release`, so nobody had seen it. They have two causes:

1. `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped`: "left: 0, right: 1". A fault of the test. The likely reason is that the compiler
   leaves out what is written to a block just before it is freed, and the test looks in the free. With the lines below it passes in a debug build
   (either change alone did not do). Not pushed, as it is not from this branch:

   ```
   +use std::hint::black_box;
   -  ... block.add(at + i).read_volatile() == *secret.add(i)
   +  ... block.add(at + i).read_volatile() == secret.add(i).read_volatile()
   -    drop(run());
   +    drop(black_box(run()));
   ```

2. `a_handshake_held_on_the_heap_is_wiped_when_dropped`: "left: 1, right: 0: responder". **A real copy of the pairing offer's 16-byte secret is left in
   freed memory.** Not in the field: the hit is at byte 1,440 of the 2,392-byte `Responder`, inside `pin: Option<Pin>` (bytes 0 to 2,032), which is `None`
   here. The likely reason is that its unused bytes hold what was on the stack, and are copied to the heap with it. `Drop` cannot reach them. Seen in a
   debug build only; a release build may do the same with another layout, and the test passing there does not rule it out.
   **For the owner and a cryptographer**; nothing changed. It needs someone reading the process's freed memory, and the secret is for one pairing.

## The machine and the script

- `suite.sh`: `LC_ALL=C.UTF-8` is set now, for the same reason as above. `native` no longer builds libtailcat unless `TAILCAT=1`: that step clones
  tailscale/tailcat and fetches Go modules, which the task did not allow, and no suite here needs it. So **no tailcat or iroh check was run**.
- Maven Central answered "429 Too Many Requests" to Gradle's first downloads, and both desktop suites failed at configuration in under 30 seconds. They
  were run again once the dependencies had been fetched one at a time.
- `suite.sh` runs the Rust tests in a debug build; the Mac's numbers were `--release`. Both were run.

## Needs a Mac

Exactly what this machine could not do, on `adb9b1e` (worktree `W`, clean, screen unlocked; `VB_IOS` = a `bindings/ios` with CTailcat and CVultiNet):

```
cd vulti-blood/harness-agent-tools/suites
bash core.sh $W /tmp/core                     # also builds the debug library the harness links
bash apple.sh $W /tmp/ap-off off              # six typechecks, the harness on a scratch copy
bash apple.sh $W /tmp/ap-on on
bash real.sh $W /tmp/real-off off             # the harness unmodified, net-lab and whole included
bash real.sh $W /tmp/real-on on
```

- The typechecks first: `filled` and `grant` in `AgentRotation.swift` changed from async to plain actor members, which only a compiler proves.
- `--agent` prints fewer checks than on `6505d9a`, as `listing()` is gone. Release build of the Xcode project, once: `VULTI_RUST=NO` is its default.
- The Swift side of the differential harness against the deletion:
  `bash harness-agent-tools/build-runners.sh OUT adb9b1e wrap`, then `threeway OUT 20000 41 both` and `attacks OUT both`.
