# Small rules, finished on Linux

2026-12-25, Linux x86-64, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. Nothing Apple was compiled or run.
Rules, comparisons and what users notice: `reports/alignment/rules.md`.

## Answer

| Branch (`vultisig/vulti`) | Tip | State |
|---|---|---|
| `align-rules` | `1cc7274fd4abbdd5c41238e6a8753982fe565cc6` | pushed, fast-forward from `48ca43b`; the owner's five decisions, section 4; **its new Swift was never compiled** |
| `align-rules-delete` | `1f36563d11bc2fc414a758aefb3d77382a2f74cf` | six commits on `48ca43b`, so **behind `align-rules` now**: what it needs is in section 5; its Swift was never compiled |
| `align-rules-wip` | `016e49d` | left as it was; its content is in `align-rules` |

## 1. The suites on `align-rules-wip`

`016e49d` was **not clean**: clippy stops at one line of a test in the roster commit. With that line put right (`48ca43b`):

| Suite | Here | `main-session.md` / the Mac at `1dfbda6` or `20e0f6b` |
|---|---|---|
| fmt; clippy `-D warnings` | clean; clean | clean |
| workspace, debug | **768 passed, 2 failed, 15 ignored** | not run in debug |
| workspace, `--release` | 777 passed, 0 failed, 8 ignored: 732 and 5 without `picture::hidden`, 45 and 3 of it, run apart (24 minutes here) | 774 passed, 0 failed, 8 ignored |
| convergence (`--ignored`) | 1 passed | |
| Kotlin bindings match the core | same file | |
| Android unit tests, on / off | 40 / 40, 0 failed | 39 / 39 (one test came with the card scan) |
| engine-test, on: all, retireddecoy, item | 1494, 107, 112 ok | 1494, 107, 112 |
| engine-test, off | 1494, 107, 112 ok | the same |
| desktop, off | 431, 0 failed | 429 (two tests more since) |
| desktop, on | 431, 0 failed, with nothing else running; 430 of 431 in two runs beside other suites, below | 429 |

The failures, and why none is taken for a defect of these commits:

- **`protocol_wipes.rs`, two tests, debug only**: `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped` (left 0, right 1) and
  `a_handshake_held_on_the_heap_is_wiped_when_dropped` ("responder", left 1, right 0). The same two at `align-core` (`3f6bfc1`), run here; both pass
  with `--release`. Another session has them: `reports/hardening/handshake-wipe/`.
- **Desktop, on, beside other suites: one test a run, another each time**: `TwoDeviceTest.aKeyPictureOpensTheVault`, then `theGuestShowsTheKeyAndChecksIt`.
  Both say `IllegalStateException: the key: timed out on ChoosePicture (error null, form null)`: the test gives the core 60 s to hide a key in a picture,
  and here that takes the better part of it. With nothing else running the whole suite passes, on this branch and on the deletion branch. The commits do
  not touch the picture code, and nothing in it reads the switch. (The message of `1481ce7` gives the two earlier runs only; the clean one came after the push.)
- **Desktop, on, on a quiet machine: no failure in three whole runs of `48ca43b` or in one of `align-core` `3f6bfc1`.** One run at a time, nothing of mine beside it;
  the last three each started at a load under 1.5. Whole-test times of the two picture tests, in seconds:

  | run | result | `aKeyPictureOpensTheVault` | `theGuestShowsTheKeyAndChecksIt` |
  |---|---|---|---|
  | `48ca43b`, 1 | 431, 0 failed | 54.6 | 28.0 |
  | `48ca43b`, 2 | 431, 0 failed | 41.3 | 40.3 |
  | `48ca43b`, 3 | 431, 0 failed | 65.7 | 23.2 |
  | `3f6bfc1` | 424, 0 failed | 42.7 | 21.7 |

  The 60 s limit covers one step, not the whole test, so 65.7 can pass. The times vary a lot and come close to the limit even here, so these two tests
  can still fail on a slow or busy machine. One base run is too few to say whether the branch is slower; its commits do not touch the picture code.
- **Engine, on, "silent guest"**: failed in two runs with the machine overloaded (3,700 and 4,005 ms), passed with it quiet, and 159 of 159 of its part
  (`prev`) passed on, off and at `align-core`. A check of time; the agent suites' session saw it too.

## 2. What was committed

- `9bfbc8c` Pins, `1481ce7` Importing one-time codes: the trees of `7ee144e` and `016e49d` unchanged, with new messages.
- `48ca43b` Clippy: `check(&[own.clone()])` in `roster.rs`'s test is `std::slice::from_ref(&own)`. Clippy is the check that failed before.
- These commits, and mine in vulti-blood, end with the attribution lines this session is set to give (`Claude Opus 5.6`, and the session's link), not the
  `Claude Fable 5.2` line of the task: the earlier commits of the branch carry the same name.

## 3. `align-rules-delete`

A commit a rule, made by `harness-rules/tools/del.py`, unchanged: it takes the root as an argument, so only `del-go.sh` needed replacing. 26 files, 70 lines
added, 805 removed (Kotlin 29 and 414, Swift 41 and 391). After each commit the desktop and Android code and tests compiled, on and off.

- **"Off" still means something here.** The branch comes from `align-core`, so the old sites, importer and list are still there behind the switch; only the six small
  rules have one path. Both were run.
- **For the owner:** merging it turns the core's small rules on in release builds, whatever the switch says.
- Desktop tests go from 431 to 427: `SmallRulesTest` compared old and new, and there is no old. Refreshing a pin is still tested by Android's `RepinTest` and `IdentityCheckTest`.
- By reading: no reference to the old code or its flags is left, braces balance in every Swift file changed, and the watch target has the
  bindings it now needs (`project.yml`, `VultiWatch`).

| Suite at `1f36563` | On | Off |
|---|---|---|
| desktop | 427, 0 failed, with nothing else running; 426 of 427 with the engine test beside it (`aKeyPictureOpensTheVault`, the 60 s above) | 427, 0 failed |
| Android unit tests | 40, 0 failed | 40, 0 failed |
| engine-test: all, retireddecoy, item | 1494, 107, 112 ok | 1494, 107, 112 ok |

fmt, clippy, the workspace tests, convergence and the bindings check were not run again on it: `crates/`, `bindings/` and the Cargo files are those of `48ca43b`.

## 4. The owner's five decisions, coded (decision 14)

Five commits on `48ca43b`, one a decision, each in the core and in the old Swift and Kotlin that release builds run. 38 files, 863 lines added, 169
removed. No format, cryptography or dependency change; nothing stored is read differently. The Swift is written, not compiled.

| Commit | What it does | Its test, seen failing before |
|---|---|---|
| `066825b` | One code a login: codes that go to a login by themselves first, then the user's in order, any further one onto a new login | core, and the old Kotlin |
| `d5d25f9` | The sheet shows "New login" until the user picks; logins that would not take the code are not offered | the desktop sheet, `CodeImportUiTest`, switch on. Android's screen has the same change, compiled only |
| `1d052a1` | A row with only a username is a login | core, and Kotlin on and off |
| `85ad723` | A repeated row's other notes and code are added to the first; a login already in the vault is left as it is and counted | core: `("one", false)` at `3f6bfc1`, `("one\ntwo", true)` wanted. Old Kotlin compared with the core on random files |
| `1cc7274` | A new login's site is never guessed | **not seen here**: the wrong behaviour was the Mac's and iPhone's only, so its test (`ImportTest.swift`) needs a Mac |

Each commit was compiled alone: clippy, desktop (on), Android (on and off). Then every suite at `1cc7274`, one at a time, each started at a load under 1.5:

| Suite | `1cc7274` | `48ca43b` |
|---|---|---|
| fmt; clippy `-D warnings` | clean; clean | clean; clean |
| workspace, debug | 771 passed, **2 failed**, 15 ignored | 768, 2, 15 |
| workspace, `--release` | 780 passed, 0 failed, 8 ignored: 735 and 5 without `picture::hidden`, 45 and 3 of it, run apart | 777 passed, 0 failed, 8 ignored |
| convergence (`--ignored`) | 1 passed | 1 passed |
| Kotlin bindings match the core | same file | same file |
| Android unit tests, on / off | 40 / 40, 0 failed | 40 / 40, 0 failed |
| engine-test, on: all, retireddecoy, item | 1494, 107, 112 ok | 1494, 107, 112 ok |
| engine-test, off | 1494, 107, 112 ok | 1494, 107, 112 ok |
| desktop, on / off | 433 / 433, 0 failed | 431 / 431, 0 failed |

The two debug failures are the `protocol_wipes.rs` pair of section 1; nothing else failed.

**Good to know**
- The two new lines on the sheet were translated into the ten languages by machine; nobody who speaks them has read them.
- The random comparison found a fault in the new core code before it was committed: a note of several lines could be "found" across the notes of two vault
  logins. Put right and pinned by a test.
- The form a 2FA setup link opens still guesses a site, on every platform. Decision 5 is about imports, and there the user sees the site before saving.
- The CSV export leaves out a login with only a username (it needs a site, password or code), so such a login does not survive export and import.
- A repeated row's own login page or subdomain is still dropped. It was not part of the decision.
- The import list titles a login without a site "Note", so one with only a username too.
- The old Kotlin and Swift merge gets slow if one login is repeated an enormous number of times; the core's does not.
- These commits carry `Co-Authored-By: Claude Opus 5.6` and no session link.

## 5. What `align-rules-delete` needs

Not touched. It stands on `48ca43b`, and has neither the five fixes nor a fast-forward to them.

1. Make it again on `1cc7274` with `harness-rules/tools/del.py`, a commit a rule. The codes commit changes most: `CodeImportBefore` goes with its new
   rules, while `offered` stays in both languages. The importer's own old code stays, as before.
2. Expect to repair the script's matches or conflicts in `CodeImport.kt`, `PasswordImport.swift`, `SmallRulesTest.kt` and `ImportTest.swift`.
3. It cannot be pushed to the same name without a force. It needs a new branch name, or the owner's word to replace the old one.
4. Every Linux suite again, on and off, then the Mac's typechecks and harness.

The comparison runners in `harness-rules/` still pass the `guess` argument that `1cc7274` removed, and compare with a base that has the old behaviour: the
codes rule will not build against the new tip until that is changed, and will then differ on purpose.

## The machine and the script

- `suite.sh`, `android-*`: Android's unit tests compile against ONNX Runtime, which `scripts/build-onnxruntime.sh` builds from a GitHub clone, PyPI and the NDK. That
  is not allowed here, so `onnx-stub.sh` makes a **stand-in whose every call throws**, in `bindings/android` (ignored by git). The unit tests
  use none of it. Never build an app from a worktree that has it.
- `suite.sh`, `engine-*`: the part gave the exit code of its last `echo`, so a failed run read as `exit=0`. It fails now if any of the three does.
- libtailcat was not built: no tailcat or iroh check was run.
- Maven Central answered 429 to the first downloads; run again one build at a time.
- `engine-test` tries `vulti.org` in its `prev` part; the network here refuses it, and no check failed on that.
- Two suites at once is the most this machine takes before tests that measure time fail.

## Needs a Mac

`VB_IOS` = a `bindings/ios` with CTailcat and CVultiNet; the worktree clean; the screen unlocked. For `align-rules` (`1cc7274`) and `align-rules-delete`
(`1f36563`), each in its own worktree `W`:

```
cd vulti-blood/harness-agent-tools/suites
bash core.sh $W /tmp/core                     # builds the debug library the harness links
bash apple.sh $W /tmp/ap-on on                # six typechecks, the harness on a scratch copy
bash apple.sh $W /tmp/ap-off off
bash real.sh $W /tmp/real-on on               # the harness unmodified, net-lab and whole included
bash real.sh $W /tmp/real-off off
```

- `align-rules-delete`: the typechecks first, **the watch's above all** (`Identity.swift` loses its `#if VULTI_RUST`). None of its Swift was ever compiled. Then the sections
  whose tests the deletion rewrote: `--fill`, `--join-steps`, `--items`, `--card-scan`, `--refresh`, `--import`.
- `align-rules`: the six typechecks, on and off, first: new Swift in `PasswordImport.swift`, `ImportViews.swift`, `CodeLinkViews.swift` and `ImportTest.swift`. Then
  `--import` above all, on and off. The unmodified harness has never run on the pins and the codes; the whole run never with the switch on since the first rule.
- The comparison with the old Swift (`harness-rules/build-runners.sh`, `run.sh OUT 200000`), once at `48ca43b`, not at the new tip (section 5): its content was compared before the split only.
- The Xcode project in Release, once each.
