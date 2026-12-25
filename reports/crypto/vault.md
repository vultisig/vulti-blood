# vault.rs in Blood (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, none of it is production ready, and no
cryptographer has read it. Blood 0.0.22, Linux x86-64. The reference is the
real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

(`blood/vaults`, plural, is another thing: the app's list of vaults.)

## State

**Done.** All of `vault.rs` is ported, and gives what the Rust gives in every
comparison of the final runs: **6,165,675 comparisons over two seeds, 0
mismatches**. The eight pins of `hash_pins.rs` that are vault.rs's come out,
and so does a vault a released version wrote. All 35 broken copies are caught,
two of them only after a gap in the tests was closed.

The hybrid seal is Blood too: `blood/seal3` landed during this work and was
joined, and every number here is from after that. **vault3's wrap and the
threshold unlock are still answered by Rust** (next section).

**Open**

- `vault3` has no Blood port yet, and `blood/unlock`'s report still says work
  in progress: neither is joined, nor `pq_share::interpolate` (`blood/seal`
  has it on a P-256 of its own). `upstream.blood`'s service `Up` is the
  place, eleven functions in bytes; joining seal3 changed only the seam.
- **Copies of the session's keys stay on the dead stack** after every
  operation; Rust leaves none in most of them (table below). Left as it is by
  decision 11.
- Not checked: listed at the end.

**For the owner** (the Rust was not changed; nothing behaves differently here
but where 1 says so)

1. `cached_version` picks the newest version of an entry a session has read.
   When two authenticated versions have one `updated_at`, Rust takes the one
   its `HashMap` gives last, which changes from run to run; so the `stamps` of
   the next save can too. Blood takes the one read last. Not compared: the
   tests give every version a date of its own.
2. Whether the leftover keys below can wait for the compiler's `scrub`.
3. Rust is not free of them either: `create_decoy` and `open_decoy` leave 2
   and 4 copies of the decoy's m and keys, because `Keys` is, as I read it, returned by value
   before it is boxed.

## What is where

| Path | Lines | What |
|---|---|---|
| `blood/vault/labels.blood` | 223 | note lines, labels, `is_live`, `carry_password_history` |
| `blood/vault/credential.blood` | 82 | `Credential` and its JSON |
| `blood/vault/public.blood` | 266 | `VaultPublic`: JSON, `create`, `unlock`, `restore`, `seal_entry`, `matches` |
| `blood/vault/session.blood` | 491 | `UnlockedVault`: records and their cache, pieces of codes, the decoy, this disk, proofs, retirements |
| `blood/vault/upstream.blood` | 168 | the service `Up`, `Keys`, the stack overwrite |
| `blood/vault/error.blood`, `seam.blood` | 66, 405 | errors as numbers; the one C function |
| `blood/vault/vault_tests.blood` | 283 | 9 tests, on a toy `Up` |
| `harness-vault` | 2,400 or so | `tests/`, generator, `src/up.rs`, `broken.py`, `tools/` |

Everything else in `blood/vault` is a copy made by
`harness-vault/sync-copies.sh` (the build runs its `--check`): `blood/shares`
whole, with P-384 and the JSON reader inside it; ECDSA P-384; `entry`,
`activity`, `merge`; `sites`; `text`, `casing`; `totp`; `xchacha`; `mldsa`;
`pqid`; `seal3` and `mlkem`. `merge.combine` is changed as `harness-sync` changes it.

| Done in Blood | Answered by the harness in Rust |
|---|---|
| all the JSON: vault, record, entry, credential, `vulti/backup` bodies | `vault3`'s `Keys::from_m`, `decoy`, `wrap`, `challenge`, `unwrap`: **transcribed** in `src/up.rs`, since they are private to the crate |
| the hybrid seal: P-384, ML-KEM-768, ChaCha20-Poly1305 | `unlock::partial_unlock`, `combine`: the real module |
| the record's HMAC tag, `derived_key`, `cosign_proof` | `pq_share::interpolate`: the real module |
| `seal_local`, `open_local`: XChaCha20-Poly1305 | random bytes: one seeded stream for both sides |
| the pieces of codes and CVVs | the Public Suffix List |
| retirement signatures: ECDSA P-384 and ML-DSA-65 | |

A wrong transcription of vault3 would show: each vault, wrap and session is
compared with the real `VaultPublic`'s.

Before seal3 was joined the same tests ran with the real Rust seal3 in its
place, the same cases on both seeds, also with 0 mismatches (`534dce7`).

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
| saves_after_reading | 8,000 | 94,899 | 0 | saves after reading a log: `stamped`, the cache, what it forgets |
| pieces_of_codes | 60,000 | 240,000 | 0 | `code_pieces`, `cosigner_pieces` |
| this_disk_and_proofs | 60,000 | 720,000 | 0 | `seal_local`, `open_local`, `derived_key`, `cosign_proof`, `cosign_proof_ok` |
| retirements | 1,500 | 9,000 | 0 | `sign_retirement` |
| authored | 10,000 | 120,000 | 0 | `seal_authored`, `open_authored`, `open_sealed` |
| **all** | 792,500 | **6,165,675** | **0** | |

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
| decoy-forgets-k | create_and_decoys | 640 / 1320 |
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
| stamped-by-proposals | saves_after_reading | 46 / 2381 |
| stamped-by-the-oldest | saves_after_reading | 135 / 2381 |
| never-forgets | saves_after_reading | 106 / 2381 |
| cache-not-used | saves_after_reading | 398 / 2381 |
| alone-is-split | pieces_of_codes | 195 / 6000 |
| pin-stays | pieces_of_codes | 94 / 6000 |
| cosigner-keeps-issuer | pieces_of_codes | 388 / 6000 |
| cosigner-16 | pieces_of_codes | 140 / 6000 |
| local-label | this_disk_and_proofs | 4368 / 18000 |
| local-short-malformed | this_disk_and_proofs | 148 / 18000 |
| proof-prefix | this_disk_and_proofs | 515 / 18000 |
| retire-context | retirements | 150 / 225 |
| seal3-point-malformed | records | 306 / 21811 |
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
| `Keys.release`, `from_keys`, `derived_key`, `cosign_proof`, `cosign_proof_ok` | no conditional jump |
| `Keys.of`, `Keys.decoy`, `seal_local`, `open_local`, `verify` | jumps on lengths, answers, results and the runtime's flags; the tag check's yes or no |
| sealing a record | 2 loads from the hex digit table by the **tag**, which goes into the record as hex |
| opening a record | the JSON reader and writer branch and index on the **decrypted text** throughout, as serde_json does |
| pieces of codes | `coefficients` branches on a zero byte of its hash, `encode_secret` indexes the letter table with bits of the piece, `decode_letters` branches on the secret's letters: as `totp.rs` does |
| `sign_retirement` | 32 places, each looked up in the disassembly: ECDSA's nonce in range and results not zero (4), ML-DSA's two accept-or-retry bits, the positions of the challenge, the hint of the accepted signature |
| `seal3` | whether a scalar is in range, whether the tag was right, ML-KEM's sampling from its public seed: see `seal3.md` |
| below it, `sample_eta`, `expand_a` | rejection sampling (`mldsa.md`); `expand_a`'s seed is public |
| the rest reported | public keys worked out from `m`: `p384.decode`, comparing, hex, JSON |

Valgrind also reports 8 branches in `stamped` that have nothing to do with a
key: the optimiser reads the fields of `previous` before it knows there is
one. They choose between two addresses that are then not used.

No division in vault.rs's own functions. **Beyond text and codes, handled as
the Rust handles them, no branch or index on a key was found.** For `unlock`
and `restore` valgrind says nothing: their secrets come in as shares, which
were not marked.

One finding in the build: the optimiser had left out the call that overwrites
the stack after sealing in `create`, seeing no effect in it. It now reads a
byte back, and the call and its `memset` are in the code (as
`blood/emergency` found first).

## What stays in memory

`secrets residue` fills 512 KB of stack, runs one operation, and counts whole
copies of each secret below the caller. A copy left on purpose is found, one
wiped is not.

| Operation | Blood: copies of each key of the session, of k | Rust |
|---|---|---|
| `create` | 3, 7 | none |
| `unlock`, `restore` | 3 to 4, 7 to 8 | none |
| `create_decoy` | 4, 8; the decoy's 4 to 6 | the decoy's 2, its ECDSA key 0 |
| `open_decoy` | 4, 11; the decoy's 3 | the decoy's 4, its ECDSA key 0 |
| save | 3, 3 | none |
| `open_record`, pieces, this disk, proof, retirement | 4, 4 | none |

"Each key" is m, the entry key's two secrets, the author and code keys and the
two retire keys. In full: `results/residue.txt`. The counts shift by
a few between builds.

The wipes are in the machine code. What stays are copies the compiler makes
when the linear `Keys` moves by value (Rust keeps it in a `Box`), and the
harness's seam, which makes the session anew at each call: an app that keeps
one session would leave fewer, how many was not measured. The password of the
entry was not found. The Rust modules under `Up` ran on the same stack, so
Blood's column can hold theirs too.

## Speed

One thread, median of 15, µs; the quietest of three runs (all in
`results/bench.txt`; some lines differ by more than half between them, so
these are rough). The wrap is the same Rust on both sides. Blood's column also has the crossing in
bytes, with vault, entry and session read anew at each call, which Rust's does
not.

| Work | Blood µs | Rust µs | Blood / Rust |
|---|---|---|---|
| seal3 alone: seal, open | | 581.6, 585.3 | |
| seal_entry, a login | 798.5 | 608.3 | 1.31 |
| open_record, a login | 797.4 | 583.1 | 1.37 |
| seal_entry, a login with 50 KB of notes | 1090.0 | 836.3 | 1.30 |
| open_record, a login with 50 KB of notes | 1039.5 | 919.5 | 1.13 |
| code_pieces, 100 logins | 201.4 | 80.8 | 2.49 |
| seal_local, 1 KB | 34.0 | 2.2 | 15.30 |
| cosign_proof | 33.1 | 0.3 | 126.90 |
| create_decoy | 669.0 | 858.0 | 0.78 |
| label_menu of 2,000 | 426.4 | 266.5 | 1.60 |

The small ones are slow here because of the seam: each call makes the session
anew and reads its public retire key, a square root in the P-384 field.
`cosign_proof` is one HMAC, so its 33 µs are about what that costs. The other
way, the session's keys are made before Blood's clock starts, and so
`create_decoy` is not a like-for-like win.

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
