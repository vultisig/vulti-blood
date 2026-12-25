# harden-mcp-hang on Linux; the sync tie; the passkey rpId

2026-12-25, one cloud session, Linux x86-64, 4 cores, rustc 1.100.1. Finished.

**In short.** `harden-mcp-hang` holds on Linux: no failure is its own. Both findings are confirmed and fixed on two new branches of `vultisig/vulti`, from
`3f6bfc1`: `harden-sync-tie` `0ea129d` and `harden-passkey-rpid` `f6dd82b`. Not merged; no pull request. A new sync finding is fixed on `harden-merge-stamp` `2df18a7` (2a), public too since the owner chose it. A quick store left behind on Mac and iPhone is fixed on a private branch, not compiled (3, D).

## 1. `harden-mcp-hang` at `8261e5a`, first time on Linux

| Run | Result |
|---|---|
| `cargo test --locked -p vulti-relay` | 17 passed (16 and 1), 0 failed |
| relay fmt; relay clippy `-D warnings` | clean; clean |
| `cargo fmt --all --check`; workspace clippy | clean; clean |
| `cargo test --locked --workspace --no-fail-fast` | 751 passed, **2 failed**, 15 ignored |
| desktop, switch on | 424 tests, **1 failed**: `SigningRootTest.thisComputerAsksBeforeAnyDeviceSaves`, "phone 1 set up" |
| desktop, switch off | 424 tests, 0 failed |
| of those, on and off | `BrowserBridgeTest` 20 of 20, `AgentRotationTest` 7 of 7 |
| `SigningRootTest` alone, 5 times on and 5 off | passed every time; a race in the app's setup, `setup-fault.md` (B in section 3) |

The two Rust failures, every run, also with `--test-threads=1`:

```
thread 'a_handshake_held_on_the_heap_is_wiped_when_dropped' panicked at crates/vulti-core/tests/protocol_wipes.rs:130:5:
assertion `left == right` failed: responder
  left: 1
 right: 0
thread 'the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped' panicked at crates/vulti-core/tests/protocol_wipes.rs:90:5:
assertion `left == right` failed
  left: 0
 right: 1
```

They are not this branch's: `align-core` gives the same two. They are the ones in `reports/hardening/handshake-wipe/`.
I found the same on my own: block of 2,392 bytes, offset 1,440, and both tests pass at opt-level 0. Nothing changed here.

### `mcp update 25 23` on the Mac: all six differences are intended (`dda31b4`), none is a defect
Settled on Linux. `reports/hardening/mcp-hang-tools/update-lines` makes the same lines from the harness's own generator and seed (2,003 lines,
41 too long: the Mac's totals), reads them with the old Swift id finder (`22917303`) written out in Rust, and gives them to the real `vulti-relay`.
Every differing line is the generator's "ends as nothing does" case: over 1 MiB, its id first, and it stops inside a string, with no closing `"}`.

| Session | Old id | Now | Bytes, predicted | Bytes, on the Mac |
|---|---|---|---|---|
| 2 | `16.5` | `null` | 0 | 0 |
| 10 | `5e-7` | `null` | 0 | 0 |
| 11 | `[918,<tab>true]` | `null` | -7 | -7 |
| 12 | an object, 36 bytes | `null` | -32 | -32 |
| 14 | `{}` | `null` | **+2** | **+2** |
| 24 | an object, 23 bytes, and a text, 20 bytes | `null`, `null` | -35 | -35 |

- Session 14 is longer because `null` is two bytes longer than `{}`.
- The 64 KiB limit plays no part: the longest id here is 36 bytes. Only `dda31b4` changed the Swift between `22917303` and `8261e5a`.
- **`null` is right.** The line is not JSON; JSON-RPC 2.0 asks for `null` where the id cannot be told, and `docs/SPEC.md` 6.22 says "null ... when the
  line is not JSON to its end". A line that fits and is broken was already treated so. The kind of id does not matter: a whole line with
  the same id still gets it back as sent, in both versions. (JSON-RPC allows numbers, and only advises against fractions; arrays and objects are no ids.)
- The old Swift itself was read and written out, not run. The Mac commands that confirm it are below.

## 2a. `harden-sync-tie` (`0ea129d`)

**Confirmed.** The new test `a_save_after_two_in_one_second_has_the_same_change_times_every_time` (`tests/sync_hardening.rs`)
has two devices edit one login in one second, then saves a new label from 12 fresh sessions over one log. Before the fix:

```
assertion `left == right` failed: what changed with the label
  left: {["label"], ["password", "notes", "label"]}
 right: {["label"]}
```

So by chance the save also said that the password and notes had changed just then, and would beat another device's real,
earlier change of them.

**Fix.** Of two versions with one date, `cached_version` takes the one with the higher record id. That is the order `scan` uses
(`Version::rank`) and the one `tests/merge_fleet.rs` already assumes. The cache is keyed by the record id's bytes, so nothing new is computed.

- **Format:** nothing stored or sent changes shape. Only which of two outcomes, both possible before, is written.
- **Released devices:** they pick at random between the same two, so none can disagree with this that did not already disagree with itself.
- **Both paths:** `sync.rs`, `merge.rs` and `vault.rs` are in the core with the switch on or off; no Swift or Kotlin copy exists.

**Does the mixed-fleet model reach equal seconds? Yes, often, but it did not cover this.** Counted with a scratch copy of
`merge_fleet.rs` (not committed): the two newest versions had one date in

| Test | Merges | Of one second |
|---|---|---|
| `an_older_app_undoes_nothing_this_merge_kept` | 372,727 | 152,598 |
| `every_fleet_settles_whatever_the_order` | 532,125 | 181,562 |
| `long_use_settles_in_every_fleet` | 616,289 | 186,927 |

The model settles all of them, but its own `newest` has the tie-break the app lacked, and it stamps against the merged version,
which the app does not (next point).

**An independent test agrees.** `reports/crypto/vault/stamp_tie.rs` (the Blood vault session's, failing at `3f6bfc1`) passes on `harden-sync-tie`: 1 passed.
The fix is complete as it stands; nothing was added to that branch.

### The first save after a merge says too much changed: `harden-merge-stamp` (`2df18a7`)
Not only on a tie. `reconcile` did not put the version it wrote into the session's cache. The next save of that login was compared
with one of the versions *before* the merge, so what came from the other one counted as changed now.

**It loses a real change.** `tests/merge_stamps.rs`: one device sets the password at 20, another the notes at 21, a third sets a newer password at 30.
The first merges the two at 25 and saves a label at 40. Before the fix, 2 failed:

```
a_save_after_a_merge_changes_only_what_it_changes: password at 20, notes at 21, read 1:  left: "old"  right: "new"
a_locked_label_read_with_a_merge_changes_only_the_label:  left: ("old", "note", "work")  right: ("new", "note", "work")
```

The older password won on every device (the newer one goes to the history). The second test is a label that a locked Edit sets in the very read that merges.

**Fix.** What a read of the log writes (merges, folds, markers, accepted saves) is opened into the cache at once, as the next read would do.
- **Format:** nothing changes in what is stored or sent, or in how versions merge. Only the times in `stamps` are now the true ones.
- **Released devices** read those as they always have. Theirs still write the too-late times until updated, so the fault stays possible for *their* saves.
- **Both paths:** all in the core; no Swift or Kotlin copy takes part.
- **Cost:** none in all: the record is opened now instead of at the next read.
- **Updated and released devices together.** A model of three devices with 60,000 random histories, the same ones for each mix; "wrong" is a field that does not
  end as the value set last:

  | Devices updated | Fields wrong, of 180,000 | Against none updated |
  |---|---|---|
  | 0 | 3,734 (2.07%) | |
  | 1 | 2,614 (1.45%) | 1,144 mended, 24 newly wrong |
  | 2 | 1,446 (0.80%) | 2,319 mended, 31 newly wrong |
  | 3 | 0 | 3,734 mended |

  So **yes, an updated device can now lose where it won before**: a released device's too-late time beats an earlier true one, and the updated device no longer has a wrong
  time of its own to beat it with. A password that loses is in the history; a note or label is not. Test:
  `known_limitation_a_released_apps_too_late_time_still_wins` (at `3f6bfc1` it ends the other way). The model is a scratch one (`reports/hardening/merge-stamp-model.rs`), not the app's code.
- **What is newly wrong, and what comes back.** The kinds are even; the same histories, by field (password, notes, label):

  | Variant, devices updated | Still wrong | Mended | Newly wrong |
  |---|---|---|---|
  | none updated | 1257, 1240, 1237 | | |
  | all fields, 1 | 881, 858, 875 | 385, 389, 370 | **9, 7, 8** |
  | all fields, 2 | 487, 475, 484 | 783, 776, 760 | **13, 11, 7** |
  | all fields, 3 | 0, 0, 0 | 1257, 1240, 1237 | 0, 0, 0 |
  | password only, 1 | 881, 1240, 1237 | 385, 0, 0 | **9, 0, 0** |
  | password only, 2 | 487, 1240, 1238 | 783, 0, 0 | **13, 0, 1** |
  | password only, 3 | 0, 1240, 1238 | 1257, 0, 0 | 0, 0, 1 |

  A password that loses goes to the login's history (as long as there is room). Notes, a label or any other field that loses is gone: nothing keeps it.
- **One of the 24** (seed 3620; device 1 updated, 0 and 2 released). At 34 device 1 sets the notes to v2. Device 2 had not heard of it: at 55 it sets a password after a merge, and
  its version says the *old* notes v0 were set at 55. At 80 and 94 device 1 sets a label after a merge. Before the fix that save falsely dated v2 at 80, which beat 55: v2 stayed, by luck.
  Now it truly says 34, 55 beats it, and the login ends with v0. The notes v2 are gone.
- **A variant with none newly wrong that still mends something: there is none** among fixes to what a save writes. The two tests show it. In
  `a_save_after_a_merge_changes_only_what_it_changes` and in the `known_limitation` one, the saving device has read the same things (password at 20, notes at 21) and makes the same
  save at 40. In the first a true change at 30 must win, so the password may not say more than 30. In the second a false 35 must lose, so it must say more than 35. The device cannot
  know which waits elsewhere. Telling them apart when merging would change the merge rule, which released devices do not have; I did not try it.
- **The owner chose (a)** on 2026-12-25, as the coordinating session passed it on: "push the merge-stamp fix as it is". That session pushed `2df18a7` to
  `vultisig/vulti` as the new branch `harden-merge-stamp`; no pull request. I checked that the public tip is `2df18a7`.
- **Line for the release notes:** "Update Vulti on all your devices. Until every device has this version, a change to a login made on one device can
  still be lost if another device changed the same login before the two had synced."
- **The choices were:** (a) all fields, `2df18a7` as it is: about 48 mended for each one newly wrong with one device updated, and nothing wrong once all are; (b) passwords only: what is
  newly wrong is, but for one label in 180,000 fields, a password still in the history, but notes, labels and the rest stay as wrong as today, also when every device is updated;
  (c) nothing. **I recommend (a)**, with "update all your devices" in the release notes. (b) was measured in the model only, not written.
- It merges cleanly with `harden-sync-tie`, `harden-passkey-rpid` and `harden-mcp-hang`.

## 2b. `harden-passkey-rpid`

**Lead 1: confirmed and fixed** (`f0f29b9`). Before: `"10.0.0.1 ." is taken as Ok("10.0.0.1 ")`. A new passkey with white space
before the last dot of its rpId is now refused, tab and U+00A0 too. Spaces around the whole name are dropped as before.
- **Only creating is stricter.** The two lookups (`pick`, `QuickStore::passkeys`) read the name exactly as before, so a passkey
  already stored as `example.com ` is still read, listed, found by `pick` and signs. My first version refused it there too; the coordinator
  caught that. `a_passkey_stored_with_a_space_in_its_rp_id_is_still_found` passes on `3f6bfc1` and now, and failed on that version.
- `QuickStore::passkeys` never found such a passkey, at `3f6bfc1` either (it trims the name twice). Left as it was.
- All of this is in the core, used by both paths. Android refused such a name before the core saw it (`rpMatchesOrigin`).
- `blood/passkey` copies the old behaviour, and a Blood test pins it: `create` there must follow.

**Finding 8, `okta.com` on `acme.okta.com`: another check, fixed in its own commit** (`f6dd82b`). It is `WebAuthn.rpMatchesOrigin`
in Kotlin, which compares a request's rpId with the page's origin: input validation, no key involved. `SHARED_HOSTING` made every
customer's host its own site, so a passkey that browsers allow, and that 26.6 allowed, was refused.
- Sites are now told apart there by the Public Suffix List alone, as browsers do. Logins are untouched: they stay apart by customer.
- Still refused, and tested: another customer's rpId, `amazonaws.com` from `bucket.s3.amazonaws.com`, `github.io`, `com`, part of an address.
- **For the owner:** this accepts again what the stricter rule refused by accident. `evil.okta.com` may ask for an `okta.com`
  passkey, exactly as browsers let it. If you would rather be stricter than browsers here, drop this commit.
- Apple has no such check of its own (the system does it); the desktop app offers no passkeys.

### For the owner and a cryptographer (not changed)
- **Lead 2:** a stored passkey key of 24 to 31 bytes is accepted and read with zeros in front (`SecretKey::from_slice`; `Passkey::signing_key`).
  `create` always writes 32, so only damaged or foreign data has fewer. Refusing it could make a stored passkey unusable. I only read the code.
- **Lead 3:** the key's hex in the JSON is written by the `hex` crate with a table lookup indexed by secret nibbles. Local cache timing only.

## 3. Suites on the two branches

| Run | `harden-sync-tie` `0ea129d` | `harden-passkey-rpid` `f6dd82b` |
|---|---|---|
| fmt; workspace clippy | clean; clean | clean; clean |
| workspace | 744 passed, 2 failed, 15 ignored | 745 passed, 2 failed, 15 ignored |
| convergence, `--ignored` | 1 passed | 1 passed |
| desktop on | 424 tests, 1 failed (A) | 424, 0 failed |
| desktop off | 424 tests, 1 failed (B) | 424, 0 failed |
| Android on; off | 39, 0 failed; 39, 0 failed | 39, 0 failed; 39, 0 failed |
| engine on: all; retireddecoy; item | 1494; 107; 112: all passed | 1 of 1496 failed (C); 107; 112 passed |
| engine off: all; retireddecoy; item | 1 of 1494 failed (D), again 1 of 1494 (C); 107; 112 passed | 1 of 1496 failed (C); 107; 112 passed |

The two workspace failures are the `protocol_wipes` ones of section 1, at the base and on both branches alike:
`test result: FAILED. 4 passed; 2 failed; 1 ignored; 0 measured; 0 filtered out`.

**So no full desktop run and no full engine-off run of `harden-sync-tie` was free of failures, nor a full engine run of `harden-passkey-rpid`.** I pushed them all
the same: none of A to D is in code the branches change, and each passes when repeated. Two suites always shared the 4 cores. "Base" is `3f6bfc1`.

| | Failure | Repeated | What it is |
|---|---|---|---|
| A | `DesktopLoopbackTest.sharingWithAnotherAccount`, line 716 | alone 6 of 6 here, 6 of 6 on `8261e5a` | Known race in the test (`alignment/combined.md`): the owner's app puts its file back before the test looks. `688c02d` made only the next look wait. |
| B | "phone 1 set up", in 0.2 s, in two different tests: here and once on `8261e5a` | the two classes: base off 6 of 6, here on 2 of 2, off 2 of 2; `SigningRootTest` alone on `8261e5a` 10 of 10 | **A real race in the app's setup**, found by another session: `setup-fault.md` 1. |
| C | "silent guest: the host stops waiting", 3,692 to 3,749 ms | group `prev` on a quiet machine: base 3 of 3, here 3 of 3 | Must take under 3,500 ms. Takes 3,193 to 3,271 when quiet: too thin a margin for this machine (also in `setup-fault.md`). |
| D | "quick race: the rebuild that was running writes no quick store (1 writes)" | alone: base 25 of 25, here 25 of 25; passed in the four other full runs | A gap in the engine that the apps do not reach, see below. |
| E | "Use for Get and Add on", two checks: only at the base, in one engine run on a heavily loaded machine, stopped at 9 minutes | passed in all five full engine runs since | The test gives one approval a short time; probably load, not shown. |

A's test wants its own small fix; none made here.

### `harden-merge-stamp` `2df18a7`
Public as `harden-merge-stamp` (2a). **No new failure.**

| Suite | Result |
|---|---|
| fmt, clippy (`-D warnings`) | clean, at `2df18a7` |
| Rust workspace | 745 passed, 2 failed, 15 ignored. The two are the known `protocol_wipes` tests, which fail at the base too. |
| `merge_stamps` | 3 of 3 at `2df18a7`; 2 of the 3 failed before the fix |
| Convergence, native | exit 0, exit 0 |
| Engine, switch on / off | 1,494 + 107 + 112 checks passed / the same |
| Desktop, on / off | 424 of 424 / 424 of 424 |
| Android, on / off | 39 of 39 / 39 of 39 |

The workspace run began at `d32a826`, before the third test (`known_limitation_…`) was added; `2df18a7` differs from it by that test
alone (one test file, +44 lines). fmt, clippy, `merge_stamps` and `sync_hardening` (32 of 32) were run again at `2df18a7`; the whole workspace was not.

### D: a quick store left behind by a deleted main vault (`vulti-wip/harden-quick-race`, private repo only)
**Correction.** An earlier version of this report said that the released Android and desktop apps leave the store behind. I had not
checked how they call it. They do not, as far as I can find.

| | Where the main vault goes while a rebuild writes | Fixed |
|---|---|---|
| Android, Windows, Linux (`engine/Quick.kt`) | A gap in the engine. The apps close it: `lock()` calls `quick.locked()` before `Vaults.delete`, and the rebuild asks for that under the lock it writes under. "Use for Get and Add" off has no caller in the apps. The failing test, and the one suite failure, call `clearMain` first. | `885bc1c` |
| Mac, iPhone (`UnlockedDevice.scheduleRebuild`), **by reading, in v26.6 too** | **Reachable.** After a rebuild it erases the store `if self.quick == nil`, but `_quick` is never cleared, so that never runs. Deleting the main vault during a rebuild (seconds in a big vault, for example just after unlock) leaves `quick.bin`, sealed to the device's key. | `d8799c3`, **not compiled** |

- **Kotlin fix:** `Vaults.whileMain` asks whether it is still *this* vault and writes, under the lock `clearMain` and `setMain` hold. The rebuild, a package's
  rebuild, a locked save and a new passkey all go through it, but for a member's own stores. Four new checks in the engine test `quickrace` failed before
  (21,201 bytes left; the same under another main vault; 1,341; 1,191) and pass with the switch on and off, 99 of 99.
- **Swift fix:** after all of it is written, it asks whether the vault is still the main one, and erases if not. `clearMain` and `setMain` remove the stores again after the vault
  has changed. A test is in `Harness/VaultsTest.swift`. Neither was compiled.
- **The switch** makes no difference: this is app code, the same with it on and off.
- No format, sealing or key step changes.
- **Not fixed, for the owner (keys; by reading):** on Mac and iPhone any ordinary "Delete vault" leaves `ssh-root.bin` (this device's sealed share of the signing root) and
  `quick-memo.bin`. Only `QuickTier.erase` removes them, and nothing called it.
- Suites: on `d8799c3`, Linux, **no new failure**: fmt and clippy clean; Rust workspace 743 passed, 2 failed (the known `protocol_wipes`), 15 ignored;
  convergence and native exit 0; engine 1,498 (the 1,494 and the four new checks) + 107 + 112 passed, on and off; desktop 424 of 424, on and off; Android 39 of 39, on and off.
  None of this compiles or runs the Swift.

## Things to know
- My first `native` runs used the older `suite.sh`, which built libtailcat: it cloned `tailscale/tailcat` at the pinned commit and fetched its
  Go modules. The script no longer does that by default. No other download beyond Cargo's, Gradle's and Maven's declared ones.
- Maven Central answered `429 Too Many Requests` to the first desktop runs. That is the machine, not the code; later runs went through.
- The commits end with `Co-Authored-By: Claude Opus 5.6` (the first three on the public repo with a session link too; none since), not with the
  `Claude Fable 5.2` line of the brief: that is the model that did the work.

## Needs a Mac
- `8261e5a`: done there (`mac-verify.md` 5) but for the reading above. To confirm it, with `S/OUT2` as in that section, the Swift of the commit
  just before `dda31b4` as the reference, then the Swift of `dda31b4` itself:
  ```
  git -C VULTI worktree add --detach S/w dda31b4~1        # then again with dda31b4
  (cd S/w && swiftc -O -D DEBUG -swift-version 5 -o S/OUT2/swift-mcp apple/MCP/main.swift apple/Helpers/Relay.swift apple/Shared/Core/RawJSON.swift)
  VB_HELPERS_BIN=S/OUT2 VB_HELPERS_TMP=/tmp/vbh S/OUT2/mcp update 25 23
  ```
  Expected: `6 mismatches` in sessions 2, 10, 11, 12, 14, 24 with `dda31b4~1`; `0 mismatches` with `dda31b4`.
- `harden-sync-tie`, `harden-passkey-rpid`, `harden-merge-stamp`, and `vulti-wip/harden-quick-race` first of all (its Swift was never compiled): the unmodified Apple harness and the six typechecks, switch on and off. Only `harden-quick-race` changes Swift files (four).
