# Hardening: pairing, sharing, FROST, co-signers (cproto)

Branch `harden-cproto` (local, not pushed), worktree
`/Users/dev/Dev/Vulti/worktrees/harden-cproto`, from `336499a`. Files:
`crates/vulti-core/src/{pairing,sharing,frost,cosign,group,pq_share,pq_identity}.rs`,
their tests, and one sentence of `docs/SPEC.md`. The inventory and the
Blood boundary are in `reports/archive/early/phase-7/protocol-side.md`.

Under RULES.md's cryptography rule nothing here changes a primitive, a
message, a format, a derivation, a nonce, a transcript or a parameter. Every
fix is a wipe, a redaction or an overflow check; every byte sent or stored
is the same (the known-answer, pairing and v3 tests pass unchanged).

**Nothing found looks exploitable today** beyond what SPEC.md already lists
as known issues. The most serious open item is in the bindings: a reshare
can drop the signing root, or leave the devices disagreeing about whether
there is one ("Needs the owner", item 1). The refusal first suggested for it
was approved and then **not made**, because it would break vaults that
include a device on a released version.

## Commits

| Commit | What | Test that failed before |
|---|---|---|
| `ebd236d23bc08e8ad5bbefbece3a1f1792d6e827` | `Offer`'s `Debug` no longer prints the QR secret | `pairing.rs::an_offer_does_not_print_its_secret` |
| `c4aca6760719b5e47daeeaf535120fdae5898215` | Writing, reading and hashing an offer leave no freed copy of the QR secret (`to_bytes` sized exactly; `to_qr`, `from_qr`, `transcript` wipe their temporaries; `from_qr` decodes into a fixed 116-byte buffer, so a long text is refused without allocating for it) | `protocol_wipes.rs::a_code_leaves_no_copy_of_its_secret` |
| `25c96f1c18ff50a5a7954758617ef6284fd3b621` | `Offer` wipes its secret on drop (so do `Initiator`, `Responder` through it) | `protocol_wipes.rs::a_handshake_held_on_the_heap_is_wiped_when_dropped` |
| `f526246b205667aacd471604cb7a30706afde8da` | Dealing k (`pq_share::deal`, `Poly::new`) leaves no freed copy of k | `protocol_wipes.rs::dealing_k_leaves_no_copy_of_it` |
| `8f78a0f6a104c6e6d739a50123839cbd856faa82` | Dealing (DKG and reshare) leaves no freed copy of the constant / weighted share | `protocol_wipes.rs::a_reshare_leaves_no_copy_of_the_weighted_share` |
| `70bf36833a8b82fcaada70b3a47c33f5ecdb129a` | `seal_part` leaves no freed JSON copy of x and k | `protocol_wipes.rs::sealing_an_enrollment_part_leaves_no_copy_of_it` |
| `de0968f756d4b849eeb0dc9da82f7e0ee094a99e` | `Session::open` refuses past the last counter instead of wrapping to message 0 (release) or panicking (debug); SPEC known issue 12 marked fixed | `pairing.rs` unit test `the_last_counter_does_not_wrap_to_the_first` (release build accepted the message and then message 0 again) |
| `17abc292b9982eaaf1d613246d446f586940c0bc` | `reshare_finalize` refuses old public shares at `u32::MAX` (`EpochMismatch`) instead of wrapping the new epoch to 0 | `flow.rs::a_reshare_from_the_last_epoch_is_refused_not_wrapped` |
| `1f75b71e4e9171666e7cbd710a1252213d3b3355` | Test only, ignored: frost-core leaves the signing share in freed memory | `protocol_wipes.rs::a_commitment_leaves_no_copy_of_the_signing_share` (fails, 4 blocks per `commit`; upstream) |
| `2e39c9ee644971d9a5033708abd4264477ab1c27` | Model tests (below) | new |
| `1075ec8a76bea1206183857291f958a18553b386` | Seeded fuzzing (below) | new |

`protocol_wipes.rs` installs a test global allocator that scans every block
freed (and moves every `realloc`) for a needle, only on the thread that set
it; it checks itself first (a freed copy is seen, a wiped one is not).

## Read as an adversary: what holds

- **Parsing.** Offer: exact 116 bytes, version 3, purpose 1–6, points
  validated. Response/finish: fixed fields then DER; every point decoded with
  validation; ML-DSA key and signature fixed length; ML-KEM ciphertext fixed
  length (implicit rejection). Commitments: 64 bytes, frost-core refuses
  identity, non-canonical and small-order points; shares canonical scalars.
  Dealings, public shares, key shares, parts and proofs are serde JSON into
  fixed types; points and scalars validated on decode. No panic in
  1,000,000 inputs to each of 20 parsers.
- **State machines.** `Initiator::finish` and `Responder::complete` take
  `self`: any outcome ends the handshake and drops (wipes) its secrets; the
  bindings use `Mutex<Option<_>>` + `take()`. A Responder cannot send or
  receive before `complete`. A failed `Session::open` changes nothing. FROST
  `Nonces` are moved into `sign_share`.
- **Resource exhaustion.** The core keeps no table of sessions; each
  half-done handshake or signing is a value the app owns. The apps time them
  out (Apple: an offer lives until accepted or withdrawn; SSH asks 60 s, one
  answer each). `from_qr` no longer allocates in proportion to the text.
  A dealing's commitment count is checked, but only after every point has
  been decoded, so the work is bounded by the app's frame size (estimated at
  about a second of point decoding per megabyte; not measured).
- **Which check failed.** Pairing errors distinguish Malformed,
  UnknownDevice and HandshakeFailed; the Apple host sends "unknown device"
  vs "handshake failed" to the peer, which tells a prober whether an
  identity is pinned (listed below). Tag comparisons are constant time.
- **Debug.** `Offer` fixed. `KeyShare`, `DealerSecret`, `Poly`,
  `EnrollPart`, `Nonces`, `PqIdentity`, `Session`, `Initiator`, `Responder`
  have no `Debug` that prints secrets (checked by reading).
- **Debug/release.** The two overflows above were the only arithmetic on
  untrusted counters found; the model tests pass in release, the pairing
  unit test in both profiles.

## Model tests (`tests/protocol_model.rs`)

Exhaustive over every order the adversary can choose, with real cryptography
(no mocks), release build:

- **Pairing**: two initiators (two QR codes) and a responder answering
  twice; any message delivered to any waiting step, at most once per step,
  up to 6 deliveries; partial-order reduction for independent steps. 1,516
  orders, 1,248 sessions opened, 4,816 deliveries refused. Asserted: a step
  succeeds exactly when the message is the honest peer's for that very
  handshake; every pair of open sessions from the same handshake agrees on
  id, code, purpose, peer identities and ML-DSA keys and decrypts in both
  directions; sessions from different handshakes have different ids.
- **Session**: every order of 8 deliveries drawn from three sealed messages
  and a reflected one: 65,536 orders; only the next message in order
  opens, reflection never does, a refused message moves nothing.
- **2-of-3 signing**: two askers (device 1, and device 1 or 2) each with a
  fresh commitment; every pair of asks the adversary can make (to any
  device, claiming any sender, with either commitment, for either message)
  and every claimed answer id: 7,776 runs, 288 signatures, 15,264 refusals,
  25,920 commitments all distinct. A signature comes out exactly when
  another device signed that message, with that commitment, for that
  asker, and it verifies for that message only.
- **Man in the middle**: devices 2 and 3 asked to co-sign for each other
  with relayed commitments: 882 pairs of answers, none aggregates.

## Fuzzing (`tests/protocol_fuzz.rs`)

Seeded (`VULTI_FUZZ_SEED=7`), structure-aware mutations (bit flips, magic
bytes, truncation, insertion, runs of 0/0xFF, duplicated stretches (fields
twice), deletion, largest numbers), 6 threads; run with
`VULTI_FUZZ_CASES=1000000`: 9 tests passed in 437.49 s. Each property
asserted on every input: no panic, and acceptance only of what was sent (or,
where a parser is lenient by design, that what it accepted is harmless).

| Parser | Inputs | Accepted |
|---|---|---|
| `Offer::from_bytes` (round trip asserted) | 1,000,000 | 121,882 |
| `Offer::from_qr` | 1,000,000 | 21,399 |
| `Initiator::finish` (response) | 1,000,000 | 990 (all the honest bytes) |
| `Responder::complete` (finish) | 1,000,000 | 1,035 (all honest) |
| `Session::open` | 1,000,000 | 10,376 (all honest) |
| `PqPublic::verify`, signature | 1,000,000 | 39,501 (all honest) |
| `PqPublic::verify`, key | 1,000,000 | 39,699 (all honest) |
| `Dealing`, setup (`dkg_finalize`) | 1,000,000 | 4,047 |
| `Dealing`, reshare (`reshare_finalize`) | 1,000,000 | 4,966 |
| `Dealing<Ed25519>` parse | 1,000,000 | 26,283 |
| `PublicShares` in a reshare | 1,000,000 | 18,354 (group key unchanged asserted) |
| `KeyShare` parse | 1,000,000 | 24,076 |
| `frost::cosign`, commitment and asker id | 1,000,000 | 12,486 |
| `frost::aggregate`, answer | 1,000,000 | 21,401 (all honest) |
| `RootShare` parse | 1,000,000 | 22,848 |
| `EdPublic::from_bytes` (round trip asserted) | 1,000,000 | 15,838 |
| `frost::open_kept` | 1,000,000 | 1,066 (all honest) |
| `EnrollPart` + `enroll_finish` | 1,000,000 | 16,814 (share equal to the honest one asserted) |
| `cosign::open_part` | 1,000,000 | 1,127 (all honest) |
| `HoldsShare` + `verify_holds` | 1,000,000 | 3,517 (all honest) |

"All honest": the accepted inputs were byte-identical to the message sent
(the mutator sometimes returns its input unchanged).

## Not done, and why

- **Stack copies.** Copy scalars on the stack (`dkg_deal_on`'s constant and
  PoK nonce, `reshare_deal`'s weighted share, `collect`'s sum,
  `enroll_finish`'s x and k on its error paths) are not wiped. `zeroize` on
  a `Copy` local does not remove the copies the compiler made, and no test
  can show a fix works; left as is.
- **libcrux expanded keys.** The ML-DSA signing key (4,032 bytes) and the
  ML-KEM private key are on the stack inside libcrux and not wiped (noted in
  the source). `MLDSASigningKey::as_mut_slice` would allow wiping the
  ML-DSA one, but the stack copies in libcrux remain and it cannot be tested
  here; reported instead.
- **frost-core nonce input.** Upstream; test committed, ignored.
- **Bindings** (`crates/vulti-ffi`, not mine): `to_blob` (`serde_json::to_vec`)
  leaves freed JSON of shares; `SessionInitiator.qr` keeps the QR text
  unwiped; shares cross to Swift/Kotlin as plain byte arrays.

## Needs the owner and a cryptographer

None of these was changed. Each would change a message, a transcript, a
check or a parameter.

1. **A reshare can lose the signing root. Not fixed: the approved refusal
   is unsafe.** See "The signing root in a reshare" below.
2. **Epoch is a counter, not a hash** of the reshare. Two reshares from
   the same epoch with the same participants produce the same
   `root_context` and both claim epoch n+1; a PoK from an aborted attempt
   verifies in the retry. Suggest binding a reshare id.
3. **DKG PoK context** binds context, dealer, C0, R, not the threshold or
   the member set.
4. **FROST not bound to epoch or session**: a co-signer's answer is valid for
   any ask with that commitment and message; protection is single-use
   nonces on the asker's side.
5. **`cosign` answers for an asker id that is not a member** (nor checked
   against the roster); harmless, but refusing it is a validation change.
6. **Enrollment parts**: `from` is not bound (relabelling a part's sender
   still enrolls, fuzz-found, harmless); parts are not bound to the new id or
   the co-signer; duplicate senders are caught only by the x check
   (`BadShare`); k has no commitments, so a wrong k shows only at unlock.
   The enrollment host knows the mask seed and can recover a partner's
   weighted share (accepted in SPEC 6.35; lasts while x is unchanged).
   `next_id` can give a removed co-signer's id again without a key change.
7. **`pq_share::interpolate(&[])` and `sum(&[])` return 0** instead of an
   error (callers check counts today; the AEAD would fail later).
8. **The core accepts `allowed = None`** for every purpose, including Sync
   and Unlock (the apps pass pins); purpose is bound but not enforced
   (SPEC 13). Self-pairing (own identity as peer) is not refused by the
   core; `Roster` does not check unique ids or identities.
9. **Membership oracle**: a pinned host replies "unknown device" vs
   "handshake failed" (Apple `HostServer.serve`), telling a prober whether
   an identity is pinned.
10. **Labels**: handshake key labels are `vulti/hs2/...` under the
    `vulti/handshake/v3` DST (cosmetic; changing them breaks the protocol).
11. **Classical-only device sealing**: `seal_part` and `seal_kept` use P-256
    ECIES only, so enrollment parts and kept root shares are not
    post-quantum.
12. **libcrux NEON** code runs on arm64 but is outside the crates'
    stated formal verification; libcrux 0.0.x changelogs fix correctness
    bugs in ML-DSA (hint decoding, norm check). No arm64 constant-time
    testing exists anywhere.
13. **Known issues 3, 4, 5, 6, 7, 19** of SPEC.md apply to these modules
    unchanged (partials not session-bound; fingerprint omits the vault
    blob; dealings unsigned without echo; reshare does not retire old
    shares; first-pairing code not compared by the apps).
14. **Large dealings**: `collect` refuses a dealing whose commitment count
    is not the threshold, but only after serde has decoded (and validated)
    every point in it; the work is bounded by the app's frame size only.

## The signing root in a reshare

**Correction.** The first version of this report called this a new finding.
It is documented behaviour: SPEC.md 6.31 says that if a participant's app is
too old to deal the root, "the new shares have no root and the next change
tries again", and `ssh_tests.rs`
`a_participant_from_before_leaves_the_new_shares_without_a_root` asserts it.
What is new here is what follows from it.

**What released versions send** (the tags in the pre-squash history):

| Versions | Dealing's `sign` | Part's `s` |
|---|---|---|
| 0.1.6 to 0.1.12 (4 to 7 December 2026) | never | never |
| 0.1.13 to 26.6 (from 19 December 2026) | always | always |

0.1.12 and 26.6 use the same handshake version (3), and 0.1.12 ignores the
fields it does not know. So an old device can join a vault that has a root,
as the replacement device. It then holds a share without a root, and always
sends `s: None`.

**Run, not only read.** The real v0.1.12 bindings, built from its tag, against
the current core (at the level of the bindings; the apps were not run):

| Case | Current code |
|---|---|
| 1. Current devices 1 and 2 (root) replace 3, which runs 0.1.12 | Works. 1 and 2 have the root; 3 does not |
| 2. Then 2 is lost; 1 and 3 (still 0.1.12) replace it | Works. No share has a root |
| 3. As 2, but 3 updates its app first | **Refused**: `BadPeer { device: 3, "dealing from device 3 is invalid" }`; with 3's own public shares, the same of device 1 |
| 4. Participant 3 deals `sign` but leaves `s` out for device 2 only | Both finish: 1 with the root, 2 without. The next reshare by 1 and 2 is **refused** as in 3 |

**Why the refusal was not made.** It would refuse case 2, which works today.
Updating device 3 leads to case 3, which is refused already. A vault whose
only two remaining devices are 1 and 3 could then never replace the lost
one. Nor would refusing save the SSH keys: device 3 has no share of the
root, and one share cannot be reshared. Losing the root is the only way on.

**Case 3 is a fault today**, with no attacker: a device whose share has no
root deals a new one, while the other reshares the old one, and neither
dealing fits the other's. Every reshare with both among the participants
fails. A reshare by two devices that both have the root repairs it. Export
emergency key takes every device, so it fails too. Unlocking does not use
the root. Case 4 lets a malicious participant cause the same state; the
devices compare only the vault key (`ready`), so nobody is told.

**Options for the owner:**

- **A. Ask in the apps (recommended first).** Before saving, compare
  `hasSigningRoot()` of the old and the new share. If the root would go, say
  that SSH keys two devices sign with will stop working, and let the user
  choose. No change to the core or to a message.
- **B. Refuse half an answer (safe, narrow).** If every dealing has `sign`
  but a part has no `s`, refuse. No release sends that. It stops case 4 by a
  participant that is not the host. It does not stop one that leaves out
  both, which looks just like 0.1.12.
- **C. Repair case 3.** Let a vault whose participants do not all have the
  root go on without one, or with a new one, after the user agrees. This
  changes the protocol's behaviour, so it needs a cryptographer.
- **D. The full refusal**, only once no device older than 0.1.13 is
  supported *and* C is done.

**How the apps would show a refusal** (read only; no app code changed). It
would come from `reshareFinalize`, `emergencyFinalize` and the like, before
anything is saved. As a `BadPeer` or `Other`:

- Apple, `FailureText.describe` (`apple/Shared/Core/Unlock.swift`): "Failed".
- Windows and Linux, `reasonOf` (`ModelConfig.kt`): the reason "failed".
- Android, `describe` (`Engine.kt`): the binding's own message, passed on as
  the reason.

None of them says which device or what to do, so any refusal needs a string.

## Test results

Before (`cargo test --offline --release --workspace`, at `336499a`): exit 0;
37 result lines, 391 passed, 0 failed, 4 ignored.

After (same command, at `1075ec8`): exit 0;
40 result lines, 413 passed, 0 failed, 5 ignored. The 22 new tests: 9
fuzz, 4 model, 6 wipe (plus the ignored upstream one), and one each in
`pairing.rs`, `flow.rs` and the `pairing` unit tests. Every result line
of the run before is in the run after with the same counts, except
vulti-core's unit tests (95 to 96 passed). `cargo clippy --tests -p
vulti-core` and `cargo fmt --check` are clean. Only the counter unit
test was also run in a debug build.

The 1,000,000-input fuzz run: `VULTI_FUZZ_CASES=1000000 VULTI_FUZZ_SEED=7
cargo test --offline --release -p vulti-core --test protocol_fuzz --
--test-threads 2`: `test result: ok. 9 passed; 0 failed; 0 ignored; 0
measured; 0 filtered out; finished in 437.49s`.
