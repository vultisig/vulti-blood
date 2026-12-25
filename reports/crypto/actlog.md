# actlog: activity.rs and backup.rs in Blood

## HANDOFF (work in progress)

**State in one line:** the activity module is written in Blood and passes
`blood check`, but nothing has been run: no Blood test, no seam, no Rust
harness, no differential number. backup.rs is designed (below) and not
written. Nothing here is tested. Nothing is committed (vulti-blood agents do
not commit).

### What exists

| Path | State |
|---|---|
| `blood/actlog/activity.blood` (928 lines) | Written, `blood check` says `ok: check`. Never executed. |
| `blood/actlog/error.blood`, `package.blood`, `.gitignore` | Written. `package.blood` names `va_*` exports that do not exist yet. |
| `blood/actlog/{sjson,entry,text,casing,sites}.blood` | Copies, made by `harness-actlog/sync-copies.sh` (rerun it; `--check` compares). |
| `harness-actlog/sync-copies.sh` | Works. The rest of `harness-actlog/` is empty folders (`src/`, `tests/`). |
| `blood/actlog/backup.blood`, `seam.blood`, `*_tests.blood` | NOT STARTED. |
| Rust harness crate, differential tests, broken copies, speed, constant-time review | NOT STARTED. |

Copies and their sources (vulti-blood HEAD was `a8c75eb`; Rust reference is
the `align-core` branch of the Vulti repository at `3f6bfc1`, file
`crates/vulti-core/src/{activity,backup}.rs`):

| Copy | Source | Source's last commit |
|---|---|---|
| `sjson.blood` | `blood/sjson/sjson.blood` | `70ec577` |
| `entry.blood` | `blood/merge/entry.blood` | `70ec577` |
| `text.blood`, `casing.blood` | `blood/item/{text,casing}.blood` | `70ec577` |
| `sites.blood` | `blood/quick/sites.blood` | UNTRACKED at the time (another agent's in-progress folder); if it changes, rerun the sync |

### What the modules need (read off the Rust)

Primitives: SHA-256 (`mark`, `blob_id`), HMAC-SHA-256 (filler marks, copy
tags), random bytes (event id, box). All from `std.crypto`; no XChaCha, no
HKDF, no new primitive. Everything else the two files do goes through
`seal3.rs` (P-384 + ML-KEM-768 hybrid seal), `vault.rs` (`UnlockedVault`,
`VaultPublic`) and `sync.rs` (`VaultLog`), which have NO Blood port and
stand on P-384. So every function that touches them is split: the computing
part is in Blood, the calls into those modules are left to the caller and
named in the doc comment of each part.

| Rust | Blood part (written) | Left to the caller (not in Blood) |
|---|---|---|
| `Event::new`, `line`, `newest`, `record_entry`, `read_record`, `record_device`, `is_record`, `events_of`, `logins_of`, `ActivityBox::from_bytes`/`to_bytes` | whole | nothing |
| `ActivityBox::new` | `assemble` | `HybridSecret::random` twice, 256 `seal3::seal` |
| `ActivityBox::record` | `record_plan`, `push_cell` | `HybridPublic::from_bytes`, `vault.entry()`, two `seal3::seal` |
| `ActivityBox::set_decoy` | `set_decoy_with` | `open_decoy`, `derived_key`, `decoy.entry()` |
| `ActivityBox::open` | `opened` | `open_sealed` of each half, the loop over cells |
| `add`, `add_to` | `add_plan` | `reconcile`, `seal_entry`, `log.add` |
| `keep_decoy`, `keep_decoy_with` | `keep_decoy_plan` | `open_decoy`, reconciles, `seal_entry`, `log.add` |

The Public Suffix List is the service `actlog.sites.Psl` (the harness gives
it from the `psl` crate, as blood/quick's seam does).

### Design decided for backup.blood (not written)

- Whole in Blood: `PREAMBLE_LEN`, `lengths`, `version_of`, `header_len`,
  `parts`, `split`, `check_blobs`, `Backup.blob_bytes`, `aad`, `read_blobs`
  (`blob_id` = hex of `std.crypto.sha256`; `is_blob_id`, `MAX_BLOB` =
  16 MiB + 40 as in blood/blob), the header's JSON writer and reader, and the
  serde forms of `BackupPublic`, `VaultPublic`, `VaultLog`, `Batch`
  (`VaultLog`: `records` and `retired` required maps of text to text,
  `batches` optional map to `{ids, ec, pq}`, written in key order, the last
  of a repeated key kept, `batches` left out when empty). Port the one unit
  test in backup.rs (`a_head_is_written_only_if_it_can_be_read`).
- `backup_header` = caller's `owns` -> Blood (`check_blobs`, body, public,
  aad) -> caller's `seal_authored` -> Blood (`lengths`, frame). Keep the
  Rust order of checks: `owns`, blobs, body, public (`Malformed` if
  `wrapped_m` is not hex), seal, lengths.
- `open_backup` = Blood `parts` -> caller's `owns` and `open_authored`
  (any failure is `OtherVault`) -> Blood reads the header (`Malformed`),
  `same_keys` (`OtherVault`), `check_blobs`.
- `restore_backup`: left whole (`VaultLog::merge_from`).
- **P-384 is needed** and must stay a left function: `BackupPublic.p3` and
  `VaultPublic.retire_ec` are `p384::PublicKey` in serde form: a hex text
  (written upper case, read in either case, `base16ct::mixed`) of the DER
  SubjectPublicKeyInfo. Reading one validates the point and, for a
  compressed one, writing it back needs the square root. Plan: Blood checks
  the exact DER prefix (uncompressed
  `3076301006072a8648ce3d020106052b81040022036200` + 97 bytes; compressed
  `3046301006072a8648ce3d020106052b81040022033200` + 49 bytes) and asks a
  service `P384.point(sec1, mut out97)` for the rest. That DER is canonical
  enough for two prefixes to be all there is has NOT been checked: fuzz it
  against `p384` first.

### Findings so far that the harness depends on

- In vulti-core, `VaultPublic::entry`, `wrapped`, `same_keys` and
  `UnlockedVault::open_sealed`, `derived_key`, `owns`, `seal_authored`,
  `open_authored` are `pub(crate)`: a harness outside the crate cannot call
  them. Ways through public entry points only:
  - `VaultPublic::create(group_public, k, rng)` draws `m` as the FIRST 32
    bytes of `rng` (`vault3::Keys::random`). With a seeded rng the harness
    knows `m`, so it can compute `author = HKDF-SHA256(no salt, m).expand(
    "vulti/author-key/v3")`, the decoy's `m' = HKDF(m).expand("vulti/decoy/v3")`,
    and `derived_key(label) = SHA256(label || author)`. That is a small
    transcription (same crates) and must be declared; the differential
    checks it (Rust's `set_decoy` marks and `keep_decoy` copy ids only
    match if it is right).
  - `record`: make a `VaultPublic` whose `entry3` is the hex of a
    `HybridSecret::random(..).public()` the harness holds (via serde), and
    build box bytes with a decoy key it holds; then `seal3::open` (public)
    gives each half's exact plaintext, so `box_plain`, `pad` and the
    decoy decision are compared byte for byte, and Blood's `mark` is checked
    by putting Blood's marks in the box and seeing Rust find them.
  - `seal_authored` is `seal3::seal` of the JSON `Record {body, auth}` with
    `auth` = hex HMAC-SHA256(author, body): look at `seal_body`/`Record` in
    vault.rs before transcribing it for "Blood writes, Rust reads".
- Test setup for real vaults: copy `crates/vulti-core/tests/common/mod.rs`
  (`setup()`, DKG) into the harness; it uses public API only.
- Rust details mirrored in activity.blood, worth a test each: `newest_by`
  inserts an id before it looks at the rest (`ids.insert(..) &&
  same.insert(..)`); `set_decoy` takes the first 64 logins WITH a password
  before removing duplicates; `clip` stops at the first character that does
  not fit and drops Cc characters; `record_device` takes `+7` and `007`;
  rows are serde tuples (exactly 8 values, no `-0`, `1.0`, `1e0`);
  `read_record` uses `trim_end` (Unicode white space) but serde_json then
  takes only space, tab, CR, LF; a later record of the same device in the
  list replaces the earlier (`BTreeMap` collect); `updated_at` uses
  `saturating_add(1)`.
- Blood: `copy`/`clone` are reserved method names (`Event.dup`);
  `Vec<u8>` has no `.resize`; a `for` does not walk a `str`.
- Deliberate difference from the Rust, behaviour unchanged: the 4-byte copy
  tag and the marks are compared with `std.crypto.ct_eq_fixed` and every
  mark is looked at (Rust uses `==`/`contains`).

### Next steps, in order

1. `seam.blood`: one export `va_call(op, n1, n2, a, b, c, d, out) -> i64`
   (model: `blood/quick/seam.blood`): first byte of `out` a tag so a result
   is never 0 bytes (a trap returns 0: read `blood_last_trap_code()`),
   negative codes for errors; events cross as JSON rows
   `[id,at,device,kind,site,name,count,0|1]` read WITHOUT clipping, entries
   as serde JSON (`Entry.parse` of each element's `raw()`); an
   `extern service Host` with `va_host_psl_domain` and `va_host_p384_point`.
2. `activity_tests.blood` (clip, line for every kind, newest order and both
   dedupe rules, record_entry is always 3072 measured, box round trip,
   push_cell eviction, set_decoy_with idempotent, record_device forms).
3. `backup.blood` as designed, its tests.
4. `harness-actlog`: Cargo.toml with its own `[workspace]`, `vulti-core` by
   path to the align-core worktree, Cargo.lock copied from it, `--offline`;
   `build-blood.sh` and `build.rs` copied from `harness-xchacha`; add
   `"harness-actlog"` to `exclude` in the root Cargo.toml (not done yet).
5. Differential runs the task asked for: 100,000 random logs (0..2,000
   events/entries; limits 100 shown, 3072 record size, 96/32 clip, 128
   cells, 252-byte row, 64 marks, the one-day `AHEAD` edge; clocks 0,
   u64::MAX, backwards); 100,000 damaged logs/boxes/backups; 50,000 backup
   round trips each way, wrong key, wrong version, truncated, oversized;
   vault-backed cases (add_to, keep_decoy, set_decoy, record/open) at a
   smaller count, stated. No fixture bytes for these two formats were found
   in `vectors/` (only `merge.jsonl` mentions activity); the Rust tests
   under `crates/vulti-core/tests/` (`activity.rs`, `activity_hardening.rs`,
   `backup.rs`, `fuzz.rs`, `sync_fuzz.rs`) were not yet searched for
   embedded bytes.
6. Broken copies (harness must fail): e.g. sort ids descending in
   `newest_by`; `MARKS` take after dedupe; `RECORD_SIZE - m - 1` padding.
7. Constant-time/wipe review of the added code (HMAC seed and copy key are
   only ever HMAC keys; states are wiped), speed, size, final report.

### Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
harness-actlog/sync-copies.sh --check
cd blood/actlog && blood check        # last result: ok: check
```

There is nothing else to run yet. No scratch files are needed: everything
written is in `blood/actlog/` and `harness-actlog/`.
