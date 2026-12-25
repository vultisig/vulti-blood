# vault.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

(`blood/vaults`, plural, is another thing: the app's list of vaults.)

## State

**SLOW** (`reports/decisions.md`, 13), by what it stands on. Vault.rs's own
work is at or under the Rust's time in every row but `clean_alt_hosts` (about
1.7), a copy of `blood/quick`'s. What seals, opens, unlocks or signs is 1.03 to
3.1 times the Rust's, nearly all of it in P-384 and ML-DSA ("Speed against
Rust").

**Correct, as far as tested.** All of `vault.rs` is ported, and gives what the
Rust gives in every comparison of the final runs: **6,165,830 comparisons over
two seeds, 0 mismatches**. The eight pins of `hash_pins.rs` that are vault.rs's
come out, and so does a vault a released version wrote. All 37 broken copies
are caught, two of them only after a gap in the tests was closed.

`blood/seal3` and `blood/vault3` landed during this work and were joined: the
keys, the wrap and the hybrid seal are Blood. **The threshold unlock and
`pq_share::interpolate` are still answered by Rust.**

**Some key copies stay on the stack** (below): `k` after `create`, the entry
key's scalar after calls that only make a session, two thirds of the retire
key's after `sign_retirement`. Rust leaves none there, but leaves the decoy's
keys after both decoy calls, where Blood leaves half of one or none. *Corrected
2026-12-25: this said that no copy was found. The check looked for scalars as
big-endian bytes only, not as the words they are computed with; the sync
session found it.*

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
   the next save can too: the same log and the same save, and `password` is
   dated 100 in one session, 200 in the next. `reports/crypto/vault/stamp_tie.rs`
   shows it with the core's public functions (run here: it fails, as written to;
   not applied). **How the port matches there:** Blood takes the version read
   last, so it is always one that Rust could take, not always the one it does
   take. The test `versions_of_one_date` compares exactly that: Rust's save is
   stamped against one of the versions, and Blood's against the last read, both
   by the core's own `merge::stamped`. In 1,347 of the first seed's 4,000 cases
   it mattered which, and in 691 of those Rust took another than Blood (another
   number at each run). Every other test gives versions dates of
   their own.
2. Rust's `create_decoy` and `open_decoy` leave 2 and 4 copies of the decoy's
   `m` and keys on the stack, 9 to 23 KiB down: neither runs under
   `off_the_stack`, and `Keys` is, as I read it, returned by value before it
   is boxed.
3. The overwrite is Rust's 96 KiB. Blood reaches 160 KiB in `create`, `unlock`
   and `restore`, Rust 119 to 122. No copy of a key was found below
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
`harness-vault/sync-copies.sh` (the build runs its `--check`, which until 2026-12-25 printed a stale copy but
could not fail; the commit of the full runs, `558534d`, passes the repaired one): `blood/shares`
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
| versions_of_one_date | 4,000 | 16,000 | 0 | two or three versions of an entry with one date, see "For the owner" 1 |
| **all** | 796,500 | **6,165,830** | **0** | |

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

A scalar is looked for in three forms: big-endian bytes, words with the lowest
first, and the words of its Montgomery form. Of each secret: whole copies, the
longest stretch, and how many of its bytes were found at all. Blood's own back
end. In full, with depths: `results/residue.txt`.

| Operation | Blood reaches, KiB | Blood left | Rust reaches | Rust left |
|---|---|---|---|---|
| `create` | 160 | `k`: 1 (Montgomery), 12 KiB down | 119 | none |
| `unlock`, `restore` | 160 | none | 121, 122 | none |
| `create_decoy` | 159 | the decoy's entry scalar: 24 of its 48 bytes, 16 in a row | 120 | the decoy's `m` and every key of it: 2 each; `k`: 3 |
| `open_decoy` | 160 | none | 119 | the decoy's `m` and every key of it: 4 each; `k`: 1 |
| save, `open_record`, pieces of codes | 143, 137, 44 | none | 114, 112, 13 | none |
| `seal_local`, `open_local`, `cosign_proof` | 40 | the entry scalar: 1 (Montgomery), 39 KiB down, and 40 of its 48 bytes as words | 13 to 16 | none |
| `sign_retirement` | 267 | the retire scalar (Montgomery): 32 of its 48 bytes in a row | 162 | none |

Looked for: `m`, the entry key's scalar and ML-KEM seed, the author and code
keys, the two retire keys, `k`, the entry's password.

What `seal_local`, `open_local` and `cosign_proof` leave is not theirs: the
harness makes the session anew at each call, by the test-only `of_secret`, and
nothing overwrites the stack after it. Making keys leaves it (`vault3`'s
`entry_of`). An app has a session from `create`, `unlock`, `restore` or
`open_decoy`; the first three overwrite the stack after, and in `open_decoy`
the check of the public keys does. Whether an app's own path leaves it was seen
only as far as those four rows show.

`create`'s `k` comes to it as an argument, and the harness holds it as a scalar
just before: which of the two left it was not separated. No change was made for
any of this (decision 11).

This port's first version kept the keys in a value that moved, and left 3 to 13
copies of each as bytes; `vault3`'s `Keys` holds them in buffers that never
move, and those went.

## Speed against Rust

One thread. Each row: 25 batches of each side in turns, the fastest and the
median. What an operation works on is made before the clock starts, on both
sides, inside Blood too (`seam_bench.blood`). (An earlier table here timed the
harness's crossing as well, and made `cosign_proof` look 127 times slower.)
Shared cloud machine, 4 virtual cores, nothing else of ours running. Ratios
move by up to about 0.1 between runs.

| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |
|---|---|---|---|---|---|---|
| clean_alt_hosts, 4 | 1.103 | 0.663 | 1.66 | 1.120 | 0.672 | 1.67 |
| with_note_line | 0.033 | 0.105 | 0.31 | 0.034 | 0.110 | 0.31 |
| clean_label | 0.239 | 0.397 | 0.60 | 0.243 | 0.402 | 0.60 |
| label_menu, 200 in use | 11.315 | 14.449 | 0.78 | 11.486 | 14.767 | 0.78 |
| carry_password_history (and a clone) | 0.491 | 0.545 | 0.90 | 0.495 | 0.550 | 0.90 |
| VaultPublic::create | 2308.171 | 1354.678 | 1.70 | 2364.282 | 1372.483 | 1.72 |
| challenge | 45.836 | 39.691 | 1.15 | 46.664 | 40.953 | 1.14 |
| unlock | 8584.237 | 7442.748 | 1.15 | 8645.645 | 7619.191 | 1.13 |
| restore | 12412.337 | 11366.416 | 1.09 | 12992.351 | 12058.605 | 1.08 |
| seal_entry, locked | 1160.416 | 967.876 | 1.20 | 1187.769 | 982.477 | 1.21 |
| seal_entry, a login | 1174.918 | 970.018 | 1.21 | 1191.976 | 985.393 | 1.21 |
| open_record, a login | 1206.787 | 971.109 | 1.24 | 1232.174 | 978.778 | 1.26 |
| seal_entry, 50 KB of notes | 1424.356 | 1333.380 | 1.07 | 1447.695 | 1356.435 | 1.07 |
| open_record, 50 KB of notes | 1470.091 | 1428.519 | 1.03 | 1488.241 | 1453.652 | 1.02 |
| code_pieces, 100 logins | 81.742 | 93.650 | 0.87 | 82.838 | 94.359 | 0.88 |
| code_pieces, 100 cards | 104.647 | 113.684 | 0.92 | 105.648 | 115.287 | 0.92 |
| cosigner_pieces, 100 logins | 62.298 | 72.876 | 0.85 | 62.893 | 74.149 | 0.85 |
| create_decoy | 2150.725 | 1213.873 | 1.77 | 2358.914 | 1380.918 | 1.71 |
| open_decoy | 1193.220 | 512.605 | 2.33 | 1313.175 | 535.951 | 2.45 |
| seal_local, 32 bytes | 0.394 | 1.822 | 0.22 | 0.399 | 1.828 | 0.22 |
| open_local, 32 bytes | 0.379 | 1.807 | 0.21 | 0.383 | 1.819 | 0.21 |
| seal_local, 1024 bytes | 1.040 | 2.757 | 0.38 | 1.052 | 2.780 | 0.38 |
| open_local, 1024 bytes | 1.025 | 2.681 | 0.38 | 1.037 | 2.717 | 0.38 |
| seal_local, 65536 bytes | 39.993 | 65.289 | 0.61 | 40.784 | 66.000 | 0.62 |
| open_local, 65536 bytes | 40.349 | 63.762 | 0.63 | 40.908 | 64.660 | 0.63 |
| cosign_proof | 0.231 | 0.322 | 0.72 | 0.233 | 0.327 | 0.71 |
| cosign_proof_ok | 0.274 | 0.320 | 0.86 | 0.278 | 0.323 | 0.86 |
| sign_retirement | 1469.005 | 467.415 | 3.14 | 1498.636 | 508.258 | 2.95 |

The slowest against Rust: 3.14

**Done for speed here:** `label_menu` from 1.24 to 0.78 (a sort on the first 8
bytes in place of a tree); a code's names no longer copied twice; in
`blood/totp`, the pieces eight bytes at a time (`totp.md`): `code_pieces` of
logins from 1.17 to 0.87, `cosigner_pieces` from 1.21 to 0.85.

**What is still over 1.00, and where the time is** (callgrind, instructions,
inside the one operation):

| Rows | Share | Owner |
|---|---|---|
| saving and opening a record, `create`, `restore`, `unlock`, `challenge`, both decoys | `p384.mmul` 74 to 80% of the decoys, 59% of a save with 50 KB; with it `p384.double` 5 to 7%, `add` 2% | `blood/p384`, in `blood/shares` |
| `sign_retirement` | ML-DSA `inv_ntt` 42%, `p384.mmul` 25%, Keccak 16% | `blood/mldsa`, `blood/p384`, `std.crypto` |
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
- The added size in a linked program.
