# Small rules, finished on Linux

2026-12-25, Linux x86-64, 4 cores, rustc 1.100.1, Java 17.0.21, Kotlin 2.4.21. Nothing Apple was compiled or run.
Rules, comparisons and what users notice: `reports/alignment/rules.md`.

## Answer

| Branch (`vultisig/vulti`) | Tip | State |
|---|---|---|
| `align-rules` | `a0d58afa056912c53272370672b460bbfce85e5d` | pushed, fast-forward from `1cc7274`; the owner's five decisions, section 4, and the CSV export (decision 17), section 4b; **its new Swift was never compiled** |
| `align-rules-delete` | `1f36563d11bc2fc414a758aefb3d77382a2f74cf` | six commits on `48ca43b`, so **behind `align-rules` now**: what comes next is in section 5; its Swift was never compiled |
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
- The CSV export left out a login with only a username or only notes. Decided since, and coded: section 4b.
- A repeated row's own login page or subdomain is still dropped. It was not part of the decision.
- The import list titles a login without a site "Note", so one with only a username too.
- The old Kotlin and Swift merge gets slow if one login is repeated an enormous number of times; the core's does not.
- These commits carry `Co-Authored-By: Claude Opus 5.6` and no session link.

## 4b. The CSV export (decision 17)

`a0d58af`, one commit on `1cc7274`: a login with only a username or only notes is exported. 10 files, 80 lines added, 26 removed.

- **There is no old Swift or Kotlin export to change.** In `v26.6`, `v26.7`, `v26.8` and today, both apps export through the core's `logins_csv`, whatever
  the switch (`loginsCsv()` in `VaultSession.kt`, `loginsCSV()` in `Backup.swift`; read). The one change, `is_login` in `csv.rs`, serves both paths.
- **Still left out:** files, typed items, deleted entries, and a passkey without a password or code, even with a username or notes; the export counts those passkeys as before.
- **A guard came with it:** records the app keeps for itself (ids that start with `vulti-`) hold their data in the notes, so the new rule could have written one into the file.
  The app strips the kinds it knows before this point; the guard is for a kind a newer version adds. It has its own test.
- A login with no site whose code a CSV cannot carry, but with a username or notes, is now exported without the code. That code is counted as left out, as others are.
- **Tests seen failing before the fix:** the core's `csv` tests (3 rows where 5 were wanted; none for a username with a note; 3 codes counted where 4 were wanted);
  `an_export_is_known` in `password_import.rs` (3 known logins, 6 wanted); the desktop's "logins with only a username or notes are exported, and read back", switch on and off
  (`That CSV has no logins in it.`); the app-record test, before the guard (2, wanted 1).
- Two older checks said the opposite, that a note alone is not exported: `ContentTests.kt` (engine test, run) and `BackupTest.swift` (**not compiled**). Both reversed.

**Do released versions read the new rows?** A file written by the new core: a normal login, one with only a username, one with a username and a note of several lines,
one with only a note, and a normal one last.

| Released importer | How checked | Result |
|---|---|---|
| Kotlin, `v26.6` and `v26.8` | **run**: their own `PasswordImport.kt`, only the package renamed, with today's core for the code and address calls | 4 of 5 imported unchanged, the last one among them; the row with only a username is skipped and counted as empty |
| Kotlin, `v26.7` | the file is the same as `v26.8`'s (diff) | |
| Swift, `v26.6` to `v26.8` | **read, not run** (`v26.7` is the same as `v26.8`) | the same by reading |

So nothing they read before breaks, but a released app still skips a login with only a username; `1d052a1` on this branch is what takes it. A file with nothing else in it gives
them "That CSV has no logins in it.", as the file with only a header did. The released apps were not built whole: their lock wants `hkdf 0.12.4`, which is not in the cache
here and which I may not download. The importer was not changed, so files that released versions wrote read as before.

Every suite at `a0d58af`, one at a time, each started at a load under 1.5 (the release run began again on its own, after a time limit of this machine's stopped it as it compiled):

| Suite | `a0d58af` | `1cc7274` |
|---|---|---|
| fmt; clippy `-D warnings` | clean; clean | clean; clean |
| workspace, debug | 773 passed, **2 failed**, 15 ignored | 771, 2, 15 |
| workspace, `--release` | 782 passed, 0 failed, 8 ignored: 737 and 5 without `picture::hidden`, 45 and 3 of it, run apart | 780, 0, 8 |
| convergence (`--ignored`) | 1 passed | 1 passed |
| Kotlin bindings match the core | same file | same file |
| Android unit tests, on / off | 40 / 40, 0 failed | 40 / 40, 0 failed |
| engine-test, on: all, retireddecoy, item | 1494, 107, 112 ok | 1494, 107, 112 ok |
| engine-test, off | 1494, 107, 112 ok | 1494, 107, 112 ok |
| desktop, on / off | 434 / 434, 0 failed | 433 / 433, 0 failed |

The two debug failures are the `protocol_wipes.rs` pair of section 1.

## 5. For the next session: `align-rules-delete-2`

**Wait until a Mac has compiled `align-rules`** (the coordinator's decision). Until then `align-rules-delete` stays at `1f36563`, untouched: it stands on `48ca43b`
and has none of the five fixes, nor the CSV export. Then:

1. A new branch, **`align-rules-delete-2`**, from the tip of `align-rules` (`a0d58af`, or what the Mac's fixes make of it). Never force the old name.
2. Correct `harness-rules/tools/del.py`, rule `codes`, before running it. `1cc7274` removed `guess` from `codeImportActions` but not from `codeSite`, so:
   - Kotlin, the `codeImportActions(…, guess = false)` pair (lines 184 and 185): the argument is gone from the tip's text, so take it out of both.
   - Swift, the `codeSite(issuer: issuer, guess: true)` pair (line 193): the tip says `guess: guess`, and `CodeImportBefore.site(issuer, guess: guess)`.
   - `codeSite("GitHub", true)` in the test it writes (line 218) still compiles, but its words, "guessed on Apple's only", are no longer true. So does line 3 of `dmsg/codes`.
3. Run it, a commit a rule. Expect texts that no longer match in `CodeImport.kt`, `PasswordImport.swift`, `SmallRulesTest.kt` and `ImportTest.swift`. Keep the new
   tests for one code a login and for no guessed site; `offered` stays in both languages, and so does the importer's own old code.
4. Compile each commit, then every Linux suite, on and off, one at a time; then "Needs a Mac" for the new branch.
5. `harness-rules/`'s runners call the apps' own functions and pass no `guess`, so by reading they need no change (not built against the new tip). The `codes`
   rule will now differ from the base on purpose, in the guessed site and in two codes for one login: the counts in `reports/alignment/rules.md` are from before.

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

`VB_IOS` = a `bindings/ios` with CTailcat and CVultiNet; the worktree clean; the screen unlocked. For `align-rules` (`a0d58af`), and later
`align-rules-delete-2` (section 5), each in its own worktree `W`:

```
cd vulti-blood/harness-agent-tools/suites
bash core.sh $W /tmp/core                     # builds the debug library the harness links
bash apple.sh $W /tmp/ap-on on                # six typechecks, the harness on a scratch copy
bash apple.sh $W /tmp/ap-off off
bash real.sh $W /tmp/real-on on               # the harness unmodified, net-lab and whole included
bash real.sh $W /tmp/real-off off
```

- `align-rules-delete-2`: the typechecks first, **the watch's above all** (`Identity.swift` loses its `#if VULTI_RUST`). None of its Swift was ever compiled. Then the sections
  whose tests the deletion rewrote: `--fill`, `--join-steps`, `--items`, `--card-scan`, `--refresh`, `--import`.
- `align-rules`: the six typechecks, on and off, first: new Swift in `PasswordImport.swift`, `ImportViews.swift`, `CodeLinkViews.swift` and `ImportTest.swift`. Then
  `--import` above all, and `--backup` (its check of a note alone in the CSV was reversed, and `bindings/` changed by a comment and its checksum: build
  the library first, `core.sh`), on and off. The unmodified harness has never run on the pins and the codes; the whole run never with the switch on since the first rule.
- The comparison with the old Swift (`harness-rules/build-runners.sh`, `run.sh OUT 200000`), once at `48ca43b`, not at the new tip (section 5): its content was compared before the split only.
- The Xcode project in Release, once each.
