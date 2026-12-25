# passkey.rs in Blood (experiment, not shipped)

## State (cloud session, Linux x86-64, 2026-12-25; in progress)

- **Case 85670 is diagnosed and fixed: the PORT was wrong.** All seven
  differential tests now run at full counts with 0 mismatches in 1,391,315
  comparisons (section "Case 85670" and the table there).
- Open: broken copies, the constant-time and wipe review on x86-64, speed.

### Case 85670

The damage dropped one letter of a member's name (`user_display_name` became
`userdisplay_name`) and put a byte EF that is no UTF-8 into its value. The
name is now one no version knows, so serde passes over the value.
`serde_json::from_slice` (1.0.157) checks a text it passes over for control
characters, escapes and its end only (`SliceRead::ignore_str`), not for
UTF-8, so Rust reads the passkey, without the display name. The copied reader
`sjson.blood` checked every text for UTF-8 (`std.json.scan_string_span`) and
refused the document. The core reads stored entries from bytes too
(`vault.rs` `from_json` and `serde_json::from_slice::<Entry>`, `quick.rs`),
so this is how stored data is read, not only how the harness reads.

Fix, in the port only: a text that is no usable UTF-8 is kept with the mark
half of a surrogate pair already had ("may be passed over, not used"), and
what is accepted there is what `ignore_str` accepts. It is a patch of this
package's copy (`harness-passkey/sjson-passed-over.patch`, applied and
checked by `sync-copies.sh`); `blood/sjson` belongs to another piece and was
not touched. **For the coordinator:** `blood/sjson/sjson.blood` and its
copies (merge, health, item, csv, totp, code_import, quick, share, actlog,
sync, device, helpers/agent) carry the same reader; not run here.

Random damage met this once in 100,000 cases, so there is a new test,
`passed_over`: ill-formed texts and names in unknown and known members,
nested, in a passkey and in an entry. Against the library before the fix it
gave 74,531 mismatches in 400,000 comparisons; after it, 0.

| Run (full counts, Linux x86-64) | Cases | Comparisons | Mismatches |
|---|---|---|---|
| `creations` | 50,000 | 381,408 | 0 |
| `assertions` | 50,000 | 250,000 | 0 |
| `malformed` | 100,000 | 216,907 | 0 |
| `passed_over` (new) | 200,000 | 400,000 | 0 |
| `lists` | 20,000 | 60,000 | 0 |
| `texts` | 60,000 | 60,000 | 0 |
| `cbor` | 20,000 | 23,000 | 0 |
| `known` | 2 tests | | pass |

Blood tests: 22 passed, 0 failed (one new, for this case).

## HANDOFF of the session before (macOS arm64; its numbers, now superseded)

Stopped on 2026-12-25 for a handoff, before the work was complete. Nothing is
committed: the files are in place in `blood/passkey/`, `harness-passkey/` and
this report. The root `Cargo.toml` `exclude` list was NOT edited
(`harness-passkey` has its own `[workspace]` and builds from its own folder).

### State in one line

The whole module is ported and builds; 21 Blood tests pass; the differential
harness ran at full counts with **one open mismatch** (a damaged passkey JSON
that Rust reads and Blood refuses, 1 in 30,014 damaged texts). Constant-time
review is partly done; broken-copy self-test, speed and size are not started.

### Finished and tested (numbers actually seen)

Reference: the real `vulti-core` `passkey.rs` at branch `align-core`, driven
through its public functions; same random stream on both sides.

| Run | Cases | Comparisons | Mismatches |
|---|---|---|---|
| `creations` (passkey JSON with key and credential id, random bytes drawn, COSE key, SPKI, identity, whole registration with attestation object; attestation object and COSE key read and rewritten by `ciborium`) | 50,000 | 381,408 | 0 |
| `assertions` (signature byte-identical; Blood's verified by the `p256` crate, Rust's by Blood; neither verifies for other data) | 50,000 | 250,000 | 0 |
| `malformed` (rpIds in every form, handle and hash lengths, credential ids at 0/1023/1024/70000, keys that are no key, damaged passkey JSON, damaged entry lists) | 100,000 | 216,905 | **1** |
| `lists` (`identities`, `folds`, `pick`) | 20,000 | 60,000 | 0 |
| `texts` (`base64url`, `client_data_json`, `check_rp_id` through `create`) | 60,000 | 60,000 | 0 |
| `cbor` (the CBOR writer against `ciborium`) | 20,000 | 23,000 | 0 |
| `known` (the core's own `tests/known_answers.json` passkey: JSON, COSE, SPKI, signature reproduced by Blood; `vectors_tests.blood` up to date) | 2 tests | | pass |

The first full run of the first five passed with 0 mismatches except
`malformed`, which stopped on a bug in the test generator (fixed); its full
rerun gave the one mismatch below. `lists` had 1,233 lists with at least one
fold and 4,225 picks that picked something, so those are not vacuous.

Blood tests: `blood test` in `blood/passkey`: 21 passed, 0 failed (the five
unit tests of `passkey.rs`, three from `tests/passkeys.rs`, the hardening
cases 39c00a8, 6bbea79, d265aea, and 8 known answers made by the Rust plus
the core's fixture).

### Known failing

`malformed` case 85670: Rust reads a damaged passkey JSON (308 bytes out),
Blood answers "not a passkey" (code -1, no trap). Not diagnosed. Replay:

    cd harness-passkey
    VPK_FIRST=85670 VPK_CASES=1 cargo test --offline --release --test differential malformed -- --nocapture

The reader is the copied `sjson.blood` / `entry.blood` (`Passkey.from_json`),
not new code, so the cause is probably there and would also affect
`blood/merge`. First step: print which `damaged()` branch case 85670 takes
(never the key bytes) and reduce it.

### Written but not done

- **Constant-time review: partial.** Disassembled the release arm64 static
  library. Checked `public_point`, `scalar_into`, and `assert` with
  `sign_prehash` inlined into `vpk_assert`: no `udiv`/`sdiv`; conditional
  branches are on lengths (key length 24..32, hash length, buffer sizes), on
  whether a stored key is valid (zero or not below n: refused, as Rust), on the
  RFC 6979 retry and r/s zero (already in reports/crypto/p256.md), on public
  signature bytes, and on runtime flags. Not checked: `create`/`usable` as
  inlined into `vpk_create`, and no local constant-time checker was looked for.
- **Findings so far, to confirm:**
  1. `p256.secret_of` returns the scalar limbs by value and its own copy is
     never wiped. Inlined into `public_point` that copy sits at a stack slot
     that is overwritten on the success path only by chance, and is left when
     the key is refused.
  2. The key's hex in the JSON is written with a table lookup indexed by each
     secret nibble (`std.enc.hex_digit_lower`, in the copied `entry.blood`).
     Rust's `hex` crate does the same.
- **Found in the Rust (needs the owner):** `check_rp_id` trims, then drops
  trailing dots, and returns that, while the host check trims again. So
  `example.com .` is stored as `example.com ` (with the space), and
  `10.0.0.1 .` is accepted as the rpId `10.0.0.1 `, past the "no IP address"
  rule of 39c00a8. The port matches this exactly (a Blood test pins it). Such
  an rpId hashes to nothing a site uses, so severity looks low.
- Also matched and worth knowing: a stored private key of 24 to 31 bytes is
  accepted and read with zeros in front (`SecretKey::from_slice`).

### Not started

- Broken copies to prove the harness can fail (planned: flip `FLAG_BS`, emit
  the COSE map with a 2-byte head, drop the rejection loop in `create`).
- Speed (Blood vs Rust) and added binary size. Only number: the release
  cdylib is 550,577 bytes, the static library 1,828,208.
- Rust's `Debug` for `Passkey` is not ported byte for byte (`passkey.show` is
  a redacted stand-in, not compared).
- The task named "flags and counters" and CBOR parsing as inputs: the module
  has neither. Flags are fixed (0x1d, 0x5d), the counter is always 0, and
  `passkey.rs` only writes CBOR (ciborium is used by its tests alone). The
  CBOR written: unsigned and negative integers, byte strings, text strings
  and map heads, shortest head each. Nothing is parsed.
- No WebAuthn spec vectors exist in the cached crate sources (searched).

### Design decisions the next person should know

- **Signing is deterministic RFC 6979**, no added randomness (`Signer::sign`
  in `ecdsa` 0.17.0), so randomness is an input only to `create`.
- **Randomness** is the service `passkey.Rng`; the only layer is
  `passkey.Given(bytes)` (given.blood), the caller's bytes in order. `create`
  draws 32 bytes, again while zero or not below n, then 16. When the bytes
  give out it fails with `NoRandom`, which Rust does not have. The harness
  proves the count: Blood succeeds with exactly the bytes Rust drew and fails
  with one fewer.
- **The Public Suffix List is not ported.** `folds` takes what the list says
  as a parameter (`passkey.sites.Domain`), as `blood/merge/quick.blood` does;
  the harness supplies it from the `psl` crate. `check_rp_id` needs no list.
- **Copies** (made by `harness-passkey/sync-copies.sh`, `--check` verifies):
  `blood/p256/{mont,params,point,ecdsa}.blood` at 3cac255 as `p256_*.blood`
  (namespace `passkey.p256`); `blood/sjson/sjson.blood` at 70ec577;
  `blood/merge/entry.blood` at 70ec577; the IP-address part of
  `blood/merge/quick.blood` at 70ec577 as `ip.blood`. The existing Blood code
  for passkey (the type and its JSON in `entry.blood`) is used as is. No
  primitive was written.
- New code: `passkey.blood` (595 lines), `sites.blood` (224), `given.blood`
  (31), `seam.blood` (332), `passkey_tests.blood` (452), generated
  `vectors_tests.blood` (51). Harness: `src/lib.rs` 429, `src/vectors.rs`
  101, `tests/differential.rs` 785, `tests/known.rs` 31.

### Rebuild and rerun

Needs Blood 0.0.22 (`BLOOD_VERSION`) and the Vulti checkout at branch
`align-core`. `harness-passkey/Cargo.toml` and `src/vectors.rs` name it by an
absolute path on the original machine,
`/Users/dev/Dev/Vulti/worktrees/align-core/crates/vulti-core`: change both.
`Cargo.lock` is a copy of that checkout's.

    cd blood/passkey && blood test                       # 21 tests
    harness-passkey/build-blood.sh                       # library into target/m-passkey/blood
    cd harness-passkey
    export CARGO_TARGET_DIR=../target/m-passkey
    cargo test --offline --release -- --nocapture        # all; about 4 minutes
    VPK_PERCENT=5 cargo test --offline --release         # a quick pass
    cargo run --offline --release --bin gen_vectors -- ../blood/passkey/vectors_tests.blood

Constant-time notes: `harness-passkey/notes/ct.py <otool -tv output> <function names>`
counts conditional branches and divisions per function;
`objdump -d -r --no-show-raw-insn target/m-passkey/blood/libvpk_passkey.a`
gives the call targets.

### Exact next steps

1. Diagnose case 85670; fix in the source of the copy if it is the reader's.
2. Rerun everything at full counts and replace the table above.
3. Broken copies, speed, size.
4. Finish the constant-time pass (`vpk_create`), confirm the two findings.
5. Add `harness-passkey` to the root `Cargo.toml` `exclude` list.

### Fitness so far

Not yet fit to stand in for the Rust module even inside the experiment: one
accept/reject difference on stored JSON is open, and that is exactly the kind
that makes stored data read differently.
