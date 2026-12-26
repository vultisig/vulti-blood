# The merge `vulti-wip/merge-1` on a Mac

2026-12-26, 17:05 to 20:38, commit `55e70aba1cc9911993b1117c9112b16b8cfe075c`, the owner's Mac (arm64, macOS 26.6, Xcode 27.2, Swift 6.4.2).
Verification only: no product code changed, nothing committed or pushed. Test vaults only; no app was launched.

**In short**
- **All the Swift compiles**: six typechecks, switch on and off, 0 errors. The Xcode project builds in Release for Mac and iPhone (with the watch).
- **The core passes**: 897 passed, 0 failed, 8 ignored in release. That is Linux's 893 and the 4 `stack_wipe` tests, which are arm64 only.
- **The Apple harness fails in `--agent`, on and off, in every unmodified run (14 of 14), and so does the whole run.** Every other section passes, on and off.
- There are **two failing agent checks**, the second hidden behind the first. **Neither comes from the merge**: both fail the same at `align-agent` `6d59c64`.
  1. `and the next unlock drops the unfilled one`: **a fault in product code**, the Swift used with the switch off (the Release default). A new unlock can be taken for the old one.
  2. `over five accesses the user's own stays`: 9 changes where the test wants 10. No password of the user's is lost; it looks like the test's expectation.
- Yesterday's whole-run failure (`a new access ends the rotations of logins not in it`) is **gone**, and its cause is confirmed.
- With both checks stepped over in a scratch copy, the whole run reaches its end: 1,997 ok on, 1,996 off (3 of 4 runs; the fourth is under "Failures", 4).

## Each step

| Step | Command | Exit | Mac | Linux (`merge.md`) |
|---|---|---|---|---|
| 0 | `scripts/build-bindings.sh`, diff of `bindings` | done before this session | the same as Linux's; not repeated | the same |
| 1 | `core.sh W OUT`: workspace, `--release` | 0 | **897 / 0 / 8 ignored** | 893 / 0 / 8 |
| 1 | clippy, all targets, `-D warnings`; fmt; debug library | 0 | clean; clean; built | clean; clean |
| 2 | `apple.sh W OUT off`: typechecks; sections | see below | 6 of 6; **32 of 33** exit 0, 2,469 ok | no Swift there |
| 2 | `apple.sh W OUT on` | see below | 6 of 6; **32 of 33** exit 0, 2,470 ok | no Swift there |
| 3 | `real.sh W OUT off` | see below | **37 of 38** exit 0, 2,645 ok; **whole exit 1**, 912 ok | no Swift there |
| 3 | `real.sh W OUT on` | see below | **37 of 38** exit 0, 2,646 ok; **whole exit 1**, 146 ok | no Swift there |
| 4 | `cargo test --release -p vulti-core --test stack_wipe` | 0 | **4 / 0** | arm64 only |
| 4 | `cargo test -p vulti-core --test protocol_wipes --test handshake_wipe` | **101** | nothing ran: a wrong command, below | |
| 4 | the same with `-p vulti-ffi` too | 0 | **8 / 0 / 1 ignored** and **5 / 0** | pass |

Section counts leave out `whole`. The workspace was not run in dev here (Linux: 887 / 0 / 15).
Cargo ran with `--offline --locked -j 6` (`core.sh` as it is: `--offline`, no `--locked`). `W` was clean before and after every run.

**`merge.md`'s step 4 does not run as written.** `handshake_wipe` is a test of `vulti-ffi`: `error: no test target named handshake_wipe in vulti-core package`. It needs `-p vulti-core -p vulti-ffi`.

### Typechecks

| | off | on |
|---|---|---|
| Mac | 0 errors, 34 warnings | the same |
| Phone | 0 errors, 40 warnings | the same |
| AutoFill | 0 errors, 12 warnings | the same |
| Share | 0 errors, 10 warnings | the same |
| MacAutoFill | 0 errors, 12 warnings | the same |
| Watch | 0 errors, 0 warnings | the same |

Yesterday at `6505d9a`: Mac 36 warnings, MacAutoFill 14, the others the same.

### Sections

| Section | scratch off | scratch on | unmodified off | unmodified on |
|---|---|---|---|---|
| sites | 8 ok | 8 ok | 8 ok | 8 ok |
| import | 139 ok | 139 ok | 139 ok | 139 ok |
| list | 131 ok | 131 ok | 131 ok | 131 ok |
| long-list | 56 ok | 56 ok | 56 ok | 56 ok |
| fitted | 7 ok | 7 ok | 7 ok | 7 ok |
| auto-lock | 4 ok | 4 ok | 4 ok | 4 ok |
| auto | 474 ok | 474 ok | 474 ok | 474 ok |
| health | 31 ok | 31 ok | 31 ok | 31 ok |
| fill | 57 ok | 58 ok | 57 ok | 58 ok |
| signing-root | 17 ok | 17 ok | 17 ok | 17 ok |
| share | 220 ok | 220 ok | 220 ok | 220 ok |
| key-change | 64 ok | 64 ok | 64 ok | 64 ok |
| add-device | 5 ok | 5 ok | 5 ok | 5 ok |
| emergency | 118 ok | 118 ok | 118 ok | 118 ok |
| agent | **exit 1**, 85 ok | **exit 1**, 85 ok | **exit 1**, 85 ok | **exit 1**, 85 ok |
| records | 90 ok | 90 ok | 90 ok | 90 ok |
| relay | 44 ok | 44 ok | 44 ok | 44 ok |
| items | 91 ok | 91 ok | 91 ok | 91 ok |
| files | 83 ok | 83 ok | 83 ok | 83 ok |
| locked-inbox | 69 ok | 69 ok | 69 ok | 69 ok |
| locked-drop | 58 ok | 58 ok | 58 ok | 58 ok |
| backup | 81 ok | 81 ok | 81 ok | 81 ok |
| behind | 4 ok | 4 ok | 4 ok | 4 ok |
| join-steps | 15 ok | 15 ok | 15 ok | 15 ok |
| two-device | 128 ok | 128 ok | 128 ok | 128 ok |
| one-device | 51 ok | 51 ok | 51 ok | 51 ok |
| rename | 20 ok | 20 ok | 20 ok | 20 ok |
| refresh | 23 ok | 23 ok | 23 ok | 23 ok |
| cosigner | 90 ok | 90 ok | 90 ok | 90 ok |
| codes | 121 ok | 121 ok | 121 ok | 121 ok |
| login-asks | 56 ok | 56 ok | 56 ok | 56 ok |
| decoy-retired | 15 ok | 15 ok | 15 ok | 15 ok |
| helpers | 14 ok | 14 ok | 14 ok | 14 ok |
| card-scan | not in this script | not in this script | 37 ok | 37 ok |
| wifi-scan | not in this script | not in this script | 6 ok | 6 ok |
| id-scan | not in this script | not in this script | 63 ok | 63 ok |
| ssh | not in this script | not in this script | 37 ok | 37 ok |
| net-lab | not in this script | not in this script | 33 ok | 33 ok |
| whole | not in this script | not in this script | **exit 1**, 912 ok | **exit 1**, 146 ok |

`net-lab` prints its known gap, not a failure: a save in a vault of 1,500 logins takes 1,020 ms off, 1,019 ms on (limit 150). Tailcat and iroh tests are left out by the scripts.
"A session that ends while both are in front opens again" (`cosigner`) did not fail.

## Failures

### 1. `and the next unlock drops the unfilled one` (`AgentTest.swift:643`, `lockLetsGo`)

```
-- agent: a lock lets go of the rotations' passwords
ok    a lock lets go of them
FAIL  and the next unlock drops the unfilled one
```

- **In every unmodified `--agent` run: 14 of 14** (once in each of the four suites, then 5 of 5 off and 5 of 5 on). It stops the section there. In whole runs that got this far it failed in 2 of 3.
- New on this Mac: the test came with `19921bb`, after `6505d9a`, the commit run yesterday.
- On and off alike, because the test uses `AgentRotationsBefore` (the old Swift) directly.

**Cause, shown.** `AgentRotationsBefore` knows an unlock by `ObjectIdentifier(session)`, which is the object's address (`AgentRotationBefore.swift:111`, compared at `:211`, `:246`, `:522`).
At the lock the old session is freed, and the new one can get the same address. "Unlocked again" is then not noticed. In a scratch copy with only the failure's message changed:

```
FAIL  and the next unlock drops the unfilled one (1 waiting, rotations ["started"], grant.session is the new session: true)
```

In a scratch copy that keeps the old session alive over the unlock, so that the address cannot come back, the check passes every time (on and off).

**What it means in the app, by reading, not shown:** with the switch off, a rotation begun before a lock can stay open after the next unlock, and its new password stays in Review.
Its passwords were emptied at the lock, so a page asking within the two minutes of an arm could be handed empty ones. Whether the app's own session gets the same address again was not tested.
With the switch on the core gets `s.unlock`, not the address, so it should not be affected. The same check on `vulti-wip/align-agent-round3` (`23bf363`) is unchanged there.

### 2. `over five accesses the user's own stays (9 changes)` (`AgentTest.swift:887`, `noPasswordPushedOut`)

- Seen whenever check 1 is passed: once in the unmodified whole run (952 ok), and in every scratch run, on and off.
- The check wants 10 changes and no password of the user's lost. It gets 9, and **0 lost**. The tenth is refused with "one more would push one of them out of its history".
- **Why 9:** the test gives the user's last change a date 60 s ahead. The first save after it dates the history again and puts `the user's` *behind* `typed-9`, the password before it.
  So `the user's` is the oldest after 9 changes, one place early, and the tool refuses to push it out. The rule held; the number 10 does not fit this history.
- **For the cloud session to judge:** whether a merge may swap those two entries, or the test's date should change.

### 3. Three-device rename (the known flaky check)

`FAIL  all three devices hold the vault under the new name, unchanged` ended the first whole run with the switch on (146 ok), and one of the three after it.
`--rename` alone: **5 of 5 pass**. Whole runs, switch on, unmodified: 2 of 4 stopped here.

| Unmodified whole run | Result |
|---|---|
| off | 912 ok, then check 1 |
| on, 1 | 146 ok, then the rename |
| on, 2 | 952 ok, then check 2 (check 1 passed) |
| on, 3 | 146 ok, then the rename |
| on, 4 | 913 ok, then check 1 |

### 4. `the next package leaves them out; the logins marked one by one are back` (`ShareTest.swift:207`)

**Once**, in a scratch whole run with the switch on (707 ok), after the member's package is taken again with "Everything" off. **Not on the list of known flaky checks.** The other whole runs that got this far passed it.
`--share` alone, unmodified, on: **5 of 5 pass**. The check does not say which of its two values was wrong; not looked into further.

### Yesterday's failure

`a new access ends the rotations of logins not in it` passes in every run. Cause confirmed as `agent-fixes.md` asks, with `b055451`'s message alone on `6505d9a`:
`FAIL ... (filled false, 2 waiting, said: No such rotation.)`. So it was the two saves left by earlier sections: the test, not the apps.

### Past both checks, and at the parent (scratch copies, not a pass of the branch)

| Copy | Result |
|---|---|
| `6d59c64`, unmodified test, on | `--agent` stops at check 1, 85 ok |
| `6d59c64`, check 1 stepped over, on | stops at check 2, 124 ok, 9 changes |
| merge, both stepped over, `--agent` | on and off: exit 0, 270 ok |
| merge, both stepped over, whole, on | 1,997 ok, exit 0; then 707 ok, exit 1 (failure 4) |
| merge, both stepped over, whole, off | 1,996 ok, exit 0, twice |

"Stepped over": the old session is kept alive for check 1, and check 2 takes 9 or more.

## The rest of "Needs a Mac"

| From | What ran | Result |
|---|---|---|
| `merge.md` | Xcode, Release, `Vulti` (Mac) and `VultiPhone` (iPhone, extensions, watch), arm64, `CODE_SIGNING_ALLOWED=NO` | both `BUILD SUCCEEDED`; 0 errors; 39 and 45 warnings |
| `setup-fault.md` | forced order: `swift-forced-order.patch` on a copy, `--two-device --add-device` | all pass, on and off (128 and 5 ok), as it expected |
| `setup-fault.md` | `engine-test/run.sh prev` | 159 of 159; the "silent guest" total is **2,754 ms** (limit 3,500) |
| `mcp-hang.md` | `mcp update 25 23`, final helper against the Swift of `dda31b4~1` | 6 mismatches, in sessions 2, 10, 11, 12, 14, 24, as it expected |
| `mcp-hang.md` | the same against `dda31b4` | **0 mismatches**, as it expected |
| `agent-fixes.md` | `build-runners.sh OUT 55e70ab wrap` | **exit 1**: `Cut.swift:314:17: error: cannot find 'form' in scope` |
| `agent-fixes.md` | `threeway OUT 20000 61 both` and `attacks OUT both` | with a mended copy of the script: 0 sessions stopped at a difference, no rule broken; **29 attacks, 0 worked** |

- `build-runners.sh` is behind the merge: `Items.form` and `ItemsBefore` came with `align-rules` (`1dfbda6`), and the script does not cut them out. Mended only in a scratch copy (two more cuts). The Kotlin side alone, with the script as it is, gave the same result.
- `threeway` reports one kind of difference it has a rule for: `decided 357 swift: the runner's version`.
- `vb-agent-tools` pins `vulti-core` at `6d59c64` from GitHub, not in this Mac's cache. Built offline in a scratch copy with the merge's own core as a path.

## Not run, and why

- **By hand, in the app** (needs a launched app; not allowed here): the agent sheets (two questions in a row, a double click on Allow, Return, a press held over the grey second, Escape), access gone after a relaunch,
  the `agent-grant` keychain item deleted after an update, `used` from a shell, and the locked-code reading (`locked-code.md`).
- `harness-rules`' comparison with the old Swift: `rules.md` says once at `48ca43b`, not at a newer tip.
- `align-rules-delete-2`: not this branch.
- Workspace tests in dev and convergence (`--ignored`): not in the task; both ran on Linux.
- Signing, a simulator, a device, tailcat and iroh tests, Intel, and the older watches (arm64_32).

## Deviations

- Output under the session's scratch folder, not `/tmp`. Sockets of `mcp update` in `/tmp/vbhm`.
- For Xcode, `VultiFFI` was built here from `W`; `CTailcat` and `CVultiNet` were copied from the main checkout (`crates/vulti-net` does not differ between `3f6bfc1` and the merge). They are in `W/bindings/ios`, ignored by git.
- Copies of other commits were made with `git archive`, not new worktrees. The `mcp` helpers and relay of `8261e5a` are yesterday's builds.
- Load was 1.4 to 5 during the suites in the table, and over 20 at the end of the last scratch whole runs and during the `--share` reruns (other work on the Mac).
- The screen was unlocked at the start and end of every suite. The built apps were taken out of Launch Services; none is registered now.

Logs: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/merge` (this Mac only).
