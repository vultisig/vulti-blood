# vault.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

(`blood/vaults`, plural, is another thing: the app's list of vaults.)

## State

**SLOW** (`reports/decisions.md`, 13), by what it stands on. Vault.rs's own
work is at or under the Rust's time in every row but the pieces of codes
(1.12 to 1.26) and `clean_alt_hosts` (about 1.7), both copies of other
folders. What seals, opens, unlocks or signs is 1.07 to 3.3 times the Rust's,
nearly all of it in P-384 and ML-DSA ("Speed against Rust").

**Correct, as far as tested.** All of `vault.rs` is ported, and gives what the
Rust gives in every comparison of the final runs: **6,149,830 comparisons over
two seeds, 0 mismatches**. The eight pins of `hash_pins.rs` that are vault.rs's
come out, and so does a vault a released version wrote. All 37 broken copies
are caught, two of them only after a gap in the tests was closed.

`blood/seal3` and `blood/vault3` landed during this work and were joined: the
keys, the wrap and the hybrid seal are Blood. **The threshold unlock and
`pq_share::interpolate` are still answered by Rust.**

**No whole copy of a key was found on the stack after any operation**, at any
depth; Rust leaves the decoy's keys there (below).

**Open**

- `blood/unlock`'s report still says work in progress: not joined, nor
  `interpolate` (`blood/seal` has it on a P-256 of its own).
  `upstream.blood`'s service `Up` is the place, three functions in bytes.
- Speed, as above. It waits for the owners of the primitives.
- Not checked: listed at the end.

**For the owner** (the Rust was not changed; nothing behaves differently here
but where 1 says so)

1. `cached_version` picks the newest version of an entry a session has read.
   When two authenticated versions have one `updated_at`, Rust takes the one
   its `HashMap` gives last, which changes from run to run; so the `stamps` of
   the next save can too. Blood takes the one read last. Not compared: the
   tests give every version a date of its own.
2. Rust's `create_decoy` and `open_decoy` leave 2 and 4 copies of the decoy's
   `m` and keys on the stack, 9 to 23 KiB down: neither runs under
   `off_the_stack`, and `Keys` is, as I read it, returned by value before it
   is boxed.
3. The overwrite is Rust's 96 KiB. Blood reaches 160 KiB in `create`, `unlock`
   and `restore`, Rust 119 to 122. No whole copy of a key was found below
   96 KiB here, though `vault3.md` found one at its own depth; 208 KiB would
   cover what either harness measured. Unchanged, as told.

## What is where

| Path | Lines | What |
|---|---|---|
| `blood/vault/labels.blood` | 245 | note lines, labels, `is_live`, `carry_password_history` |
| `blood/vault/credential.blood` | 82 | `Credential` and its JSON |
| `blood/vault/public.blood` | 300 | `VaultPublic`: JSON, `create`, `unlock`, `restore`, `seal_entry`, `matches` |
| `blood/vault/session.blood` | 490 | `UnlockedVault`: records and their cache, pieces of codes, the decoy, this disk, proofs, retirements |
| `blood/vault/upstream.blood` | 81 | the service `Up`, the stack overwrite |
| `blood/vault/error.blood`, `seam.blood`, `seam_bench.blood` | 66, 370, 171 | errors as numbers; the C function of the tests, that of the benchmark |
| `blood/vault/vault_tests.blood` | 216 | 9 tests |
| `harness-vault` | 2,400 or so | `tests/`, generator, `src/up.rs`, `broken.py`, `tools/` |

Everything else in `blood/vault` is a copy made by
`harness-vault/sync-copies.sh` (the build runs its `--check`): `blood/shares`
whole, with P-384 and the JSON reader inside it; ECDSA P-384; `entry`,
`activity`, `merge`; `sites`; `text`, `casing`; `totp`; `xchacha`; `mldsa`;
`pqid`; `mlkem`, `seal3` and `vault3`, all on that one P-384. `merge.combine` is changed as `harness-sync` changes it.

| Done in Blood | Answered by the harness in Rust |
|---|---|
| all the JSON: vault, record, entry, credential, `vulti/backup` bodies | `unlock::partial_unlock`, `combine`: the real module |
| the keys from `m`, the decoy's, the wrap, its challenge, opening it | `pq_share::interpolate`: the real module |
| the hybrid seal: P-384, ML-KEM-768, ChaCha20-Poly1305 | random bytes: one seeded stream for both sides |
| the record's HMAC tag, `derived_key`, `cosign_proof` | the Public Suffix List |
| `seal_local`, `open_local`: XChaCha20-Poly1305 | |
| the pieces of codes and CVVs | |
| retirement signatures: ECDSA P-384 and ML-DSA-65 | |

The same cases also ran with the real Rust seal3 and a transcribed vault3 in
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
| unlock | 6,000 | 50,134 | 0 | `unlock` with partials and shares spoilt 15 ways, `challenge`, `same_keys`, `owns` |
| restore | 3,000 | 7,042 | 0 | `restore`, shares and wrap spoilt |
| records | 40,000 | 871,999 | 0 | `seal_entry` locked and unlocked, `open_record`, the cached one, `open_entry`; records nobody would write |
| saves_after_reading | 8,000 | 79,054 | 0 | saves after reading a log: `stamped`, the cache, what it forgets |
| pieces_of_codes | 60,000 | 240,000 | 0 | `code_pieces`, `cosigner_pieces` |
| this_disk_and_proofs | 60,000 | 720,000 | 0 | `seal_local`, `open_local`, `derived_key`, `cosign_proof`, `cosign_proof_ok` |
| retirements | 1,500 | 9,000 | 0 | `sign_retirement` |
| authored | 10,000 | 120,000 | 0 | `seal_authored`, `open_authored`, `open_sealed` |
| **all** | 792,500 | **6,149,830** | **0** | |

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
| k-before-partials | unlock | 8 / 1259 |
| unlock-not-checked | unlock | 17 / 1259 |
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
| vault3-wrap-label | unlock | 118 / 1259 |
| menu-order-by-head | sites_notes_and_labels | 82 / 40000 |
| seal3-label | records | 10526 / 21811 |
| authored-without-tag | authored | 47 / 3000 |

Two were not caught at first. `null-recent-taken` (a credential whose
`recent` is `null` is read): the generator damaged JSON by bytes and hardly
ever made a whole value of another type; `gen::reshape` now does.
`stamped-by-the-oldest`: the test always reconciled the log first, which
leaves one version of an entry, so newest and oldest were the same; half the
cases now keep several.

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

No division in vault.rs's own functions. **Beyond text and codes, handled as
the Rust handles them, no branch or index on a key was found.** In
`unlock` and `restore` valgrind saw nothing marked: their secrets come in as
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

| Operation | Blood reaches, KiB | Blood: copies | Rust reaches | Rust: copies |
|---|---|---|---|---|
| `create`, `unlock`, `restore` | 160 | none | 119 to 122 | none |
| `create_decoy` | 159 | none | 120 | the decoy's `m` and keys but the retire ECDSA one: 2 each |
| `open_decoy` | 160 | none | 119 | the same: 4 each |
| save, `open_record` | 143, 137 | none | 114, 112 | none |
| pieces, this disk, proof | 40 to 44 | none | 13 to 16 | none |
| `sign_retirement` | 267 | none | 162 | none |

Looked for: `m`, the entry key's scalar and ML-KEM seed, the author and code
keys, the two retire keys, `k`, the entry's password. This port's first
version kept the keys in a value that moved, and left 3 to 13 copies of each;
`vault3`'s `Keys` holds them in buffers that never move, and they went.

## Speed against Rust

One thread. Each row: 25 batches of each side in turns, the fastest and the
median. What an operation works on is made before the clock starts, on both
sides, inside Blood too (`seam_bench.blood`). (An earlier table here timed the
harness's crossing as well, and made `cosign_proof` look 127 times slower.)
Shared cloud machine, 4 virtual cores, nothing else of ours running. Ratios
move by up to about 0.1 between runs.

| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |
|---|---|---|---|---|---|---|
| clean_alt_hosts, 4 | 0.677 | 0.390 | 1.74 | 1.058 | 0.677 | 1.56 |
| with_note_line | 0.027 | 0.115 | 0.23 | 0.039 | 0.126 | 0.31 |
| clean_label | 0.182 | 0.299 | 0.61 | 0.221 | 0.363 | 0.61 |
| label_menu, 200 in use | 9.124 | 11.495 | 0.79 | 10.883 | 13.419 | 0.81 |
| carry_password_history (and a clone) | 0.449 | 0.492 | 0.91 | 0.513 | 0.567 | 0.90 |
| VaultPublic::create | 2024.666 | 1204.833 | 1.68 | 2236.202 | 1380.846 | 1.62 |
| challenge | 39.123 | 32.572 | 1.20 | 46.288 | 38.963 | 1.19 |
| unlock | 7449.962 | 6565.407 | 1.13 | 8102.026 | 7267.384 | 1.11 |
| restore | 11128.723 | 10427.438 | 1.07 | 12096.807 | 11396.066 | 1.06 |
| seal_entry, locked | 991.550 | 808.406 | 1.23 | 1116.964 | 928.439 | 1.20 |
| seal_entry, a login | 984.403 | 813.097 | 1.21 | 1068.116 | 924.722 | 1.16 |
| open_record, a login | 1047.777 | 815.879 | 1.28 | 1182.899 | 933.514 | 1.27 |
| seal_entry, 50 KB of notes | 1195.682 | 1116.678 | 1.07 | 1405.071 | 1313.790 | 1.07 |
| open_record, 50 KB of notes | 1236.186 | 1275.706 | 0.97 | 1445.663 | 1453.494 | 0.99 |
| code_pieces, 100 logins | 95.443 | 85.519 | 1.12 | 107.726 | 98.568 | 1.09 |
| code_pieces, 100 cards | 94.083 | 98.083 | 0.96 | 102.345 | 113.949 | 0.90 |
| cosigner_pieces, 100 logins | 75.723 | 60.027 | 1.26 | 85.800 | 73.845 | 1.16 |
| create_decoy | 1874.707 | 1189.803 | 1.58 | 2370.635 | 1366.001 | 1.74 |
| open_decoy | 1056.410 | 483.867 | 2.18 | 1307.226 | 543.821 | 2.40 |
| seal_local, 32 bytes | 0.327 | 1.679 | 0.19 | 0.356 | 1.883 | 0.19 |
| open_local, 32 bytes | 0.329 | 1.789 | 0.18 | 0.349 | 1.875 | 0.19 |
| seal_local, 1024 bytes | 0.928 | 2.608 | 0.36 | 0.971 | 2.649 | 0.37 |
| open_local, 1024 bytes | 0.910 | 2.567 | 0.35 | 0.954 | 2.674 | 0.36 |
| seal_local, 65536 bytes | 41.282 | 65.497 | 0.63 | 41.738 | 66.162 | 0.63 |
| open_local, 65536 bytes | 40.610 | 64.150 | 0.63 | 41.765 | 64.755 | 0.64 |
| cosign_proof | 0.222 | 0.312 | 0.71 | 0.225 | 0.315 | 0.71 |
| cosign_proof_ok | 0.262 | 0.308 | 0.85 | 0.266 | 0.312 | 0.85 |
| sign_retirement | 1487.541 | 446.851 | 3.33 | 1509.750 | 509.554 | 2.96 |

The slowest against Rust: 3.33

**Done for speed here:** `label_menu` from 1.24 to about 0.87 (a sort on the
first 8 bytes in place of a tree); a code's names no longer copied twice.

**What is still over 1.00, and where the time is** (callgrind, instructions,
inside the one operation):

| Rows | Share | Owner |
|---|---|---|
| saving and opening a record, `create`, `restore`, `unlock`, `challenge`, both decoys | `p384.mmul` 74 to 80% of the decoys, 59% of a save with 50 KB; with it `p384.double` 5 to 7%, `add` 2% | `blood/p384`, in `blood/shares` |
| `sign_retirement` | ML-DSA `inv_ntt` 42%, `p384.mmul` 25%, Keccak 16% | `blood/mldsa`, `blood/p384`, `std.crypto` |
| `code_pieces` of logins, `cosigner_pieces` | HMAC-SHA-256 54%, the loop with `gf_mul` in it 18%, `encode_secret` 6% | `blood/totp` (`Totp.piece_for`) |
| `clean_alt_hosts` | `normalize_host` 36%; part is the harness's suffix list | `blood/quick` (`sites.blood`) |

`unlock` and `restore` also cross into Rust for unlock.rs, as JSON. Their
ratios say little until that is joined.

## Run it again

    harness-vault/build-blood.sh
    export CARGO_TARGET_DIR=$PWD/target/m-vault; cd harness-vault
    cargo test --offline --profile diff -- --nocapture --test-threads 1
    VV_SEED=0x2025122500000002 cargo test ...        # the second seed; VV_PERCENT for less
    python3 -I broken.py <scratch folder>
    cargo build --offline --release --bins
    $CARGO_TARGET_DIR/release/secrets residue; $CARGO_TARGET_DIR/release/bench
    python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets

## Not checked

- arm64, or any other compiler or build than this one.
- Timing by measurement. The review is a reading and one run of each
  operation, not a proof: valgrind sees only the paths taken.
- Registers and the heap after a call; partial or changed copies of a secret.
- The JSON reader, SHA-256, HMAC and ChaCha20-Poly1305 branch by branch, and
  every indexed load of the copied modules: see their own reports.
- Two threads on one session: Rust has a mutex on the cache, Blood none.
- `cached_version` on equal dates (above).
- The added size in a linked program.
