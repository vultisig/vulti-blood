# quick.rs in Blood (`blood/quick`)

## State (2026-12-25, Linux x86-64)

- Done: the 9 compile errors of the harness are fixed (test-data generators
  and one missing trait import; no comparison changed). The fixture test
  passes, 1 of 1: Blood reads the core's known-answer store, writes it back to
  the same bytes, opens its slot and gives the device's public key.
- Open: the differential tests, broken copies, constant-time and wipe review,
  speed. The section below is the older hand-off.

## HANDOFF (work in progress)

**State in one line:** the whole module is written in Blood and the release
library builds, but NOTHING has been run against Rust yet: the harness crate
does not compile (9 small errors in its test-data generators), so there are
no differential numbers, no Blood tests, no constant-time review, no speed
figures.

Stopped by the wind-down on 2026-12-25. Nothing is committed (vulti-blood
agents do not commit). Paths below are relative to the `vulti-blood` repo.
"The Rust module" is `crates/vulti-core/src/quick.rs` on the Vulti branch
that the worktree `worktrees/align-core` had checked out (the hardened core,
with `sites.rs` split out of `quick.rs`).

### Finished and tested

Nothing is tested. What was verified is only this:

- `blood check` in `blood/quick`: `ok: check` (all files).
- `blood build quick --release --emit staticlib`: `ok: built quick`
  (`target/m-quick/blood/libvq_quick.a`, about 5 s).
- A throwaway Blood test showed that a service with a stateful layer
  (`provide { quick.DeviceKey.Software(key), ... }`) works; that test was
  deleted.

### Written, untested

All public functions of quick.rs are written. None has run against Rust.

| File | Lines | What |
|---|---|---|
| `blood/quick/quick.blood` | 1230 | `Error`, `Rng` (the caller's byte stream), service `DeviceKey` and layer `DeviceKey.Software`, `SoftwareDeviceKey` (`generate`, `from_bytes`, `to_bytes`, `public_key`, `ecdh`, `wipe`), `Credential`, `QuickCard`, `QuickItem`, `NamedCred`, `Found` with serde-form JSON read and write, `blind_slot`, slots, padding, `Store` (`new`, `len`, `is_empty`, `from_json`, `write_json`, `get`, `find`, `find_with_files`, `put`, `upsert`, `upsert_edit`, `passkeys`, `add_decoys`), `name_key` |
| `blood/quick/build.blood` | 567 | `group`, `Store.rebuild`, `Store.rebuild_ranked`, `key_operations`, `find_in_entries`, `find_in_entries_ranked`, `quick_item`, `shared_item`, `title_words` |
| `blood/quick/sites.blood` | 378 | What quick.rs calls of sites.rs, vault.rs and passkey.rs: hardened `normalize_host`, `released_site`, `site_name`, `site_of_login`, `ends_in_number`, WHATWG IPv4, `clean_alt_hosts`, `check_rp_id`. IP readers and writers copied from `blood/merge/quick.blood` |
| `blood/quick/seam.blood` | 449 | C exports `vq_key_generate`, `vq_key`, `vq_blind_slot`, `vq_call` (17 operations, listed in its comment), `vq_char`, `vq_text`; imports `vq_host_psl_domain` and `vq_host_device_ecdh` from the harness |
| `harness-quick/src/lib.rs` | 880 | Blood FFI wrappers, the same calls on the real Rust module, the host callbacks, a deterministic random stream, random hosts, logins and entries. **Does not compile** |
| `harness-quick/tests/fixtures.rs` | 44 | The core's `tests/known_answers.json` quick store and `DEVICE_KEY`: never run |

Copies, made by `harness-quick/sync-copies.sh` (rerun it after a source
changes; `--check` says which differ). Each copy only has its namespace
changed.

| Copy in `blood/quick` | Source | Last commit of source |
|---|---|---|
| `p256_mont`, `p256_params`, `p256_point`, `p256_h2c` | `blood/p256/` (not `ecdsa.blood`) | `3cac255` |
| `xchacha.blood` | `blood/xchacha/xchacha.blood` | `6117630` |
| `sjson.blood` | `blood/sjson/sjson.blood` | `70ec577` |
| `entry.blood` | `blood/merge/entry.blood` | `70ec577` |
| `item.blood`, `text.blood`, `casing.blood` | `blood/item/` | `70ec577` |

No new primitive was written. No padding, label or parameter was changed.

Design choices the next person should know:

- **The Public Suffix List is not ported.** It is the service
  `quick.sites.Psl`; the harness answers it with the `psl` crate 2.1.265
  through `vq_host_psl_domain`. Blood tests need a table layer of their own.
- **`DeviceKey` is a service**, not a trait. `vq_call` with an empty `device`
  uses the harness's key (`vq_host_device_ecdh`), which counts operations and
  can fail one; with 32 bytes it uses the software key. 32 zero bytes mean
  the zero scalar, which `generate` can return.
- **Randomness** is `quick.Rng`, a byte stream; `Error.Random` when it runs
  out (no Rust equivalent).
- **A slot shorter than nonce plus tag** gives `Decrypt` as in Rust;
  `xchacha.open` alone would say `Malformed`.
- **Wipes are explicit**, mostly by `defer`; a trap skips them. Returned
  logins and found rows are the caller's to wipe.
- `Found` is not `Serialize` in Rust: both sides write it as the JSON of
  `put_found` (seam.blood) and `found_json` (lib.rs).
- Entries cross the seam as their serde JSON, each after a 4-byte big-endian
  length.

Things I expect differential testing to probe first, because they rest on
assumptions I did not check:

- `std.text.is_alphanumeric` and `std.text.is_whitespace` against Rust's, for
  every character (`vq_char` exists for this).
- `std.json.push_str` escaping and `sjson` on damaged plaintext (invalid
  UTF-8 inside passed-over strings).
- `str` ordering in Blood being bytewise, as `BTreeMap<String, _>`.
- `group` creating empty name entries as Rust's `entry().or_default()` does.
- The root `Cargo.toml` `exclude` list now has `"harness-quick"` (the one
  allowed edit to an existing file).

### Not started

- The differential tests (`harness-quick/tests/differential.rs` does not
  exist): every public function; 100,000 store builds and reads; blind
  lookups in both directions; 100,000 mutated or truncated stores and blobs;
  the platform-key error and operation-count checks.
- Blood tests in the package (ports of quick.rs's own
  `a_damaged_slot_is_an_error` and of `tests/quick.rs`, `quick_items.rs`).
- Broken copies to prove the harness can fail.
- Constant-time and wipe review of the added code (disassembly), including
  the P-256 inlining finding of `reports/crypto/p256.md`.
- Speed and binary size.

### Known failures

`cargo check --offline --lib` in `harness-quick` fails with 9 errors, all in
`src/lib.rs`:

1. Line 336: `PublicKey::to_sec1_point` not found. Import the trait that
   quick.rs's callers use (`p256::elliptic_curve::sec1::ToSec1Point`, or see
   `enc` in the core's `group.rs`). The same call is in `tests/fixtures.rs`.
2. Lines 657, 688, 698: `*g.pick::<str>(...)` dereferences a `str`. Drop the
   `*` (collect `&str` into `String`).
3. Lines 718, 719: `g.bytes(... g.below(..))` borrows `g` twice. Put the
   length in a local first.

### Next steps, in order

1. Fix the 9 errors; run `tests/fixtures.rs`.
2. Write `tests/differential.rs` with `blood::call` and `rust::call`, which
   take the same arguments and return the same shape. Planned groups: keys;
   `blind_slot` against the transcription `rust::blind_slot`; hosts and
   characters; rebuild then read, both directions; put, upsert, upsert_edit
   sequences with `make::at_boundary` for the 256-byte edges; damaged
   plaintext sealed with `rust::host_slot` and `rust::seal`; damaged blobs
   and store JSON; the platform key.
3. Fix what differs; then Blood tests, broken copies, constant-time review,
   speed, and replace this section with the real report.

### Commands

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1   # Blood 0.0.22
harness-quick/sync-copies.sh --check
(cd blood/quick && blood check)
harness-quick/build-blood.sh                 # target/m-quick/blood/libvq_quick.a
cd harness-quick
CARGO_TARGET_DIR=../target/m-quick/cargo cargo test --offline -j 6
```

`harness-quick/Cargo.toml` names vulti-core by the absolute path
`/Users/dev/Dev/Vulti/worktrees/align-core/crates/vulti-core`, and
`tests/fixtures.rs` names `tests/known_answers.json` under it: point both at
your checkout of that Vulti branch. `harness-quick/Cargo.lock` started as a
copy of that worktree's lock and was rewritten offline by cargo (not
`--locked`); check that the pinned versions held. The build script may fail
to make the cdylib, since the library imports two functions from the
harness; the static library is what the tests link.

### Open question for a cryptographer (repeated, nothing changed)

From `reports/hardening/quick.md`: decoys can be told from real slots. Real
tags are the same at every rebuild and decoy tags are new, and a decoy is
always 296 bytes while a larger slot is always real. This port does what the
Rust does.
