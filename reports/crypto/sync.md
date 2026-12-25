# sync.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

**Planned. No function of `sync.rs` is ported yet.** /opt/vt is there and works.

## Plan

`sync.rs` is 2,475 lines, 50 of them its own tests. Its parts, and what each
stands on in Blood:

| Part of `sync.rs` | Lines | Goes to | Stands on |
|---|---|---|---|
| 1a. `VaultLog`, `Summary`, `Delta`, `Batch` and their JSON; `Delta::split` | 65-218 | `log.blood` | sjson (in `blood/shares`) |
| 1b. Packed summaries and deltas | 220-388 | `packed.blood` | hex, bytes |
| 1c. Sketches, `fingerprint` | 390-604 | `sketch.blood` | SHA-256 |
| 1d. `add`, `delta_for`, `apply`, `mend`, `proven_retired`, `merge_from` | 719-975 | `log.blood` | `Batch::verify`: P-384 ECDSA (`blood/shares`' P-384, `blood/p384`'s ecdsa), ML-DSA (`pqid`) |
| 2. The rules on entries alone: `later`, `marker`, `wipe`, `edit_changes`, `proposable`, the ids, the keys, `accepted_together`, `stays`, `filled_in`, `with_past_of` | 1033-1508 | `rules.blood` | `vault`'s labels, `sites`, `login_page`'s `of_proposal` |
| 3a. `retire_all` | 987-1022 | `log.blood` | `vault`'s `sign_retirement` |
| 3b. `scan`, `write`, `fold_early_logins`, `edits_of_released_sites`, `reconcile`, `_merging`, `_copies`, `resolve` | 1510-2423 | `reconcile.blood` | `vault`'s session (cache, `stamped`, `seal_exact`, `open_authored`), which stands on seal3, vault3; `merge` |

`pairing`, `activity`, `item` and `backup` are not called by `sync.rs`: it is
called by them (`activity`), or carried by them (`pairing`). Of `item.rs` it
uses the word `note`, of `blob.rs` the type `FileRef`, of `activity.rs`, by way
of `merge.rs`, `is_record`.

**Copies.** The namespace is `sync`; `blood/vault`'s own files go under
`sync.vault`, and under that what `blood/vault` itself copies, from the same
sources by the same rules. So there is one P-384, one P-256 and one JSON
reader, `blood/shares`'. `harness-sync/sync-copies.sh` replaces the stale one.

**Differential.** `harness-sync` calls the real `sync.rs` and one C function
of the Blood library, linked statically, from the same random bytes. A log
crosses as its JSON and the flag `mended`, which serde leaves out. A session
crosses as the secret it is made of. A log is compared as bytes, after errors
too: Rust leaves a partly changed one behind.

**Ties.** Where two authenticated versions of an entry have one `updated_at`,
Rust's `cached_version` takes the one its `HashMap` gives last, and the next
`write` of that entry in the same call is stamped against it. Then the set of
right answers is what the real Rust gives over many new sessions. The harness
asks the Rust again with new sessions until it gives Blood's answer, and only
when the log holds such a tie; a difference in any other case, or an answer
that no session gives, is a mismatch. The cases where it mattered are counted.

**Order.** Parts 1, 2, 3 in turn, each with its differential on two seeds, its
pins, its broken copies and its Blood tests, pushed before the next begins.
Then machine code, taint, residue and speed.


## The earlier session's hand-off (superseded; its design notes stand)

**State: stopped during setup. No line of `sync.rs` is ported yet, no harness
exists, nothing was tested. What exists is the package skeleton, the copies of
the Blood packages the port stands on (they pass `blood check`), and the design
below, which came from reading the Rust and the hardening reports.** Nothing
was committed.

### What is on disk

| Path | What | State |
|---|---|---|
| `blood/sync/package.blood`, `.gitignore`, `AGENTS.md` | package `sync`, FFI symbols `vy_*` | written |
| `blood/sync/*.blood` (20 files) | COPIES made by `harness-sync/sync-copies.sh`, namespace `sync.*` | `blood check` says `ok: check`; no test run |
| `harness-sync/sync-copies.sh` | writes the copies; `--check` says which differ | run once, works |
| `harness-sync/login_page_patch.py` | the three changes that make the `login_page` copy align-core's | run once, output read, untested |
| `harness-sync/src`, `harness-sync/tests` | empty | not started |

Not written: `sync.blood` (the port), the vault.rs extracts, `seam.blood`, any
Blood test, the Rust harness crate, the differential, the fleet model, the
released-core mix, the constant-time review, speed and size. `harness-sync` is
not yet in the `exclude` list of the root `Cargo.toml` (it must be added when
its `Cargo.toml` is written, or the workspace glob `harness-*` picks it up).

### The copies, and where they came from

Reference Rust: the `align-core` worktree of the Vulti repository at `3f6bfc1`
(`crates/vulti-core/src/sync.rs`, last changed in `75f41fa`).

| Copy in `blood/sync/` | Source | Source commit (vulti-blood) | Changed? |
|---|---|---|---|
| `sjson.blood` | `blood/sjson/sjson.blood` | `70ec577` | namespace only |
| `entry.blood` | `blood/merge/entry.blood` | `70ec577` | namespace only |
| `activity.blood` | `blood/merge/activity.blood` | `70ec577` | namespace only |
| `merge.blood` | `blood/merge/merge.blood` | `70ec577` | **yes**: `combine` asks `sync.sites.clean_alt_hosts` (service `Psl`) instead of a passed-in domain list; `is_app_record` made `pub` |
| `sites.blood` | `blood/quick/sites.blood` | uncommitted (another agent's, in progress) | `ipv4`, `show_ipv4` made `pub` |
| `text.blood`, `casing.blood` | `blood/item/` | `70ec577` | namespace only |
| `login_page.blood`, `lp_quick_host.blood`, `lp_health_url.blood`, `lp_text.blood` | `blood/login_page/` | `76ea4dc` | **yes**, by `login_page_patch.py`: `url_host` uses sites.rs's `normalize_host`, `ends_in_number`, `ipv4`; its own three helpers removed; `of_proposal(login_url, host)` asks sites.rs itself |
| `p384_{mont,params,point,ecdsa}.blood` | `blood/p384/` | `0badd23` | namespace only |
| `mldsa_{params,field,poly,mldsa}.blood`, `pqid.blood` | `blood/mldsa/` (`0668d0d`), `blood/pqid/` (`5a7f6e0`) | | namespace only |

Why the changes: `merge.rs` is the same in align-core as at blood/merge's pin
(`f20e784a`; one visibility word differs), but `sites.rs`, `login_page.rs`,
`item.rs`, `totp.rs`, `passkey.rs` and `vault.rs` moved since the pins. Only
the login_page and merge call sites were adapted. **Not yet checked: that
`entry.blood` reads and writes align-core's `Entry` JSON byte for byte** (same
25 members by reading; `Totp`, `Passkey`, `Item` not compared). The first
harness test should be that.

### Findings from reading that shape the port

1. **`reconcile` needs far more of `vault.rs` than verification.** `scan`,
   `write`, `wrote`, every `seal_exact`/`seal_entry` and `retire_all` call
   `UnlockedVault` functions that are `pub(crate)` (`seal_exact`, `stamped`,
   `open_record_cached`, `trim_opened`, `open_authored`, `sign_retirement`).
   `vault.rs`, `vault3.rs`, `seal3.rs` have no Blood port. Plan: a small Blood
   service `Session` with three host operations, raw crypto only:
   `open(sealed) -> (body, authenticated)` (fails on decrypt, bad record JSON
   or bad tag), `seal(body, authored) -> sealed`, `sign_retirement(message) ->
   (ec DER, pq)`. Everything else stays in Blood: entry JSON, `stamped`,
   `compact`, `seal_exact`'s rules (piece of a code refused with `BadOtpauth`;
   a marker's history and login page dropped), the session cache. The Rust
   harness implements the three host calls as the temporary seam.
2. **The host side cannot call the real private functions.** It has to be a
   transcription with the same crates, checked against the real ones: `m` is
   the first 32 bytes `VaultPublic::create` draws from its generator, so a
   recording generator gives it; then author key = HKDF-SHA256(`m`,
   `vulti/author-key/v3`), entry secret = `seal3::HybridSecret::from_parts`
   (P-384 scalar = SHA-384 of length-prefixed dst `vulti/entry-key/v3` and
   `m`, reduced; KEM seed = HKDF 64 bytes `vulti/entry-kem/v3`), retire keys
   likewise (`vulti/retire-ec/v3`, `vulti/retire-pq/v3`); `seal3::seal`,
   `seal3::open`, `PqIdentity::sign_in` are public. Check: the derived public
   keys must equal the `VaultPublic`'s, and every byte comparison with a real
   Rust device then validates it.
3. **The session cache need not live across calls.** After `scan` it is
   exactly "every record of the log that opens", whatever it held before, and
   both `reconcile` and `resolve` scan before they use it. So exports can be
   stateless (log JSON in, log JSON out). The app's own
   `UnlockedVault::seal_entry` between reconciles is vault.rs, not ported: in
   the fleet model it stays on the device's Rust session.
4. **`mended` (`#[serde(skip)]`) must cross the FFI as an explicit flag**, or
   a Blood device would mend on every call where a Rust device mends once per
   load.
5. **Batch verification**: `Batch::verify` maps bad hex and bad DER to
   `Malformed`, a failed ECDSA or ML-DSA check (and a wrong ML-DSA length) to
   `BadRetirement`, in the order ec hex, DER, ECDSA, pq hex, key hex, ML-DSA.
   `p384.sig_of_der` + `p384.verify` and `pqid.PqPublic.verify_in` cover it;
   both ports are finished, so no Rust seam is needed for verification.
   `VaultPublic`'s JSON holds `retire_ec` as upper-case hex of SPKI DER: pass
   the SEC1 bytes and the `retire_pq` hex text to Blood instead.
6. **`serde_json::to_string(&p.entry)` is hashed to find the same save sealed
   twice**: `entry.blood`'s writer must be byte-exact for align-core.
7. `login_page::of_proposal` is `pub(crate)`: it can be compared only through
   `reconcile` (a locked save with a login page that becomes a new login).

### Looks wrong, for the owner (found by reading; nothing changed)

- **`UnlockedVault::cached_version` is not deterministic on a tie.** It takes
  `max_by(updated_at)` over a `HashMap`'s values. Two authenticated versions
  of one entry with the same `updated_at` (two devices editing in the same
  second) both sit in the cache after a scan, and which one `stamped` compares
  against depends on the map's random order. The stamps of the next `write`
  for that entry in the same call (a relabel, a `resolve` Update) then differ
  from run to run, and so does the record id. Not observed: derived from the
  code. A differential must expect it: have Blood count such ties and, on a
  mismatch with a tie, rerun the Rust side with a new session.
- The date guess in `reconcile` (a deletion one second after the version it
  beat is taken for a join's or a fold's) is as `reports/integration.md` R2
  describes; it is to be ported as it is. `joined_into` (D11) is not in the
  Rust and must not be added.

### Planned design (not built)

- Exports `vy_*`, stateless, each output starting with a status byte so that
  a trap's 0 cannot pass for a result; `blood_last_trap_code()` read after
  every call. One per public item: log JSON round trip, `add`, `summary`,
  `delta_for`, `fingerprint`/`len`/`version`/`batch_count`, `sketch`,
  `delta_for_sketch`, `apply`, `merge_from`, `Summary`/`Delta` pack, unpack
  and JSON, `Delta::split`, `Sketch` unpack/pack, `edit_changes`, `note_edit`,
  `proposal_key`, `names_released_site`, `accepted_entry_id`,
  `accepted_save_id`, `reconcile` (plain, copies, merging with a host
  callback), `resolve`. On an error the log is still returned: Rust leaves a
  partly changed log behind.
- Host externs: the three `Session` calls, `psl::domain_str`, the `Merge`
  callback.
- Harness `harness-sync`: own `[workspace]`, `Cargo.lock` copied from
  align-core, `vulti-core` by path to the align-core worktree, and the
  released core as `vulti-core-old = { package = "vulti-core", git = <the
  local Vulti repository>, rev = "336499a3f89d4d6bc3a84789e0e01a0dee2b19cf" }`
  as `harness/Cargo.toml` does. Devices open the vault through a 2-of-3 DKG
  and `VaultPublic::unlock`, which both cores read as JSON (the hardening's
  scratch fleet program did this; it was outside the repository and is not
  needed: its shape is described here).
- Fleet model: every key and every device's generator seeded, so an all-Rust
  fleet and a fleet with Blood devices give byte-identical histories if the
  port is right. A Blood device carries a Rust shadow (log and session); each
  step runs on both from the same generator state and compares log bytes,
  results and bytes of randomness used. End of run: the three properties and
  a digest of every device's state, compared per seed with the all-Rust run.
  Run as several processes over seed ranges.

### Next steps, in order

1. `harness-sync/Cargo.toml`, `build-blood.sh`, `build.rs` after
   `harness-seal`'s; add `"harness-sync"` to the root `exclude`.
2. Entry JSON differential against align-core (generators in
   `harness-merge/src/gen.rs`).
3. `blood/sync/vault.blood`: `clean_label`, `with_note_line`,
   `carry_password_history`, `seal_exact`'s rules, `marker`.
4. `blood/sync/log.blood`: `Batch`, `VaultLog`, `Summary`, `Delta`, `Sketch`,
   packing, `split`, `apply`, `mend`, `retire_all`; differential on these
   first (they need only verification and one signature).
5. `blood/sync/sync.blood`: `scan`, `reconcile_with`, `fold_early_logins`,
   `edits_of_released_sites`, `resolve`, the helpers; then the per-function
   differential, the ported tests (`src/sync.rs` has 2; `tests/sync.rs`,
   `sync_hardening.rs`, `sync_released.rs`, `shared_hosting.rs`, `sketch.rs`
   hold 72 more), the fleet model, the released mix, broken copies, the
   machine-code review of the added code, speed and size.

### Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
harness-sync/sync-copies.sh --check      # from the repository root
cd blood/sync && blood check             # last result: ok: check
```

Known failing tests: none exist.
