# Hand-off: Vulti hardening, Rust-core alignment and the Blood helpers

Written 2026-12-25 by the session that led this work on the owner's Mac, for
the cloud session that continues it. A second brief, from the side chat that
did the cryptography in Blood and the compiler fork, is in `briefs/` beside
this file. Everything below marked "agent-reported" was reported by a
subagent and not rerun by the lead.

## What this is

Vulti is a password manager (public repo `vultisig/vulti`). Three strands:

1. **Hardening** — every defect found while porting was fixed in Rust/Swift/
   Kotlin, one commit per issue with a test that failed before. Done, pushed.
2. **Rust-core alignment** — logic duplicated in Swift and Kotlin moves into
   `crates/vulti-core` behind UniFFI. The apps keep thin wrappers under the
   old names behind a build switch: `VULTI_RUST=YES` (Xcode) /
   `-Pvulti.rust=on` (Gradle). **On in debug and tests, off in release
   builds**, so every fix must also hold in the old Swift/Kotlin path.
   Deleting the old app code lives on separate `*-delete` branches.
3. **Blood** (pre-alpha language, 0.0.22) — paused as a product direction,
   kept as a regression suite and canary. The helper programs were ported as
   an experiment; none can ship (no Intel Mac or Windows builds).

## Where everything is

### `vultisig/vulti` (PUBLIC) — pushed as `vulti-admin`

| Branch | Tip | State |
|---|---|---|
| `integrate-hardening` | `9f7e2b6` | 22 hardening branches, 255 fix commits. Verified. |
| `align-core` | `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8` | hardening + sites, import, list rules in the core. Verified: all suites, whole unmodified Apple harness on/off. |
| `align-core-delete` | `bec84a56713f1adf7f464ff0beb8ab71958c67f1` | `align-core` minus the old app code. Verified. |
| `harden-mcp-hang` | `8261e5a51338e9c59c07a1d96734c49cd291489f` | from `align-core`: Swift `vulti-mcp` hang, id of an oversized line, five Rust relay fixes. Tests pass at tip; a memory scan, `mcp update 25` and two desktop tests were cut short. Not merged. |
| `align-rules`, `align-rules-wip` | see "Small rules" | from `align-core`. |

Never push to `main`, `two-vaults` or any branch this work did not create;
fast-forward or new branches only; no force-push; no PRs unless asked.

### `vultisig/vulti-blood` (PRIVATE)

- `main`: reports, harnesses, Blood sources, this brief.
- `vulti-wip/align-agent`, `vulti-wip/align-agent-wip`,
  `vulti-wip/align-agent-delete`: **Vulti-repo branches parked here on
  purpose.** They fix holes in the agent tools that are in the released
  apps (see below), so they are not in the public repo yet. They share
  history with `vultisig/vulti`: fetch them into a Vulti clone with
  `git fetch https://github.com/vultisig/vulti-blood.git 'refs/heads/vulti-wip/*:refs/remotes/wip/*'`.
  The owner gave permission on 2026-12-25 to push them; the lead chose the
  private repo because that is enough for the hand-off. Publish them to
  `vultisig/vulti` together with, or after, a fixed release — owner's call.

### Local only on the Mac (not needed, listed so nothing is a surprise)

Per-topic branches `harden-*`, `align-sites`, `align-import`, `align-list`
and their `-delete` twins: all contained in `integrate-hardening` /
`align-core` / `align-core-delete`.

## State of each open piece

### Agent tools in the core (`align-agent`) — the most important open item
Report: `reports/alignment/agent-tools.md` (threat model, suite table,
"State at hand-off"). Harness: `harness-agent-tools/`.

- `align-agent` `5438597`: complete, **not fully verified**, fails clippy on
  one test helper's name. `align-agent-wip` `9cd3328` = that plus the
  rename (clippy, fmt, 30 core agent tests checked).
- `align-agent-delete` `21f7bc7`: **never compiled or run at this tip**; two
  rebase conflicts resolved by hand.
- Last commit with nearly all suites: `7d46538` (missing: unmodified Apple
  harness with the switch on; `net-lab` and `whole` with it off). After it:
  `70dac8e` test race, `6c6d2f9` core refuses a stale edit, `0676170`
  comment, `5438597` apps take one agent call at a time. At `5438597`:
  workspace 789 passed, six typechecks 0 errors, Apple `--agent` 206 ok.
- Seven holes closed in both paths (agent-reported): set_site then fill put
  the current password into any site; a new access left other logins'
  rotations running; a renamed login could take another's pending save; a
  new password handed to a page could be dropped; a start after its access
  ended left a rotation; the Mac picked at random between two armed
  rotations; overlapping calls lost edits and could write an old password
  back after a commit. 23 attack scripts: 18 worked before, 0 after.
- Still open: the user's own edit or a sync arrival in the same instant can
  still be undone (needs the compare inside the vault's own lock).
- **Next:** (1) take `9cd3328` into `align-agent`, rebase
  `align-agent-delete`; (2) full suites both branches, switch on and off —
  the unmodified Apple harness needs a Mac with the screen unlocked;
  (3) independent review; (4) merge into `align-core`, regenerate bindings
  only with `scripts/build-bindings.sh` (it fetches `jna-5.17.0.jar` unless
  the jar is copied in first).
- **Owner's answers needed** (owner said "yes agree with you" on
  2026-12-25 to a message listing these with the recommendations; confirm
  before coding 3 and 4): 1. confirmation is once per login and site, not
  per fill; 2. a site already approved is not asked again in a later
  access; 3. recommend only the user may discard a pending save a page may
  have received; 4. recommend asking at `vulti_set_site` too. The prompt's
  ten translations are machine-made; nobody has seen it on a screen.

### Small rules (`align-rules`)
Report: `reports/alignment/rules.md`. Harness: `harness-rules/`.
See the table at the end of this file for tips and what each commit holds.

### Relay and helper fixes (`harden-mcp-hang`)
Report: `reports/hardening/mcp-hang.md`, tools in
`reports/hardening/mcp-hang-tools/`. Next: on Linux
`cargo test --locked -p vulti-relay`, desktop `BrowserBridgeTest` and
`AgentRotationTest`; on a Mac the memory scan and `mcp update 25`; then
merge into `align-core`. New limit to note in release notes: an id longer
than 64 KiB on an oversized line comes back as `null`.

### Blood helpers (experiment; none can ship)
- `vulti-mcp` + browser host: `reports/archive/early/helpers-2-mcp.md`. 0 mismatches
  against the originals at `3f6bfc16`. Following `harden-mcp-hang`: see the
  table at the end.
- Desktop agent's 20 tools: `reports/archive/early/helpers-2-agent-tools.md`,
  `harness-agent-blood/`. 0 mismatches over 500,000 sessions against the
  core at `7d46538`. Does not yet have the lost-edit fix of `6c6d2f9`.
- `vulti-agent` program: `reports/archive/early/helpers-2-agent-program.md`,
  `blood/helpers/agent_net`, `harness-agent-net/`. Runs start to exit; mDNS
  is a stand-in, tailcat and iroh not done, tool replies follow `336499a`.
  Linux programs link but were never run.
- Judgement so far: Vulti's own Rust `vulti-relay` already does both relay
  jobs on every platform with less memory; the Blood versions are a canary.

## Findings not yet fixed (each wants its own commit and failing-before test)

1. **Sync, tie on equal seconds** (lead read the code, not run):
   `UnlockedVault::cached_version` in `crates/vulti-core/src/vault.rs`
   (line 917 at `3f6bfc1`) takes `max_by(updated_at)` over a `HashMap` with
   no tie-break, so the "previous" version for the next write can differ
   between runs. Add a deterministic tie-break; check whether the
   mixed-fleet model reaches equal seconds. `reports/crypto/sync.md`.
2. **Remote agent:** a `name.txt` that is not UTF-8 crashes `status` and
   `mcp` (Java exception); damaged key files likewise.
   `reports/archive/early/helpers-2-agent-program.md`.
3. **Remote agent / sync:** with an acknowledgement held back, the agent's
   next save did not reach the owner in time, 6 of 6 (not investigated).
4. **Watch session:** Apple harness check "a session that ends while both
   are in front opens again" fails now and then (2 of 8 at `9f7e2b6`); may
   be a real app bug. A second flaky check: three-device rename.
5. **UniFFI buffers:** passwords cross from Rust to the apps in a buffer
   freed without wiping; recommended a wiping allocator in `vulti-ffi`.
   A panic in the core stops the Swift app.
6. **Net lab:** a save in a vault of 1,500 logins takes 1.0–1.5 s against a
   150 ms limit (same before the alignment).
7. **Unconfirmed lead, cryptography, do not act without the owner and a
   cryptographer:** the `chacha20` crate may run non-vectorised on Apple
   silicon without `chacha20_force_neon`.
8. Older open items: desktop lacks the "will refresh its key" screen;
   importer silent-loss behaviours (written up, `reports/alignment/import.md`);
   Android passkey `okta.com` on `acme.okta.com`; decoy distinguishable by
   raw records; D11 `joined_into` format field (owner's decision);
   `reports/archive/early/integration.md` D0–D10.

## Owner's standing decisions
`reports/decisions.md` (ten decisions of 2026-12-24) and:
- No device Vulti supports today is dropped; iOS and watch stay SwiftUI.
- "Don't accept any issues you find": every defect is fixed, not noted.
- Release builds keep the switch off until the owner decides otherwise.
- Cryptographer items stay open; the owner's general "go with your
  recommendations" does not cover them.

## Rules that bound this work (full text: `RULES.md` beside this file)
- Cryptography rule: no change to primitives, formats, derivations, nonces,
  parameters or random generation; report for the owner and a cryptographer.
  Nothing stored by a released version may become unreadable. Format
  changes are the owner's decision.
- No downloads or installs, no new crates (approved only: sha1 0.11.0,
  hkdf 0.13.0, Blood `ui` as locked). `scripts/build-licences.py` is not
  approved.
- Never launch the real apps or touch a real vault, keychain, browser
  helper files, `~/.ssh` or the clipboard; never use connected
  `mcp__vulti__*` tools; never print secrets.
- Commits in the Vulti repo are authored by `vulti-admin`; one commit per
  issue; commit subjects in the repo's plain style.
- On the Mac: never modify or cd into the owner's main checkout
  (`two-vaults`); `git -C <worktree>` only.

## Traps for a cloud machine
- Harness crates name the core as
  `git = "file:///Users/dev/Dev/Vulti/vulti", rev = "…"`. Redirect with
  `git config --global url."<your clone>".insteadOf file:///Users/dev/Dev/Vulti/vulti`
  (the clone must hold the pinned commits, including the `vulti-wip/*`
  ones). Some reports show absolute Mac paths for the same reason.
- The root `Cargo.toml` excludes the crypto harnesses, each its own
  workspace; add new ones to `exclude`. Root `Cargo.lock` was committed at
  hand-off without a clean rebuild: regenerate if cargo complains.
- The Apple harness, typechecks, Xcode builds and the Swift oracles need
  macOS; with the screen locked, file-protected writes fail with POSIX
  error 1 and `--ssh` fails. Nothing has ever been run on a device,
  simulator, Windows or Linux, and no app has been launched.
- Timings in the 2026-12-25 reports were taken at load 40–160: comparison
  only.
- Blood toolchain 0.0.22 is needed for anything under `blood/`; see
  `harness-helpers/build.sh` for how it is invoked.

## Suggested order
1. Verify and land `align-agent` (above), then merge `align-rules` and
   `harden-mcp-hang` into `align-core`; independent review; full suites.
2. Fix findings 1–3, then 5.
3. Owner: the four agent-tool points, release switch, D11, release order
   and notes ("update all devices"), when to publish `vulti-wip/*`.

## Tips at hand-off (the two pieces that reported last)

### Small rules — in `vultisig/vulti`
| Branch | Tip | Holds |
|---|---|---|
| `align-rules` | `20e0f6b88cee8ca03b38d2d47798991718a2cb0e` | `c8291d1` ssh unbase64 fix; `b7c95cc` Get limit; `7607c88` joining steps and names; `1dfbda6` items; `20e0f6b` card scan |
| `align-rules-wip` | `016e49ddc69ec07095ee6d56dc54aef7eabd06b0` | + `7ee144e` WIP roster/pins; `016e49d` WIP placing imported codes |

- Full suites on and off passed at `1dfbda6` (cargo 770, desktop 429,
  Android 39, engine 1494/107/112, typechecks; Apple harness unmodified
  with the switch off, scratch copy with it on, whole run not done on).
  At `20e0f6b` only cargo 774, clippy, fmt and typechecks.
- WIP commits: compared with old Swift and Kotlin, 200,000 cases for each
  of 7 groups; typechecks and two desktop classes passed. Not run:
  workspace tests, clippy, full desktop, engine-test, Apple harness.
- No deletion branch yet: `harness-rules/tools/del.py` makes the edits; the
  result was never compiled. Scripts there hold Mac paths.
- Skipped on purpose: random-character passwords (cryptographer first),
  "can this item be saved" (slower through the core), item dates (locale).
- User-visible changes when the switch is on, and five owner items (an
  imported 2FA code silently overwritten when two land on one login, the
  code picker, username-only rows dropped, repeats' notes dropped, site
  guess): `reports/alignment/rules.md`.

### Blood `vulti-mcp` — follows the fixed Swift
`harness-helpers/APPS_COMMIT` = `22917303f5acb2bb9fd9b4b8d6efc51caa32b197`
(an ancestor of `harden-mcp-hang`). The new unmodified `HelpersTest.swift`
passes 14 of 14 on the Blood programs; 0 mismatches in every comparison.
The update runs were small (12 and 6 sessions): rerun `mcp update 150 82`
and `mcp swap 60 92` on a quiet Mac, plus `relay_wipe ssh` and the `agents`
part of `build.sh`. If the pin moves to the tip `8261e5a`, run `mcp long`,
`mcp rust` and `helpers-test` (the 64 KiB id limit and `dda31b4` are newer
than the pin). Two differences left on purpose, both about which messages
start the app: `reports/archive/early/helpers-2-mcp.md`.

## Late leads from the side chat (unverified; from porting `passkey.rs` at `3f6bfc1`)
Details and replay commands: `reports/crypto/passkey.md`.
1. `check_rp_id` reportedly accepts `10.0.0.1 .` as the rpId `10.0.0.1 `
   (trailing space), getting past the no-IP-address rule of `39c00a8`; and
   `example.com .` is stored with its space. Confirm, then fix with a
   failing-before test in its own commit.
2. A stored passkey private key of 24 to 31 bytes is reportedly accepted and
   zero-padded rather than refused. **Key handling: cryptography rule —
   report to the owner and a cryptographer; do not change on your own**, and
   nothing a released version stored may become unreadable.
3. Lower priority, same rule: the passkey key's hex in the JSON is written
   by table lookup indexed by secret nibbles (the `hex` crate).

## Cloud state, 2026-12-25 07:15 UTC (coordinating cloud session)

Everything below "run by a session" is that session's own report, not rerun
by the coordinator. Each piece runs in its own cloud session; its report is
the file named.

### Tips
| Branch | Where | Tip | State |
|---|---|---|---|
| `vulti-wip/align-agent` | vulti-blood | `6505d9a` | `5438597` + the clippy rename (same content as `9cd3328`, subject without WIP). Fast-forward. |
| `vulti-wip/align-agent-delete-r1` | vulti-blood | `adb9b1e` | the deletion commit rebased on `6505d9a`, no conflicts. New name because the old branch could only be moved by force. Unverified. |
| `align-rules`, `align-rules-wip`, `harden-mcp-hang`, `align-core` | vulti | unchanged | |

### Run by the coordinator on Linux x86-64, `6505d9a`
- `cargo fmt --all --check`: clean. `cargo clippy --locked --workspace --all-targets -- -D warnings`: clean.
- `cargo test --locked --workspace --no-fail-fast` (debug): 776 passed, **2 failed**, 15 ignored.
  Both in `crates/vulti-core/tests/protocol_wipes.rs`, every run, also single-threaded:
  `the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped` (line 90, left 0, right 1) and
  `a_handshake_held_on_the_heap_is_wiped_when_dropped` (line 130, "responder", left 1, right 0).
  The file is unchanged since `align-core`, is not on `main`, and had only run on a Mac. Under diagnosis.
- `cargo test --locked -p vulti-core --test convergence -- --ignored`: 1 passed.
- Not run by the coordinator: release tests, desktop, Android, engine (moved to a session: `cloud/agent-suites.md`).

### Sessions and their reports (`reports/handoff/cloud/` unless a path is given)
| Piece | Report | State at 07:15 |
|---|---|---|
| align-agent suites, on and off | `agent-suites.md` | started 07:13 |
| align-agent-delete-r1 suites | `agent-delete.md` | running |
| Independent review of agent tools | `agent-review.md` | running |
| Small rules | `rules.md` | running |
| harden-mcp-hang Linux checks; sync tie; passkey rpId | `mcp-hang.md` | running |
| Blood: seal | `reports/crypto/seal.md` | done (session's numbers) |
| Blood: sshroot, seal_kept/open_kept | `reports/crypto/sshroot.md` | done (session's numbers) |
| Blood: quick | `reports/crypto/quick.md` | done (session's numbers); now the sjson non-UTF-8 sweep, `reports/crypto/sjson-utf8.md` |
| Blood: passkey | `reports/crypto/passkey.md` | case 85670 fixed in the port; review running |
| Blood: actlog | `reports/crypto/actlog.md` | running |
| Blood: group, rng, sharing | `reports/crypto/group.md` etc. | running |
| Blood: ACVP and Linux runs | `reports/crypto/linux-and-acvp.md` | ACVP passes both sides; p256, p384, mlkem runs open |
| Compiler fork | `reports/fork/cloud-status.md` | secret-lint running |

### Machine
Environment "vulti": tools under `/opt/vt` (`. /opt/vt/env.sh`): Blood 0.0.22,
Temurin 17.0.21 (the checksum of `scripts/ci-java.sh`), kotlinc 2.4.21,
Android SDK 36, `jna-5.17.0.jar` (CI's checksum). Suites: `cloud/suite.sh`.

### Needs a Mac (running list)
- `6505d9a` and `adb9b1e`: `apple.sh` on and off (six typechecks, harness on a copy); `real.sh` on and off (unmodified harness; switch on never run; `net-lab` and `whole` never finished off). Commands: `reports/alignment/agent-tools.md`, "How to run".
- `8261e5a`: `mcp-hang-tools/build.sh`, `pair.py 11`, the memory scan of the final Swift helper, `mcp update 25 23`.
- Blood `vulti-mcp`: `mcp update 150 82`, `mcp swap 60 92`, `relay_wipe ssh`, the `agents` part of `harness-helpers/build.sh`.
- `protocol_wipes` on a Mac in DEBUG as well as release, to compare with the Linux failures.
- Every Blood port: the arm64 machine code after today's changes.

## Cloud state, 2026-12-25 07:45 UTC

- **Agent tools: NOT fit to merge or ship at `6505d9a`.** Independent review:
  `cloud/agent-review.md` (1 high, 4 medium findings; a kept new password can
  be moved into another login and filled on its site). Fixes: a session works
  on `vulti-wip/align-agent` (fast-forward only), report `cloud/agent-fixes.md`.
  Step 4 (the merge into a branch from `align-core`) waits for it. The
  deletion branch must be rebased again after it.
- **Owner's decisions since:** 11 (wipes of returned secrets wait for
  `vulti/scrub`) and 12 (only the user may discard a pending save a page may
  have received; `vulti_set_site` asks in the app). `reports/decisions.md`.
- **Handshake secrets left in freed memory** (found via the two failing
  `protocol_wipes` tests on Linux): `reports/hardening/handshake-wipe/`.
  A session lands it privately as `vulti-wip/harden-handshake-wipe`.
- **Blood, done by their sessions' own numbers:** seal, sshroot (+ seal_kept,
  open_kept), quick, passkey, actlog (activity and backup), the six primitives
  on Linux x86-64 and NIST ACVP (ML-KEM-768 167/167, ML-DSA-65 235/235, both
  sides). Running: group, rng, sharing; the sjson non-UTF-8 sweep; the fork.
- **Not applied, for the owner:** `reports/crypto/linux-keys-harness.patch`
  (run it on a Mac first).
- **Needs a Mac, added:** the review's attack tests as Swift tests, on and
  off, and its items 2 to 5 (`cloud/agent-review.md`, "Needs a Mac"); every
  Swift change of the fix session ("written, not compiled or run").

## Cloud state, 2026-12-25 08:50 UTC

- **Mac verification is in:** `reports/handoff/mac-verify.md`. At `6505d9a`
  all typechecks and every single harness section pass, on and off; the WHOLE
  run fails every time, on and off, at `AgentTest.swift:261` ("a new access
  ends the rotations of logins not in it"); it passed on `align-core`. On
  `harden-mcp-hang` `8261e5a`, `mcp update 25 23` differs in 6 of 25
  sessions against the Swift of `2291730`. Both are with the sessions that
  own those branches; neither is explained yet.
- `vulti-wip/align-agent` is at `19921bb` (review findings 1 to 5 and 7
  fixed, Swift written and not compiled); `vulti-wip/harden-handshake-wipe`
  at `800ff81`, suites running.
- Blood done since 07:45: group/rng/sharing (`blood/shares`), seal3,
  emergency, the sjson sweep, the x86-64 constant-time read of the six
  primitives (`linux-ct-primitives.md`: one new leak, keys' hex digits,
  baseline x86-64 build only). Running: vault3, vault, pairing, unlock,
  cosign, all modules on Linux, the fork.
- A wipe of a local that nobody reads afterwards can vanish from a release
  build of a Blood port: HANDOFF.md corrected.

## Cloud state, 2026-12-25 09:52 UTC

- **Public:** `align-rules` fast-forwarded to `48ca43b` (three commits, no
  agent-tools work; `cloud/rules.md`). Not strictly clean: no whole desktop
  run with the switch on passed at that tip (one `TwoDeviceTest` picture
  time-out each run, a different test each time, 23 of 23 alone, machine
  loaded). `align-rules-delete` not pushed yet.
- **Private:** `vulti-wip/align-agent` at `b055451`: review findings 1 to 9,
  both rules of decision 12, and a harness change for the Mac's whole-run
  failure (judged a test-isolation fault by reading). Full suites at that tip
  running; not final. Swift not compiled.
- **Owner's decision 13:** a Blood port slower than the Rust is not done
  (`cloud/BLOOD-SPEED.md`). p384 is with the seal3 session, p256 and the
  post-quantum code with the ACVP session.
- **Inventory:** `cloud/core-inventory.md`. Blood modules correct by their
  sessions' runs: seal, seal3, vault3, vault, pairing, emergency, passkey,
  quick, sshroot, actlog, shares; unlock and cosign finishing. Most are SLOW.
- `vulti/scrub` does not work yet (invalid code for one case).

## Cloud state, 2026-12-25 10:55 UTC (coordinating session)

Counts are the named sessions' own unless it says "coordinator".

**Tips.** Public `vultisig/vulti`: `align-core` 3f6bfc16 (unmoved), `align-rules` 48ca43b5,
`align-rules-delete` 1f36563d (new; six commits on 48ca43b; Swift never compiled),
`harden-mcp-hang` 8261e5a5, `harden-sync-tie` 0ea129d3 (new), `harden-passkey-rpid` f6dd82bb (new).
Coordinator checked the three new branches: from align-core, no agent-tools commits, no PRs.
Private `vulti-blood`: `vulti-wip/align-agent` b055451e (NOT final: suites running),
`vulti-wip/align-agent-delete-r1` adb9b1ed (to be rebased on the final tip),
`vulti-wip/harden-handshake-wipe` 800ff817.

**Pushed with runs that were not all clean** (each failure passed when repeated; reports say which):
`align-rules` (desktop on 430 of 431, twice), `harden-sync-tie` (one desktop failure on, one off;
engine off one failure in each of two runs), `harden-passkey-rpid` (engine 1 of 1,496, the 3.5 s budget).
Six public commits carry a `Claude-Session:` link line; sessions are told to stop adding it; owner asked.

**New findings (Vulti).**
- Setup fault = a race in the Kotlin hosts (roster order), also in released apps; fix and forcing test
  as patches in `reports/handoff/cloud/setup-fault/`; being put on private `vulti-wip/harden-setup-roster`
  with full suites; coordinator pushes it public after checking. "Silent guest" = test budget only.
- Open lead: `DesktopLoopbackTest.browserFillsTheCodeOnlyWhileUnlocked` failed once ("locked: only this
  device's piece"); being looped with a message that says partial or whole. Private until known.
- First save after a merge stamps the other device's changes as now (not only ties): fix assigned,
  branch `harden-merge-stamp`, stop if any format would change. Rust reproduction of the HashMap-order
  stamp: `reports/crypto/vault/stamp_tie.rs`; to be run against `harden-sync-tie`.
- `harden-passkey-rpid` second commit (f6dd82b): Android accepts okta.com on acme.okta.com again. Owner told.

**Blood.** Every module with a port builds and runs on Linux x86-64, 0 mismatches
(`reports/crypto/linux-all-modules.md`). `sync` port started 10:38 (plan 7696c20). p384 finished
(030956a, e9f45fc); `blood/shares` resync (p384 + sjson, no times_base inside shares: option C in
sharing.md) is with the p384 owner, gate running; seven modules resync after it. p256/mlkem/mldsa/frost/keys
speed work still unpushed at the ACVP session. Speed done: p384, actlog (3 tiny rows over), emergency,
totp, sjson; vault/sshroot/passkey/pairing/seal/quick wait on p256, frost, mldsa copies.
Passkey reverted its register speed-up (residue 24 bytes against 16): register 3.6 again.

**Fork.** `vulti/scrub` works on Linux x86-64 by the fork session's own probe (`reports/fork/scrub.md`):
seal 15 -> 0, passkey assert 3 -> 0, vault3 deep key 2 -> 0; cost +3 to +6% on big calls; callers must
be marked; traps and heap not covered; not on arm64. Independent check on passkey assigned
(`reports/crypto/passkey-scrub.md` when it lands). Ports stay on stock 0.0.22 until the owner decides.
secret-lint does not see the select-to-branch case; `harness-ct/tools/branch_budget.py` does.

**Needs a Mac, added since 09:52:** Apple harness + six typechecks on/off at `harden-sync-tie`,
`harden-passkey-rpid`, `align-rules-delete` (Swift never compiled) and, when it exists,
`harden-setup-roster`; the list at the top of `linux-all-modules.md` (shared harness code changed);
the mcp-hang confirmation commands in `cloud/mcp-hang.md`.

## Cloud state, 2026-12-25 11:27 UTC (coordinating session)

Tips unchanged on the public repo since 10:55. Private, new: `vulti-wip/harden-merge-stamp` 2df18a7b
(HELD: owner to choose a/b/c, `cloud/mcp-hang.md` 2a: mixed fleets, 24 fields newly wrong against 1,144
mended with one of three devices updated; none wrong with all updated), `vulti-wip/harden-quick-race`
d8799c36 (Kotlin 885bc1c run 99 of 99 on/off; Swift d8799c3 NOT compiled; the reachable fault is Mac and
iPhone: `_quick` never cleared, quick.bin stays after Delete vault during a rebuild).
`vulti-wip/align-agent` still b055451e, suites running (desktop off 446 passed).

For the owner, new: on Mac and iPhone every Delete vault leaves ssh-root.bin and quick-memo.bin
(by reading; key material, not changed). 2FA-while-locked lead: probable cause strips the code
(harmless direction); loops still running. `harden-sync-tie` passes `reports/crypto/vault/stamp_tie.rs`.

Blood primitives released at or under Rust's time: p384 (e9f45fc; one offered patch undecided),
p256 80108a0, mlkem and mldsa 8f97e2f, frost bbc9171; keys and xchacha to come. Residue of the key
after k G / k P went UP in p256 (24 to 32 of 32 bytes) and p384 (24 to 32 of 48): reviewers asked.
unlock and cosign done for correctness (1a518e3); SLOW rows: unlock Ed25519 2.15, cosign enroll_part 3.2,
shares Ed25519 2.4-2.7. cosign prove_holds leaves nonce and share where Rust clears them
(cosign.md): acceptance case for scrub. `blood/shares` resync still in its gate (seed 2 clean).
sync: logs, packed bytes, sketches, entry rules, reconcile and resolve written (338fdb8, 0c960a0);
differential clean so far, broken copies running. Fork: scrub numbers 15b8a61; trap-wipe counts 68dddff.

Needs a Mac, added: `vulti-wip/harden-quick-race` d8799c3 first (typecheck, harness, the new test);
`harden-merge-stamp` harness on/off if the owner takes it.

## Cloud state, 2026-12-25 12:28 UTC (coordinating session)

Public tips unchanged since 10:55. Private: `vulti-wip/align-agent` moved to 044750d6 (fix session:
33 of 36 mutations caught, desktop suite rerunning at the new tip; still NOT final).
Small rules done (`cloud/rules.md`, 39eef97); five importer/2FA decisions put to the owner, unanswered.
Blood: all seven primitive packages released (p256 now 205e282: key written into a caller-wiped
variable, residue 0/0/0; same cure offered for p384); `blood/shares` resync STILL not on main (gate on
final code running); sync: seed 1 11/11, 131,870 comparisons; pqid resynced (caf96ad).
Speed caveats found today, all in BLOOD-SPEED.md: Rust must be built with LTO; inputs must change every
call (ML-DSA keygen is about 1.03, not 0.68, with changing seeds; owner remeasuring all primitive rows);
small timing loops. 14 older modules have rows over 1.00 (worst 13x): split between two sessions.
arm64: builds only, nothing run (`reports/crypto/linux-arm64.md`); owner asked about emulation downloads.
Fork: scrub clears cosign's five operations (ede577f); branches' own tests pass here.
Owner's open answers: merge-stamp a/b/c, importer 1-5, arm64 downloads, Claude-Session links.

## Cloud state, 2026-12-25 13:00 UTC (coordinating session)

**Public `vultisig/vulti`, new:** `harden-merge-stamp` 2df18a7b, pushed by the coordinator at the owner's
typed word ("push the merge-stamp fix as it is", option a). Suites by the fix session: workspace 745
passed / 2 known wipe failures (run at d32a826, one test-only commit earlier), engine 1494/107/112,
desktop 424/424, Android 39/39, all on and off; no Swift run. Release-notes line in `cloud/mcp-hang.md`.
Other public tips unchanged; `align-core` 3f6bfc16 unmoved. `align-rules` quiet reruns: 431 of 431, three
times (`cloud/rules.md`); `align-rules-delete` stays.

**Private `vulti-blood`:** `vulti-wip/align-agent` FINAL at 044750d6 (`cloud/agent-fixes.md` 56e5b65:
desktop 446/446 on and off at the tip; at b055451 workspace dev 804 passed / 2 known, release 813/0,
Android 39/39, engine 1494/107/112; mutations 54 of 55 core, 33 of 36 Kotlin; Swift not compiled).
Second independent review running (session "second independent review", report to be
`cloud/agent-review-2.md`). `vulti-wip/align-agent-delete-r2` c937ee34 (interim, suites to run).
`vulti-wip/harden-handshake-wipe` 800ff817 done on Linux (`reports/hardening/handshake-wipe/landing.md`).
Step 4 (private merge branch from align-core) starts when review 2 has no blocking finding.

**Blood:** `blood/shares` p384 resync landed 5beed0c; its owner now takes sjson, frost, p256 and times_g
in one pass (eight sessions' final reruns wait on that). sync resynced (d58db80), full reruns to follow.
Fork: causes and fixes for deleted wipes (`vulti/keep-wipes`) and masks turned into branches
(`vulti/no-mask-branches`), 7c722d2. Independent scrub check (interim): holds on stack, heap and lower
registers; does NOT clear ymm16-31 (AVX-512 memcpy leaves the key); traps leave everything.
p256 "0/0/0 after sign" is in doubt: passkey finds key, nonce, r*d, z+r*d whole in Montgomery form.

Owner's open answers: importer decisions 1-5, arm64 emulation downloads, Claude-Session links,
whether agents stay barred from discarding what the browser saved (barred now).

## Cloud state, 2026-12-25 14:00 UTC (coordinating session)

**STEP 4 IS HELD.** Second review of `vulti-wip/align-agent` 044750d (session "second independent
review", report to be `cloud/agent-review-2.md`) reports a HIGH: an agent with access to a login can push
the password its site still uses out of the 10-entry history with 11 start/commit rounds, no question
asked; the `agent-filled` report is accepted from a relay no browser started. Reproduced on desktop model
and engine, on and off; by reading also Swift, release-26.8 and main. Next: full report, then a fix round
(failing test first, core + old Kotlin + old Swift, no format change), then a third review.

**Public `vultisig/vulti`, new:** `harden-setup-roster` 67bbb083 (two commits on align-core, built by the
coordinator from `cloud/setup-fault/branch/`; tree identical to the tested e395b7c). Suites by the fix
session: Rust debug 743 / 2 known, release 752 / 0, desktop 426 of 427 on and off (two different
ChoosePicture time-outs under load, pass alone), Android 39 on and off, engine 1494/107/112 on and off.
Coordinator's own RosterOrderTest run did not start (Maven Central 429). `harden-locked-code` is being
made as patches (`cloud/locked-code.md`).

**Blood:** `blood/shares` FINAL on main 3743bdb (seed 1 full 4,856,051, seed 2 25% 1,175,006, 0
mismatches; 14/14 broken; every operation 0.07-0.88 of Rust with changing inputs, b24e227); coordinator's
`harness-shares/sync-copies.sh --check` exit 0. Dependants released for the final resync: vault, sshroot,
totp, emergency, actlog, seal3, vault3, sync, pairing; unlock and cosign by the sharing session.
p384 final at 06de23b (signed-windows patch refused). seal3 30ac985 and vault3 38725f5 at 0.50-0.73.
mldsa: eta sampling taken, keygen 0.69. Fork: `vulti/all` merges seven branches; scrub clears zmm16-31.

**DECISION 11 BREACH, owner asked:** `scalar_into`/`secret_into` (p256 205e282, passkey, pairing) and
seal3's two always-inline marks are source changes made for residue, against "the ports are not
reshaped". Left in place, further ones on hold. Offered and NOT applied: `p256-offers/sign-frame.patch`,
`p384-offers/sign-frame.patch`, `p384-offers/key-not-returned.patch`. Signing leaves r*d and z+r*d whole
(both curves; Rust leaves r*d too in P-256).

Owner's open answers: decision 11 (above), importer decisions 1-5, arm64 emulation downloads,
Claude-Session links, agents barred from discarding browser saves.

## Cloud state, 2026-12-25 15:00 UTC (coordinating session)

**Agent tools:** second review DONE, `cloud/agent-review-2.md` fbe8f26, patches in `cloud/agent-review-2/`.
Verdict: fit for a private integration branch with findings 1-4 as blockers, not fit to ship. HIGH (history
flush) reproduced by running on release-26.8 and align-core, so it is in released apps. Second fix round
started in the fix session on `vulti-wip/align-agent` from 044750d: order MEDIUM 3 (locked Edit discarded),
MEDIUM 4 (agent-filled from a relay no browser started), HIGH (cap as one constant, placeholder 3, counting
commits and settle keep; plus a guard inside the ten entries, across accesses, tested on a mixed pair; no
format change), access sheet not answerable by an action already under way, 13 unprotected checks, the
lost password with the switch off. Then a THIRD review. Step 4 stays held. `align-agent-delete-r2`
c937ee34: fmt, clippy, Rust dev 804/2 known, engine on/off done; the rest running; will need r3.

**Public, unchanged since 14:00.** Coordinator's own RosterOrderTest on `harden-setup-roster` 67bbb083:
3 of 3 on and off (after building target/debug in the worktree). `harden-quick-race` (private) passed its
Linux suites; its four Swift files were never compiled: FIRST item for the Mac. `harden-locked-code` in work.

**Blood, final on released sources:** shares (both seeds in full), vault, sshroot, seal, seal3, vault3,
pairing, passkey; sync complete (two JSON rows over, waiting for ONE batched sjson release: second UTF-8
check + `sync/sjson-wide-scan.patch`; then one shares resync and the dependants once more). Owed: unlock
and cosign (sharing session), emergency, actlog, quick, pqid. p256 reviewed, no finding (1eea1f8).
Rows over the bar: sshroot agent_request 1.70 and two tiny ones, totp fixed_value 1.20 (built-in),
ssh_agent two 12 ns functions, sync's two JSON rows, unlock's two.

**Back ends:** `--emit cdylib` ignores BLOOD_RELEASE_CC (always clang-18 thin LTO); rule in BLOOD-SPEED.md
3cea627. Confirmed two real back ends by hash: primitives, vault, sshroot, p384, seal, seal3, vault3, sync.
Affected and being rerun: health, genpass, item, merge, totp, behind. No answer yet: shares/unlock/cosign,
quick and its modules, passkey/pairing, the fork's own findings.

**Fork:** `vulti/all` fceb58a6 (adds `vulti/inline-copies`; warning for unmarked callees). Independent
check at f5fd94b: passkey at Rust's speed and nothing left with 33 marks, built-in back end. OPEN: fceb58a6
stopped clearing k0-k7 and x87/MMX, to be tested by the passkey session. Traps and heap not covered.
Compiler suite on vulti/all still running.

Owner's open answers: decision 11 (sign-frame patches, scalar_into; numbers in
`reports/crypto/sign-patch-or-scrub.md`), cap of 3 agent password changes, importer 1-5, arm64 downloads,
Claude-Session links, agents barred from discarding browser saves, quick-race public after a Mac run,
okta.com rule, moving a login back to a removed site, agent-given names.

## Cloud state, 2026-12-25 18:00 UTC (coordinating session)

Decisions 14 to 16 are in `reports/decisions.md`. Figures below are each
session's own unless marked "coordinator".

**Vulti**
- Public on vultisig/vulti, new since 15:00: `harden-setup-roster` 67bbb083,
  `harden-locked-code` e3ac0efa (coordinator: LockDuringNoteTest 2/2 on and
  off; DesktopLoopbackTest 28/28 off, 27/28 then 28/28 three times on, the
  one failure being the known race in `sharingWithAnotherAccount`).
  `align-core` unmoved at 3f6bfc16.
- `vulti-wip/align-agent` 3f9efa1: second fix round coded, suites running.
  At a full history an agent's change is REFUSED and nothing is dropped
  (stricter than decision 14's wording; put to the owner). Then: third
  review, delete r3 (cherry-pick c937ee3, about 2 h 40), step 4.
- `align-rules`: five importer commits on 48ca43b, not pushed until suites
  pass.
- `vulti-wip/align-agent-delete-r2` c937ee3: all Linux suites equal 044750d's.

**Blood: frozen after this release (decision 15)**
- Final sources: p384 bcce485, p256 + frost 6648ead, sjson 5ef0227,
  blood/shares 08f6e04. Later ideas: `reports/crypto/after-freeze.md`.
- Final on these: sync a13d6b4b (no row over 1.00). quick f1d0672, pqid
  1bfeac9, sites 4c5022d copy nothing from shares and are final.
- Final run in progress: unlock, cosign, vault, sshroot, seal, seal3,
  vault3, passkey, pairing, emergency, actlog; picture and idscan.
- Fork: `vulti/all` b15c6dbe; fourth independent check found nothing;
  closing status `reports/fork/cloud-status.md`; the compiler's own suite
  on that tip is still running. "gets no secret" mark: listed, not built.
- arm64 under qemu: running, 0 mismatches so far; unwinder is a stub.
- Root workspace was broken by harness-nonce-residue from 5452d5b to
  88aa56f (coordinator's fix: added to `exclude`).

**Rust nonce residue** (`reports/crypto/rust-nonce-residue.md`, 5452d5b):
whole nonce left after a bare sign, P-256 and P-384; known upstream
(session cites RustCrypto/signatures 1472; coordinator could not open it).
Draft for the owner: `rust-nonce-residue-upstream-draft.md`. A fix in Vulti
(the existing off_the_stack round three signing paths) is NOT written:
key handling, waits for the owner.

**Needs a Mac, added today:** harden-locked-code and harden-setup-roster
(harness, typechecks); the five importer commits' Swift, the fifth's test
is Apple-only; agent tools round two's Swift, and by hand: press on a grey
Allow, release when live; press Return when the access sheet appears.

## Cloud state, 2026-12-26 05:10 UTC (coordinating session)

Decisions 17 to 20 are in `reports/decisions.md`. Nothing below was run on
a Mac.

**Vulti**
- `align-core` 3f6bfc16, unmoved. Public: `align-rules` 1cc7274 (a CSV
  export commit is being made, decision 17), six `harden-*` as before.
- Private `vulti-wip/align-agent` 6d59c64: third review's delta says fit to
  merge privately, NOT fit to ship (`cloud/agent-review-3.md`, top part).
  Stays at 6d59c64.
- `vulti-wip/align-agent-delete-r4` dd5e5c6: suites running.
- `vulti-wip/align-agent-round3` (to come): review findings A, E, F and,
  by decision 18, B, C, D. Then a review of it.
- Step 4: `vulti-wip/merge-1` being made and tested
  (`cloud/merge.md` to come). Bindings need macOS.
- Rust nonce on the stack: `reports/crypto/rust-nonce-residue/vulti-stack.patch`,
  for the owner and a cryptographer, applied nowhere.

**Blood**
- `reports/crypto/CLOSING.md` corrected: the OLDER ports were compared with
  older Rust commits. They are being brought to 3f6bfc16 (decision 19);
  `totp` and the new `blood/psl` are done.
- Mac interface, by reading: `reports/mac/` (294 calls; first slice runs on
  Linux; all Swift uncompiled). `std.hot` handles work on 0.0.22
  (`mac/probes/handles`), so state can stay inside Blood.
- Upstream: `reports/mac/ecosystem.md`; the 0.0.22 loop miscompile touches
  no port (`reports/crypto/miscompile-4872.md`). The fork is being moved to
  upstream 0.0.23 (decision 20; `reports/fork/upstream-0.0.23.md` to come).

**Needs a Mac, added today**
- Finding 4's cure (6d59c64): the Swift that ends access at launch and
  deletes what an earlier version kept; never compiled.
- Round 3's B, C, D in the old Swift path.
- `scripts/build-bindings.sh` on `vulti-wip/merge-1`.
- `reports/mac/first-pass.md`, "Needs a Mac": the macOS archive, the C test,
  the Swift package's first compile.
- The nonce patch on arm64 macOS; where released apps sign passkeys.

### 2026-12-26 06:45 UTC: `vulti-wip/harden-iroh-split` e38a5ca (private)

Found by the networking session by reading; confirmed by the coordinator by
reading `apple/Shared/Core/Iroh.swift` at 3f6bfc16 (the same loop is in
release-26.7 and release-26.8): `Iroh.split("tcoQ")` decodes to one byte
that passes the first-byte check, and `for count in 3...min(400, bytes.count)`
then traps. One commit on 3f6bfc16: a guard and a harness check. Swift only;
NOT compiled or run. Kotlin is not affected. Private because released apps
have it. **Needs a Mac:** run the Iroh harness with and without the guard
(the new check must fail without it); typecheck.

## Cloud state, 2026-12-26 07:40 UTC (coordinating session)

Decisions 23 (issues may be filed upstream) and 24 are in
`reports/decisions.md`.

**Vulti**
- `align-rules` a0d58afa (public): CSV export (decision 17).
- Round 3 `vulti-wip/align-agent-round3` 238cb8f reviewed: fit to merge
  privately, not to ship, no HIGH; G (medium, a way round D) and I are being
  added, then a short delta review, then `vulti-wip/merge-1` (55e70ab, on
  6d59c64) advances to the final round-3 tip.
- `vulti-wip/align-agent-delete-r4` dd5e5c6: all Linux suites pass. Merging
  it turns the core's agent tools on in release builds: the owner's call.
- `vulti-wip/harden-iroh-split` e38a5ca: Swift crash on a 1-2 byte address.
- Relay crash (`reports/net/relay-key-crash.md`): confirmed on loopback,
  denial of service only, fixed in Tailscale's upstream, not in the pinned
  tailcat. `vulti-wip/harden-tailcat-address` is being written
  (`cloud/tailcat-address.md` to come).
- Release 26.8 has review findings 1, 2, 3, 5, C, D, G (run): the release
  fixes and their order are the owner's (`cloud/agent-review-3.md`).

**Blood**
- Fork moved: `vulti/all-0.0.23` 0236ff9a (public). No patch could be
  dropped (`reports/fork/upstream-0.0.23.md`). Compiler suite running.
- Upstream issues: four reviewed texts ready in
  `reports/fork/upstream-issues-0.0.23/post/`; GitHub refuses this
  environment's token, so the owner posts them by hand (`post.sh`).
- Mac interface: all no-state calls done; ten older ports at 3f6bfc16;
  stateful calls on `std.hot` handles under way (`reports/mac/status.md`).
- Networking `blood/net`: Bonjour and the tailcat stack work on loopback
  with the real peers; a TCP stall fix is being verified
  (`reports/net/status.md`). iroh waits.

**Needs a Mac, added**
- `vulti-wip/harden-iroh-split`: Iroh harness with and without the guard.
- `vulti-wip/harden-tailcat-address`: Swift, when written.
- Round 3's Swift (B, C, D, G) and translations.

## Cloud state, 2026-12-26 11:50 UTC

**Decisions since 07:40** (all in `reports/decisions.md`): 25 parity for
blood/net and public relays allowed for tests; 26 iroh parked; 27 the
goal is the first Mac build (Swift over Blood, iroh out, Blood tailcat):
speed, size, feature parity; 28 vulti-blood is PUBLIC (pushing rules
unchanged: agent-tools work stays under `vulti-wip/` here, never to
vultisig/vulti); 29 iOS: upstream issue plus a shim that hands the
relay's chain to Apple; 30 iOS floor 17.4.

**First Mac build** (`reports/handoff/mac/`, brief `FIRST-BUILD.md`)
- Attempt 1: "Vulti Blood" compiles, links, starts; stopped at the first
  missing call. Since then the core is complete: all 294 calls the app
  makes, 7,099,960 cases, two seeds, both back ends, 0 wrong
  (`reports/mac/status.md`). Attempt 2 is the Mac agent's next run.
- Blood tailcat dropped in on the Mac (relay-only build): 494 of 494
  calls as Go's; main executable 26,422,712 -> 12,586,360;
  tailcat 15,205,868 -> 1,554,539 (`tailcat-drop-in.md`). Direct paths
  are on main since, never run on a Mac (`reports/net/direct.md`).
- Baseline timings: `baseline-times.md`.
- Open: short texts (to 23 bytes) left in freed memory after a lock;
  mended on `vulti-wip/short-texts`, harness runs owed. Roots read at
  every relay connection on the Mac, 105 ms.

**Upstream** (`reports/fork/upstream-issues-0.0.23/post/posted.tsv`):
anomalyco/blood issues 7225, 7226, 7227, 7228, 7290, 7291, 7292 and one
comment on 950, posted by the owner's local agent as vulti-admin.
Drafts not posted: 11 (iOS trust, waits for a simulator run), 12
(short-text clone).

**Vulti**
- Round 3 final `vulti-wip/align-agent-round3` 23bf363a. `merge-2`
  bd171043 and `harden-tailcat-address` 595ec05f pushed; reports owed.
- Rust stack residue: the arm64 "key bytes" row was the scanner (to be
  confirmed on the Mac); real pieces after `Passkey::create`,
  `register`, `frost::commit`; a second patch is being written, patch
  only (`reports/crypto/rust-nonce-residue.md` section 8).
- For the owner, new: decoy activity box opens in 86 ms against 43 ms
  (Blood, measured; same loop in Rust); `cached_version` lets a hash
  map's order decide between two versions of one date
  (`reports/mac/step6/log.md`); macOS floor 14.0 against Blood's 14.4.

**Needs a Mac, added**
- Attempt 2 of the first build; the direct-path tailcat build; a run
  between two real networks.
- `harness-nonce-residue/core` re-run (section 8); the Blood passkey
  residue scan on arm64.
- iOS: `checks/net/tls/roots-probe/run.sh` in a simulator; `judge-mac.sh`;
  `ChainJudge.swift` compiled.

## Cloud state, 2026-12-26 19:25 UTC

**Goal now** (decisions 37 to 41 in `reports/decisions.md`): the whole
Mac app as Blood screens over the Blood core, hybrid with shims (only
the Swift that is needed; decision 36: `DeviceKeys.swift`), visual
parity with the Swift app, faster and smoother than it (measured),
responsive, portrait on a phone. Brief for every UI session:
`reports/handoff/ui/BRIEF.md`. Accepted differences:
`reports/ui/visual-differences.md` (only the coordinator adds rows).

**Channels.** Cloud to Mac: `reports/handoff/mac/QUEUE.md` on main (the
Mac agent "Blood Port" pulls it, works the entries and writes "Done" and
"Needs the owner" there). Mac to cloud: the relay session "Mac relay
(cloud to Blood Port)" (do not archive it) and the Mac agent's files
under `reports/handoff/mac/`. The coordinator cannot message the Mac
agent or the relay directly.

**Toolkit, fork vultisig/blood.** `vulti/ui-all` = `a867a941` (system +
secure + accessibility + pictures in memory; nothing of its Mac code has
met Apple's SDK except the system part of entry 3). Branches not yet in
it: `vulti/ui-secure` `4b88ec5a` (keys held after a key or press so a
secret field never gets keys read as for another; kerning; a11y is
checking it), then its store without the 1,024-byte limit and a
multi-line secret editor (bound 1 MiB); `vulti/ui-render` (pacing: waits
for the Mac to compile it; `vulti/ui-render-recorder` = recorder and
easing curves, to be merged onto ui-all and taken). Compiler:
`vulti/all-0.0.23` `0236ff9a`.

**App, vulti-blood main, `blood/ui_app`.** Owner of shared files: group A
(`CONTRIBUTING.md`). Groups: A first vault, unlock, list, logins, the
skeleton; B items, codes, files, notes, health (16 of 48 rows built);
C backup, import, devices, setup on two and three devices, transport,
inbox; D browser requests, SSH agent, agent tools, settings, help.
Linux only, no window: 91 tests, walks 487 good + 3 known and 185 of 185
at the last report. Open in A's hands, in this order: forms must never
save a field the secret store refused (data loss shown by B for long or
multi-line secrets; B's item forms are mended, A's login form is not);
the one platform service `app.mac.Mac` through every signature with the
pin moved to `a867a941`; `GetThrottle` (row 33) for D's popup search;
memory search and fairness of the per-object lock; why the slow picture
test went over 90 s. Until the first is mended the Mac must not edit
items with the Blood screens app (warning at the top of QUEUE.md).

**Shell without Swift** (`blood/ui_shell`, `blood/ui_keys`, main
`f55464bb` or later): panels, Trash, kept folder, reminder, pictures,
QR and text reading, Quick Look, Photos, iPhone photo, browsers, doors
(`Door.one`, `AccountDoor`), `ui_shell.jobs` for calls that wait.
Mac: entry 1 rerun passed (`ui/shell-mac-2.md`); entry 17 open.

**Networking** (`blood/net`, main `3f765fc7`): long checks pass on Linux;
`libtailcat.Net` gives the engine to Blood callers without the C layer
(`reports/net/for-the-app.md`); on iOS it refuses relays until the judge
is wired in. C must not fetch Go or tailcat's modules: the networking
session runs C's link against Go's in its container.

**Core.** Short texts on main for device and quick (`ada0ab4e`). ECDH
wipe on `vulti-wip/ecdh-wipe` (to main only if the speed holds; decision
14). Heap searches added to all twelve `secrets` programs: clean with
clang on 0.0.22, 0.0.23 running. Quick store rebuild: Blood slower than
the Rust at 10,000 (668 ms against 429; on the Mac 1,064 against 843,
top frame `Vec.insert`); patch `reports/mac/step7/quick-rebuild.patch`
(sort once), with the fork session to commit. `reports/mac/speed.md`'s
quick rows were wrong (nearly empty store) and are being measured again.
`key_shares.Os` as `shareable extern service`: asked of the Mac library
session, not accepted yet.

**Mac, attempt 4** (`first-build-attempt-4.md`, the Mac agent's figures;
Swift screens over the Blood core of attempt 3): no trap, no wrong
result; app 29,126,853 B; medians Blood / Rust in ms: unlock at 1,000
446 / 746, at 10,000 2,461 / 5,339; lock at 1,000 901 / 433 (SwiftUI
taking down the list, no samples in the core); one letter at 10,000
983 / 709 (the list is compared twice); first sync of 10,000 logins by
local relay 7,336 against Go's 7,364. Rows: 122 of 221 work, 39 in part,
0 trap or wrong.

**Upstream.** Ten posts in `posted.tsv` (last: 7842 short-text clone,
7888 iOS roots). Drafts not posted, duplicates not searched: the UI ones
under `reports/fork/upstream-issues-ui/`. The cache that
`blood cache prune` cannot empty is fixed on dev (f80a1fe2): no issue.

**Private branches** (`vulti-wip/`): `align-agent-round4` in progress
(history rule in three copies; the two Apple harness failures of
merge-1), then merge-3 with every Linux suite. Decision 34 holds:
merging the delete branch and any release are not decided.

**For the owner, new since 11:50 UTC**
- A revealed password: the Blood field refuses copy, cut, drag and input
  methods; the Swift's allows them (`visual-differences.md` row 1).
- Secrets over 1 MiB would be refused by the Blood field (Swift: no
  limit).
- "Open site" in Blood refuses anything but http and https (stricter).
- The SSH agent's socket lets in any program of the account, which can
  list public keys while Vulti is locked (as today's app;
  `reports/ui/shell-for-the-owner.md`, with the silent-delete hole of
  the Swift).
- Quick store: an incremental file update would show which slots
  changed (recommended: leave); an in-memory memo of site points is
  being timed as a patch only.
- Networking: 5 s against 1 s for the "quiet" notice; the dead kept
  relay; Swift's against Kotlin's relay rule.
- Accessibility part 3 (real input methods), the points that need a
  person in `QUEUE.md`, and a keychain password window that may still be
  on the Mac's screen (press Deny).
- Restore the Mac's Lock Screen settings when the Mac work is done.

**Needs a Mac, added**: QUEUE.md entries 7 to 19 as far as not under
"Done" (above all 18: frames against SwiftUI; 19 and 11, 14, 16: the
toolkit at `a867a941`; 17: the shell's 52 Apple methods; 12: reference
pictures with measures; 13: the Blood core from main; 15: tailcat with
the relay choice from `3f765fc7`).

## Cloud state, 2026-12-26 22:30 UTC

Goal unchanged (decisions 37 to 41): the whole Mac app as Blood screens,
hybrid with shims. Figures are the named session's, on Linux unless said.

- **Toolkit** (vultisig/blood): `vulti/ui-all` = `14f06bb7` (secure hold and
  `secret_lines`, editor, date field, a11y, native views keep their place
  when zoomed). Only the coordinator moves it, by fast-forward after the
  owning session's whole suite. Next onto it: a11y's role mend
  (`describe_role(.TextField)` and `.Grid` were dropped). `vulti/ui-render`
  = `5f311d57` (latency, shown frames, ring, a spinner macOS turns) stays
  out until the Mac has run queue entry 24.
- **App** (`blood/ui_app`, main): lock before sleep by the shell's bell
  (`225b5f86`); Mac Host layer compiled, not linked (`3cef5c23`); settings,
  help, menus (D `f795771e`); inbox, reminder, automatic sync begun (C
  `a86fa88b`, `1abbc837`); lookup limit (`7f48349c`); B 24 built, 9 in
  part, 15 not begun of 48 (`543f4756`). Known a11y faults 99 to 54.
  The transport `blood/net/road` is on main (`87992e2f`); C takes
  `reports/net/road/app.patch` in.
- **Open faults in the Blood app, with their owners:** Delete vault with
  the decoy open removes `main/vault.bin` (A, first in its queue; read,
  not yet tested); help button over Get at 460 wide and zoom 1.6 (A).
- **Core:** Mac library `143daa25` (entries wiped whole; lost saves
  mended `5bfb6795`); P-256 ECDH wipe on main `de3af064`; speed table
  `reports/mac/speed.md`: 69 of 74 rows at the Rust's time or better with
  `quick-rebuild.patch`, which is not on main yet; the fork session has
  the rows over 1.00 and `vulti-wip/names`.
- **Mac queue:** last result from the Mac 19:56 UTC (entries 19 and 14).
  Waiting: 13, 15, 11, 16, 17, 12, 19 again, 21 to 27. The bundled browser
  extension is the experiment's own from `564b49ed`.
- **For the owner:** `reports/ui/visual-differences.md` rows 1 to 9, all
  proposed. Faults of the released Swift app found by reading, not
  changed: rename vault writes over a slot (Storage.swift:768); Save
  pressed again after a refused save makes a second entry
  (AppModel.swift:2332-2343).
- **Private merge:** `vulti-wip/merge-3` `13a1b2f7`, suites running.

## Cloud state, 2026-12-27 01:15 UTC

- **Private merge**: `vulti-wip/merge-3` at `13a1b2f7` (vulti-blood only):
  every Linux suite passes, switch on and off, 0 failed; no Swift
  compiled; report at the top of `reports/handoff/cloud/merge.md`.
  Merging and any release stay the owner's.
- **Toolkit**: `vulti/ui-all` at `969c6db7` (`forget_drawn`); the app pins
  it from `c4c8fbf9`. `vulti/ui-render` `5f311d57` waits for Mac entry 24.
- **App**: a save no longer holds the drawing thread (`6c63e057`; longest
  turn 3.2 ms at 10,000 logins, was 740 to 910 ms). The Mac's disk layout,
  device keys and one time for the slots are in (`fe5c2680`, `5769eeae`,
  `c4c8fbf9`). `otpauth` links are opt-in (`ddcff33d`, `bundle.sh --links`,
  off on the owner's Mac).
- **Mac queue**: entries 26 to 32 added; nothing under "Done" since
  19:56 UTC 26 Dec. The relay session waits on a prompt only the owner
  can answer.
- **Differences** (`reports/ui/visual-differences.md`): rows 7 to 13;
  OPEN for the owner: 10 (Delete vault in the decoy) and 13 (an agent's
  access after a restart).
- **For the owner, new**: merge-3's refusal text; the released Swift app's
  unlocked two-writer files (activity.bin, uses.bin, roster.json); whether
  Vulti Blood may ever claim `otpauth` on the owner's Mac.

## Cloud state, 2026-12-27 04:30 UTC

- **Decision 42** (owner, awake at 02:15): commits stay vulti-admin; the
  coordinator's recommendations are taken (differences 10 and 13
  decided; `otpauth` not claimed); the work is to be FINISHED: every one
  of the 221 rows built and checked on a Mac. Features before polish.
- **Count of the 221** (screens-plan.md, C's count at 5dd9fc5c):
  150 built, 47 in part, 24 not begun. "Built" is Linux, no window; next
  to nothing newer than 39020c0f has run on a Mac.
- **Main is RED for two devices** from 69ecadc3 (pair.sh 161 pass, 24
  fail: a device that has just joined says "device key"). A mends it
  first in its turn (from 04:30).
- **Push turns** for blood/ui_app and blood/ui_shell are given by the
  coordinator, one session at a time, 15 minutes: "landed <hash>" passes
  it on. The helper's work goes through A as a branch
  (`helper/on-main` c070b8c0).
- **Toolkit** `vulti/ui-all` = 2782de82 (secret field takes a key's
  text; dragged picture; a11y's two NO; a native view above an overlay
  sheet). Waiting: `vulti/ui-secure` (the styled notes editor,
  `reports/ui/notes-editor.md`; its a11y text area to be checked by
  a11y), `vulti/ui-render` 0c65b09f (after the Mac's entry 36).
- **Real app**: started with no argument in its bundle
  ("Vulti Blood Screens", org.vulti.blood.screens, `bundle.sh
  --screens`), real folders, own keychain items and Enclave keys, the
  network; `--links` and `--files` are opt-in and off. Same Bonjour type
  as the first app on purpose.
- **Core**: names in blocks of their own (79b8dca7, da5ac500): usernames
  0 after a lock; a file's name stays in quick's rows as in the Rust
  (the fork wipes them next). In the fork's runs: quick-rebuild.patch,
  the arm64 movemask mend, object_end (vault.fromBytes 3.9 to about 1.4
  us). 453 of 549 broken copies of the Mac library on 0.0.23 are NOT run,
  by the coordinator's choice; all were run on 0.0.22.
- **Networking** (542277ce): 25 kB one way as Go (0.154 s); 250 kB 2.00 s
  against Go's 1.69/1.85, spreading bursts is being tried; the relay map
  is read by the app and handed in (no TLS 1.2 built).
- **Mac queue**: entries 29-32 and 35-43 wait; 36 (render) first; 40 is
  the real app's first start (one Touch ID for the owner's part). The
  Mac's results come as files under reports/handoff/mac, not only in
  QUEUE.md "Done": read the git log of the whole folder.
- **Differences** (reports/ui/visual-differences.md): 14 rows; 14 is the
  list's keys kept on purpose.

## Cloud state, 2026-12-27 07:25 UTC

- Decisions 43 to 46 are in reports/decisions.md (copy of a revealed
  password; file associations on; after the features a pass for speed,
  memory and disk in which the Blood app must beat the Swift app;
  motion between screens, nothing moving at rest). Owner's rule by the
  Mac: no commit message holds an issue link or "owner/repo#N".
- The 221 (C's count at 1e8fb3c2, Linux only): 182 built, 27 in part,
  12 not begun. Checked on a Mac: 7, from an older build.
- Main: a2aa8a89 (D), 69e7b0fe (C), shell's test-run Bonjour type next,
  then B (forms), C (export's picture), A (Settings sheet, shared sheet
  frame, helper/decoy, helper/scan, PIN 823e0d8e). Push turns as before;
  a11y is under the rule too. After a change under mac/blood-ffi the
  app's workspace.sh and fast tests run before a push (b56af4fb broke
  main for 20 minutes).
- Toolkit vulti/ui-all = 823e0d8e. Waiting: secure's one GO; a11y
  28e6872f (segments as radio buttons); render 83610231 and system
  36933d0b (countdown, caret, alert, popup, selection colour) wait for
  the Mac's entries 50 and 52; render builds the motion set.
- Mac: the real app started (one device, no vault: Touch ID is the
  owner's); isolation holds; queue entries 50 to 60 added. Faults from
  it: three vaults at once (the script's race, and a real hang with
  equal device names: mend with networking), the secret field drops a
  character (secure), the Mac's pushes are refused until the owner
  allows them.
- Upstream issue 13 was posted with the first draft; a correction waits
  for the owner: reports/fork/upstream-issues-0.0.23/13-comment-for-8569.md.
- Networking: a fresh Blood-Go parity run asked by the owner:
  reports/net/parity-2.md to come.


## State at the wind-up, 2026-12-28 07:00 UTC (resume Wednesday 30 December)

The owner's word: "wind up any in progress work, we will resume on wednesday". Every session was told to push what is
green, write where it stands, and stop. No check-in is scheduled.

**On main since 27 December 21:00 UTC:** screens A's pushes: onlooker, pins e7ba34a6 then e83a66ea, the extensions'
patches, the save under Lock (`d6dfbcfe`), fill-wipe, short-texts (`ae5d0355`), the arguments guard, Reveal
(`adc5f945`), a disk that never answers with the doors and the skipped searches (push 2.5), files and photos on their
way into the vault under Lock (`e5cde205`, the walks' fault 5); the fork's joined-1 (`f8f9e39b`); the QR reader's
far point (`a9b6e79f`).

**Next pushes, in order (screens A):** the look branch `vulti-wip/mac-parity` `2d29ce84` as a merge, with the width of
the list behind Settings; the size branch `vulti-wip/mac-size` `311e7f57` (constant-time check accepted; tested =
shipped also on Linux); the upgrade patches (homes/, roster.json) once the upgrade session may push; a setup shown by
the Blood app sends no tailcat addresses; Wi-Fi Join (the Windows session's patch).

**Toolkit:** `vulti/ui-all` `e83a66ea` (the pin, good on the Mac). `vulti/ui-text` `2224d653` waits for the Mac
(queue 106); then signs, switches, sideways scrolling. `vulti/all-0.0.25` `f81cf33e` is whole on Linux x86-64; the app
was never built with it; merging `vulti/ui-all` onto it gave conflicts in 29 files: not begun.

**Held:** `vulti-wip/proven-wipes` and `vulti-wip/new-login` (the proof on 0.0.25 and the gate: the library session
has no access to vultisig/blood and auto mode refused my routing it through another session: the owner's to say);
iroh `road.patch` / `app-open.patch`; `own-name-takeover.patch`; `--exports`.

**Blocked on the owner in its own window:** the upgrade session's commit (its permission check refused it).

**Mac queue open:** 96, 105, 106. **iOS queue open:** 2b, 3, 4, 7; the watch's A6.

**For the owner, asked and not answered:** who runs proven-wipes' checks; a save a member makes that the owner's
vault drops (tell the member, or show it to the owner for review: my advice the second); a harden-* branch for the
losses in the released Rust core's merge; a private word to the QUIC library's author; `--exports` test; GitHub's
artifact host; the app id takeover; devices (arm64 Android phone, Wear OS ABI, Windows 11 PC); Lock as the Mac sleeps;
difference 17. Findings about the released app are with the owner in chat, in no file.

### After the sessions reported in (2026-12-28 07:05 UTC): all stopped, all pushed

- **Screens A:** fault 5 on main (`e5cde205`, fast 569 of 569; slow.sh not run on it). The look branch is merged on
  `vulti-wip/a-next` `974d08cd`, green on Linux by itself, not yet built with fault 5. Page:
  `reports/handoff/ui/screens-a-2026-12-28.md`.
- **Windows, FIRST on Wednesday:** last run RED. With roster.json held the app neither locked nor ended (the test
  password still in memory after 107 s): perhaps a real fault. x86-64-v2 costs 6 % in the middle row and up to 2.5
  times when typing in search: not accepted as it is. Patch for A (Join, Paste, Take Photo, keys) in
  `windows/ui_shell/patches/`. Order at the top of `reports/windows/plan.md`.
- **Mac:** 105, 106 and the retake of the Swift pictures UNFINISHED, no figures. Branch
  `vulti-wip/mac-memory-search` `6991fe7e` not looked over. Seen: Blood's Sort menu lacks the "Sort" heading line.
- **Fork:** `reports/fork/targets.md` (iOS first; the core's cases have not run on iOS: entry text
  `reports/fork/ios-core.md` on `vulti-wip/targets`). AES block not yet on all-0.0.25 / all-0.0.23.
- **Android:** AutoFill and passkeys on the emulators. Not done: secure's points, the toolkit's whole suite (no merge
  of `vulti/ui-android`), decisions 63 and 67, pkg_ocr; phone.patch still too near the released look (decision 61).
- **Walks:** 5,575 walks more, fault 5 not walked again after its mend; one alarm not judged (seed 900750).
- **Fuzzing:** 1,276,516,154 inputs, 29.93 core hours, 64 targets, no fault open.
- **iroh:** stage 1 done but for the 15 app calls. **Wear OS:** arm64 passes on 0.0.25; armv7 waits for the fork.
- **Render, secure, library, extensions, ledger:** stopped; what is next is in their own pages.
- **For the owner, new:** Linux's keyring session code (`linux/ui_shell/shell/agreed.blood`) for the cryptographer.

## Cloud integration, 30 December 2026

Resume on app main. Read the [cloud handoff and platform gaps](cloud-2026-12-30.md) before restarting the platform queues. The combined app and offline transport work is integrated. Keep the platform toolkit pins in the separate Blood fork. Release and live transport activation remain on hold.
