# vault.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

(`blood/vaults`, plural, is another thing: the app's list of vaults.)

## State

**FINAL, 2026-12-25: the last run before the freeze (`decisions.md` 15).**
`blood/shares` at `08f6e04` (P-384 `bcce485`, JSON reader `5ef0227`),
`blood/unlock` at `5c58932`, `blood/totp` at `5aa7ac8`:

- **At Rust's speed or better in every row, both back ends**: 0.17 to 0.94 of
  the Rust's time.
- **6,165,526 comparisons over two seeds, 0 mismatches**; with clang 770,673 at
  a quarter of the cases, 0. The eight pins of `hash_pins.rs` that are
  vault.rs's come out, and a vault a released version wrote opens. All 41
  broken copies are caught.
- **All of `vault.rs` is ported and stands on Blood**, the threshold unlock now
  too. One function is still answered by the real Rust: `pq_share::interpolate`
  (below).
- **Wipes are incomplete** ("What stays in memory"): both shares after
  `restore`, `k` after `create`, one-use keys after three calls. Rust leaves
  none of these; it leaves the decoy's keys, where Blood leaves none. Measured,
  not changed (decision 11). `sign_retirement` leaves nothing of its key or nonce
  any more: signing overwrites its own stack now (`blood/p384`, decision 14).
- **Constant time:** `ct-check.sh` passes in four builds.

**Open**

- `pq_share::interpolate`: `blood/seal` has it on a P-256 scalar type of its
  own. `upstream.blood`'s service `Up` is the place, one function in bytes.
- The wipes.
- Not checked: listed at the end.

**For the owner** (the Rust was not changed; nothing behaves differently here
but where 1 says so)

1. `cached_version` picks the newest version of an entry a session has read.
   When two authenticated versions have one `updated_at`, Rust takes the one
   its `HashMap` gives last, which changes from run to run; so the `stamps` of
   the next save can too: the same log and the same save, and `password` is
   dated 100 in one session, 200 in the next. `reports/crypto/vault/stamp_tie.rs`
   shows it with the core's public functions (run here: it fails, as written to;
   not applied). **How the port matches there:** Blood takes the version read
   last, so it is always one that Rust could take, not always the one it does
   take. The test `versions_of_one_date` compares exactly that: Rust's save is
   stamped against one of the versions, and Blood's against the last read, both
   by the core's own `merge::stamped`. In 1,347 of the first seed's 4,000 cases
   it mattered which, and in 716 of those Rust took another than Blood (another
   number at each run). Every other test gives versions dates of
   their own.
2. Rust's `create_decoy` and `open_decoy` leave 2 and 4 copies of the decoy's
   `m` and keys on the stack, 9 to 23 KiB down: neither runs under
   `off_the_stack`, and `Keys` is, as I read it, returned by value before it
   is boxed.
3. The overwrite is Rust's 96 KiB. Blood reaches 140 to 146 KiB in `create`,
   `unlock` and `restore`, Rust 119 to 122. No copy of a key was found below
   96 KiB here, though `vault3.md` found one at its own depth; 208 KiB would
   cover what either harness measured. Unchanged, as told.

## What is where

| Path | Lines | What |
|---|---|---|
| `blood/vault/labels.blood` | 256 | note lines, labels, `is_live`, `carry_password_history` |
| `blood/vault/credential.blood` | 82 | `Credential` and its JSON |
| `blood/vault/public.blood` | 281 | `VaultPublic`: JSON, `create`, `unlock`, `restore`, `seal_entry`, `matches` |
| `blood/vault/session.blood` | 490 | `UnlockedVault`: records and their cache, pieces of codes, the decoy, this disk, proofs, retirements |
| `blood/vault/upstream.blood` | 80 | the service `Up`, the stack overwrite |
| `blood/vault/error.blood`, `seam.blood`; `harness-vault/bench/seam_bench.blood` | 66, 374; 434 | errors as numbers; the C function of the tests, that of the benchmark |
| `blood/vault/vault_tests.blood` | 216 | 9 tests |
| `harness-vault` | 2,600 or so | `tests/`, generator, `src/up.rs`, `broken.py`, `tools/` |

Everything else in `blood/vault` is a copy made by
`harness-vault/sync-copies.sh` (the build runs its `--check`, which until 2026-12-25 printed a stale copy but
could not fail; the full runs here are of a tree that passes the repaired one): `blood/shares`
whole, with P-384 and the JSON reader inside it; ECDSA P-384; `entry`,
`activity`, `merge`; `sites`; `text`, `casing`; `totp`; `xchacha`; `mldsa`;
`pqid`; `mlkem`, `seal3`, `vault3` and `unlock`, all on that one P-384. `merge.combine` is changed as `harness-sync` changes it.

| Done in Blood | Answered by the harness in Rust |
|---|---|
| all the JSON: vault, record, entry, credential, `vulti/backup` bodies | `pq_share::interpolate`: the real module |
| `unlock::combine`, with its proofs | random bytes: one seeded stream for both sides |
| the keys from `m`, the decoy's, the wrap, its challenge, opening it | the Public Suffix List |
| the hybrid seal: P-384, ML-KEM-768, ChaCha20-Poly1305 | |
| the record's HMAC tag, `derived_key`, `cosign_proof` | |
| `seal_local`, `open_local`: XChaCha20-Poly1305 | |
| the pieces of codes and CVVs | |
| retirement signatures: ECDSA P-384 and ML-DSA-65 | |

Before the joins the same cases also ran with the real Rust seal3 and a transcribed vault3 in
place of Blood's, on both seeds, with 0 mismatches (`534dce7`).

## Against the Rust

Every case comes from a seed and its number and replays from them
(`src/run.rs`). Where the function returns bytes, bytes are compared; where it
refuses, the error's kind. The Blood library is linked statically and
`build.rs` stops without it, so **no test here can be skipped for want of
Blood**.

| Test | Cases a seed | Comparisons, both seeds | Mismatches | What |
|---|---|---|---|---|
| sites_notes_and_labels | 200,000 | 1,600,000 | 0 | note lines, `clean_label`, `label_menu`, `clean_alt_hosts` (the copied `sites`) |
| entries_alone | 200,000 | 1,200,000 | 0 | `is_live`, `carry_password_history`, wiping an entry |
| json_read_and_written | 200,000 | 1,200,000 | 0 | `Credential`, `Entry`, `VaultPublic` read and written, half of them damaged |
| create_and_decoys | 4,000 | 52,601 | 0 | `create`, `create_decoy`, `open_decoy`, `matches`; then the session each gives |
| unlock | 6,000 | 49,830 | 0 | `unlock` with partials and shares spoilt 17 ways, one equation of the proof at a time among them, `challenge`, `same_keys`, `owns` |
| restore | 3,000 | 7,042 | 0 | `restore`, shares and wrap spoilt |
| records | 40,000 | 871,999 | 0 | `seal_entry` locked and unlocked, `open_record`, the cached one, `open_entry`; records nobody would write |
| saves_after_reading | 8,000 | 79,054 | 0 | saves after reading a log: `stamped`, the cache, what it forgets |
| pieces_of_codes | 60,000 | 240,000 | 0 | `code_pieces`, `cosigner_pieces` |
| this_disk_and_proofs | 60,000 | 720,000 | 0 | `seal_local`, `open_local`, `derived_key`, `cosign_proof`, `cosign_proof_ok` |
| retirements | 1,500 | 9,000 | 0 | `sign_retirement` |
| authored | 10,000 | 120,000 | 0 | `seal_authored`, `open_authored`, `open_sealed` |
| versions_of_one_date | 4,000 | 16,000 | 0 | two or three versions of an entry with one date, see "For the owner" 1 |
| **all** | 796,500 | **6,165,526** | **0** | |

What the cases hold: vaults of three devices, two of them needed; entries of every kind, dead
ones, with past passwords, cards and codes; JSON damaged by bytes and by
type; records with no tag, a bad one, a short one, another vault's; partials
of other vaults and of one device twice; labels, requests and proofs of any
length. How many of each were made is in `harness-vault/results/seed1.txt`
and `seed2.txt`.

Pins (`tests/pins.rs` looks each up in the core's own file): `vault`, `cosign
proof`, `sealed for the disk`, `decoy vault`, `record`, `log`, `log,
reconciled`, `code pieces`. For the two logs Blood wrote the records;
`sync.rs` in Rust did the rest. `released-fold.json`: Blood unlocks the vault
and reads its 5 records as Rust does.

`blood test` and `blood test --release`: 9 of 9.

## The harness can fail

`broken.py` builds each copy outside the repo and runs one test at 5% of its
cases.

| Fault | Test | Mismatches / comparisons |
|---|---|---|
| label-one-longer | sites_notes_and_labels | 233 / 40000 |
| menu-last-of-a-case | sites_notes_and_labels | 246 / 40000 |
| note-line-not-trimmed | sites_notes_and_labels | 909 / 40000 |
| history-one-more | entries_alone | 143 / 30000 |
| history-keeps-own | entries_alone | 1859 / 30000 |
| zeroize-leaves-host | entries_alone | 9458 / 30000 |
| null-recent-taken | json_read_and_written | 50 / 30000 |
| entry-key-as-given | create_and_decoys | 14 / 1320 |
| retire-pq-not-checked | create_and_decoys | 17 / 1320 |
| decoy-forgets-k | create_and_decoys | 240 / 1320 |
| k-before-partials | unlock | 1 / 1256 |
| unlock-not-checked | unlock | 6 / 1256 |
| restore-says-malformed | restore | 33 / 187 |
| restore-k-first | restore | 12 / 187 |
| no-tag-left-out | records | 2000 / 21811 |
| bad-tag-a-proposal | records | 1164 / 21811 |
| short-tag-malformed | records | 684 / 21811 |
| piece-written | records | 63 / 21811 |
| marker-keeps-page | records | 46 / 21811 |
| marker-keeps-history | records | 72 / 21811 |
| stamped-by-proposals | saves_after_reading | 46 / 1983 |
| stamped-by-the-oldest | saves_after_reading | 135 / 1983 |
| never-forgets | saves_after_reading | 361 / 1983 |
| cache-not-used | saves_after_reading | 398 / 1983 |
| alone-is-split | pieces_of_codes | 195 / 6000 |
| pin-stays | pieces_of_codes | 94 / 6000 |
| cosigner-keeps-issuer | pieces_of_codes | 391 / 6000 |
| cosigner-16 | pieces_of_codes | 140 / 6000 |
| local-label | this_disk_and_proofs | 4368 / 18000 |
| local-short-malformed | this_disk_and_proofs | 148 / 18000 |
| proof-prefix | this_disk_and_proofs | 515 / 18000 |
| retire-context | retirements | 150 / 225 |
| seal3-point-malformed | records | 306 / 21811 |
| vault3-wrap-label | unlock | 112 / 1256 |
| menu-repeat-by-slot | sites_notes_and_labels | 135 / 40000 |
| unlock-first-equation | unlock | 11 / 1256 |
| unlock-second-equation | unlock | 13 / 1256 |
| unlock-of-any-epoch | unlock | 24 / 1256 |
| menu-order-by-head | sites_notes_and_labels | 82 / 40000 |
| seal3-label | records | 10526 / 21811 |
| authored-without-tag | authored | 47 / 3000 |

Four were not caught at first. `null-recent-taken` (a credential whose
`recent` is `null` is read): the generator damaged JSON by bytes and hardly
ever made a whole value of another type; `gen::reshape` now does.
`stamped-by-the-oldest`: the test always reconciled the log first, which
leaves one version of an entry, so newest and oldest were the same; half the
cases now keep several. `unlock-first-equation` and
`unlock-second-equation` (one of the two equations of a partial's proof not
checked): no case broke one and kept the other; partials forged so now do.

## Constant time (x86-64, `--release`)

Two ways, on one build: `tools/ct.py` lists each conditional jump, division
and indexed load; `tools/taint.py` runs each operation under valgrind with the
session's `m` and `k` marked undefined, which reports each branch and address
that came from them (`results/taint.txt`).

| Part | What was found |
|---|---|
| `derived_key`, `cosign_proof`, `cosign_proof_ok`, `Keys.release` | no conditional jump on a key |
| `seal_local`, `open_local`, `verify` | jumps on lengths, answers, results and the runtime's flags; the tag check's yes or no |
| sealing a record | 2 loads from the hex digit table by the **tag**, which goes into the record as hex |
| opening a record | the JSON reader and writer branch and index on the **decrypted text** throughout, as serde_json does |
| pieces of codes | `coefficients` branches on a zero byte of its hash, `encode_secret` indexes the letter table with bits of the piece, `decode_letters` branches on the secret's letters: as `totp.rs` does |
| `sign_retirement` | 31 places in it, looked up in the disassembly of an earlier build of the same source: ECDSA's nonce in range and results not zero, ML-DSA's two accept-or-retry bits, the positions of the challenge, the hint of the accepted signature |
| `seal3`, `vault3` | whether a scalar is in range or zero, whether a point is the identity, whether the tag was right: `seal3.md`, `vault3.md` |
| ML-KEM's and ML-DSA's samplers | rejection sampling; the matrix seeds are public (`mldsa.md`) |
| the rest reported | public keys worked out from `m`: comparing, encoding, hex, JSON |

Valgrind also reports 9 branches in `stamped` that have nothing to do with a
key: the optimiser reads the fields of `previous` before it knows there is
one. They choose between two addresses that are then not used.

No division in vault.rs's own functions. 

**Taint again on the final source, 2026-12-25**, both back ends: nothing on a
key in vault.rs's own functions that was not in the table. New names come from
the faster copies: `eta_block` (which half-bytes of ML-DSA's secret stream were
refused, and so how many, not a kept value; libcrux's lookups show it too:
`mldsa.md`), `sample_uniform4` and `sample_ntt4` (public).

**`harness-ct`'s check and the jumps again, 2026-12-25.** `check.sh` there knows
six ports and not this one; `harness-vault/ct-check.sh` does the same with its
tools. Four builds (the default processor and plain x86-64, each with both back
ends): 108 kinds of place (branch or address, by function), 2,385 places, the numbers the same as `ct-accepted.txt`. Of
the places outside `open_record` I read the jumps of `sign_retirement`,
`from_parts`, `p384_scalar` and `piece_of` in the machine code, and the lengths
that HMAC and SHA-256 branch on; the others by function and caller.

- `sign_retirement` has 27 jumps on something marked in the default build, 15 for
  plain x86-64; with clang they are in `PqIdentity.sign_in`. They are the 26 or 14
  of ML-DSA's `sign_mu` and the 1 of `sample_in_ball` that `mldsa.md` accepts
  (accept or retry, twice; the challenge; the hint of the accepted signature).
  ECDSA is `p384.sign_frame`, 5 in every build: the key is a scalar (two), the
  nonce is in range, r and s are not zero, and whether it is done.
- After the last resync the check failed, as it should: the JSON reader and
  P-384 were new code. The new places outside `open_record` (`sign_frame`,
  `Scalar.from_bytes`, `c384.scalar`: a scalar in range) were read in the machine
  code, the reader's by function and caller, and then accepted.
- 74 of the 108 are met in `open_record` only: the reader and the
  writer of JSON, hex, and copies whose length the **decrypted text** gives.
  HMAC and SHA-256 are among them, on the text's length and not on the key: with
  the same key and a text that is not marked (saving, `cosign_proof`) they have
  no such place.
- The builds for plain x86-64 have no kind of place the others lack, but in reading
  the text and in hashing it (`sha256_blocks`, on its length).
- A copy with a branch on a bit of the author key in `derived_key` fails in all
  four.

**Beyond text and codes, handled as
the Rust handles them, no branch or index on a key was found.** In
`unlock` and `restore` valgrind sees nothing marked: their secrets come in as
shares, which are not. In `create` only `k` is marked, not the `m` it draws;
the same key code runs marked in `create_decoy`.

One finding in the build: the optimiser had left out the call that overwrites
the stack after sealing in `create`, seeing no effect in it. It now reads a
byte back, and the call and its `memset` are in the code (as
`blood/emergency` found first).

## What stays in memory

`secrets residue` fills 512 KiB of stack, runs one operation, and looks for
whole copies of each secret below the caller, at any depth. A copy left on
purpose is found, one wiped is not.

**2026-12-25, final source.** Looked for: `m`, the entry key's scalar and
ML-KEM seed, the author and code keys, the two retire keys, `k`, the entry's
password; and what is worked out from them and gives them, or what they protect,
by itself: the agreed points, the wrap's key, the members' shares of x, those
times their coefficients and their sum, the keys of `seal_local` and
`cosign_proof`, and of the ECDSA signature the nonce, its inverse, r d and
z + r d. Scalars and coordinates as big-endian bytes, as words, and as the
words of the Montgomery form. In full, with depths and pieces:
`results/residue.txt`.

| Operation | Blood left | With clang | Rust left |
|---|---|---|---|
| `create` | `k`: 1 | `k`: 1 | none |
| `unlock`, save | none | none | none |
| `restore` | **both members' shares of x: 2 each** | share 1: 2, share 2: 3 | none |
| `create_decoy` | (the entry scalar) | (the same) | the decoy's `m` and every key of it: 2 each; `k`: 3 |
| `open_decoy` | (the entry scalar) | (the same) | the decoy's `m` and every key of it: 4 each; `k`: 1 |
| `open_record`, pieces of codes | (the entry scalar) | (the same) | none |
| `seal_local`, `open_local` | **the local key: 1**; (the entry scalar) | the same | none |
| `cosign_proof` | **the proof key: 1**; (the entry scalar) | the same | none |
| `sign_retirement` | (the entry scalar) | (the same) | none (its products were not looked for: it signs another message there) |

- **In brackets: not the operation's.** The harness makes the session anew at
  each call, by the test-only `of_secret`, and nothing overwrites the stack
  after it. In Montgomery form, in pieces: all 48 bytes, 47 of them in a row;
  with clang 47 bytes, 32 in a row. An app has a session from `create`, `unlock`,
  `restore` or `open_decoy`; after the first three none of it is found.
- **The shares after `restore`** are in Montgomery form, 26 to 31 KiB down. The
  call reads two shares from JSON, in the seam, before it restores; which of
  the two leaves them was not separated. An app has to read its shares too.
- **The local and proof keys** come back by value from `derived_key`; I take
  that to be the cause (decision 11) and did not trace the slot.
- **`create`'s `k`** is an argument, and the harness holds it as a scalar just
  before: not separated either.
- **`sign_retirement`**: until `bcce485` it left 32 bytes of the retire scalar,
  and with clang the scalar, the nonce, its inverse, r d and z + r d whole.
- Rust's count of the decoy's keys moves by nothing between runs, its depths by
  a KiB. No copy of the agreed points or of the wrap's key was found on either
  side. Projective coordinates, ML-KEM's shared secret, the record's own key and
  unreduced products were not looked for.

Blood reaches 140 to 170 KiB down, 225 to 230 in `sign_retirement`; Rust 119 to
122, 162.

This port's first version kept the keys in a value that moved, and left 3 to 13
copies of each as bytes; `vault3`'s `Keys` holds them in buffers that never
move, and those went.

## Speed against Rust

**2026-12-25, final source: no row is over 1.00.** One thread. Each row: 25
batches of each side in turns; the fastest of each is given (medians, which say
the same, in `results/bench.txt`). Eight inputs in turn, the same random bytes
on both sides, all made before the clock starts, on both sides. The Rust is
built as Vulti ships it (`opt-level` 3, `lto = true`). The benchmark's function
is in a library of its own. Shared cloud machine, 4 virtual cores, nothing else
of ours running. **The two halves come from different minutes, and the machine's
speed moves by half: compare the ratios, not the microseconds**; ratios move by
up to about 0.1 between runs, `restore`'s by more (0.39 to 0.54 today).

| Operation | Blood µs | Rust µs | ratio | clang: Blood µs | Rust µs | ratio |
|---|--:|--:|--:|--:|--:|--:|
| clean_alt_hosts, 4 | 0.350 | 0.444 | 0.79 | 0.352 | 0.445 | 0.79 |
| with_note_line | 0.014 | 0.080 | 0.18 | 0.014 | 0.081 | 0.18 |
| clean_label | 0.073 | 0.171 | 0.43 | 0.071 | 0.168 | 0.42 |
| label_menu, 200 in use | 3.492 | 6.658 | 0.52 | 3.412 | 6.607 | 0.52 |
| carry_password_history (and a clone) | 0.248 | 0.269 | 0.92 | 0.245 | 0.272 | 0.90 |
| VaultPublic::create | 469.689 | 849.902 | 0.55 | 469.737 | 849.793 | 0.55 |
| challenge | 14.549 | 24.467 | 0.59 | 14.556 | 24.442 | 0.60 |
| unlock | 2206.180 | 4599.155 | 0.48 | 2210.523 | 4621.761 | 0.48 |
| restore | 3240.489 | 7348.693 | 0.44 | 3239.982 | 7256.885 | 0.45 |
| seal_entry, locked | 317.779 | 600.569 | 0.53 | 319.984 | 603.540 | 0.53 |
| seal_entry, a login | 319.998 | 599.337 | 0.53 | 336.335 | 600.410 | 0.56 |
| open_record, a login | 335.026 | 601.458 | 0.56 | 334.769 | 603.916 | 0.55 |
| seal_entry, 50 KB of notes | 511.949 | 821.034 | 0.62 | 530.271 | 826.868 | 0.64 |
| open_record, 50 KB of notes | 464.138 | 889.045 | 0.52 | 465.546 | 924.296 | 0.50 |
| code_pieces, 100 logins | 54.453 | 63.939 | 0.85 | 54.551 | 64.128 | 0.85 |
| cosigner_pieces, 100 logins | 39.102 | 49.555 | 0.79 | 39.198 | 50.180 | 0.78 |
| code_pieces, 100 cards | 77.249 | 81.785 | 0.94 | 75.379 | 80.328 | 0.94 |
| create_decoy | 471.753 | 843.540 | 0.56 | 472.515 | 851.924 | 0.55 |
| open_decoy | 193.551 | 348.376 | 0.56 | 193.615 | 347.472 | 0.56 |
| seal_local, 32 bytes | 0.287 | 1.530 | 0.19 | 0.284 | 1.530 | 0.19 |
| open_local, 32 bytes | 0.267 | 1.538 | 0.17 | 0.269 | 1.542 | 0.17 |
| seal_local, 1024 bytes | 0.727 | 2.392 | 0.30 | 0.715 | 2.437 | 0.29 |
| open_local, 1024 bytes | 0.700 | 2.361 | 0.30 | 0.693 | 2.361 | 0.29 |
| seal_local, 65536 bytes | 26.254 | 50.924 | 0.52 | 25.907 | 50.773 | 0.51 |
| open_local, 65536 bytes | 26.242 | 49.856 | 0.53 | 25.834 | 49.581 | 0.52 |
| cosign_proof | 0.207 | 0.284 | 0.73 | 0.211 | 0.285 | 0.74 |
| cosign_proof_ok | 0.237 | 0.284 | 0.84 | 0.233 | 0.284 | 0.82 |
| sign_retirement | 210.749 | 316.700 | 0.67 | 191.044 | 292.472 | 0.65 |

**What did it.** The primitives' owners: P-384, ML-KEM and ML-DSA in
`blood/shares`, `mlkem`, `mldsa` (`sign_retirement` was 3.14, `open_decoy`
2.33). `clean_alt_hosts` (1.66) is `blood/quick`'s. Here: `label_menu` sorts on
the first 8 bytes and skips exact repeats by a small table (1.24, then 0.78,
now 0.54); a code's names are no longer copied twice; in `blood/totp`, the
pieces eight bytes at a time.

`unlock` and `restore` cross into Rust once, for `interpolate`.

## Run it again

    harness-vault/build-blood.sh
    export CARGO_TARGET_DIR=$PWD/target/m-vault; cd harness-vault
    cargo test --offline --profile diff -- --nocapture --test-threads 1
    VV_SEED=0x2025122500000002 cargo test ...        # the second seed; VV_PERCENT for less
    python3 -I broken.py <scratch folder>
    cargo build --offline --release --bin secrets
    $CARGO_TARGET_DIR/release/secrets residue
    python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets
    ./ct-check.sh <scratch folder>
    ./build-blood.sh bench
    VV_BLOOD_LIB_DIR=$PWD/../target/m-vault/blood-bench cargo run --offline --release --bin bench --features bench

`BLOOD_RELEASE_CC=clang` before `build-blood.sh` for the other back end.

**Libraries of the final runs**, all `--emit staticlib`, SHA-256: Blood's own
back end `a4207ef35555c112…` (both seeds, residue, taint), its benchmark
`04ec4f858db4a880…`; clang `657aeb1c4b2e922b…`, `148cb35389df38d0…`. The machine
code of the two differs, so these are two back ends (a cdylib would have been
clang's twice: `BLOOD-SPEED.md`).

## Not checked

- arm64, or any other compiler or build than this one.
- Timing by measurement. The review is a reading and one run of each
  operation, not a proof: valgrind sees only the paths taken.
- Registers and the heap after a call; forms of a secret other than those named.
- The JSON reader, SHA-256, HMAC and ChaCha20-Poly1305 branch by branch, and
  every indexed load of the copied modules: see their own reports.
- Two threads on one session: Rust has a mutex on the cache, Blood none.
- The added size in a linked program.
