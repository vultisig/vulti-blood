# Phase 7, protocol side: pairing, sharing, FROST, co-signers

What Vulti's protocol cryptography is, which crates carry it, what could be
expressed in Blood and what must stay in an audited implementation. Seven
files of `crates/vulti-core/src` at `336499a3f89d4d6bc3a84789e0e01a0dee2b19cf`:
`pairing.rs` (747 lines), `sharing.rs` (463), `frost.rs` (325), `cosign.rs`
(287), `group.rs` (235), `pq_share.rs` (156), `pq_identity.rs` (121): 2,334
lines. The vault, emergency, unlock, seal, seal3, vault3 and rng modules are
another agent's; `seal3.rs` is described here only for the hybrid combiner.

Everything here was read from the source, `Cargo.lock` at the pin, and the
crates' own text in `~/.cargo/registry/src`. The hardening, model tests and
fuzzing are in `reports/hardening/cproto.md`.

**Short answer.** None of this can move to Blood as mathematics: Blood 0.0.22
has none of P-256, P-384, ML-KEM, ML-DSA or FROST, and calls its own
cryptography unaudited and not for production. About 700 of the 2,334 lines
are message framing, validation, roster and error mapping that Blood could
hold, calling Rust through the reverse seam. The handshakes, DKG/reshare and
FROST rounds hold secrets between messages, so their state must stay in Rust
as opaque handles; only the routing of messages between them can move.
Residual Rust after phase 7: about 1,600 lines of the 2,334, plus the seam
functions that expose them.

## 1. Crates, versions, audits

From `Cargo.lock` at the pin; "audit" means text in the crate's own files
under `~/.cargo/registry/src` that names one. No advisory database is on this
machine (`~/.cargo/advisory-db` absent), so advisories were not checked.

| Crate | Version | Features Vulti enables | Audit in the crate's own text |
|---|---|---|---|
| `p256` | 0.14.0 | arithmetic, ecdsa, group-digest, serde | None. README: never independently audited; "USE AT YOUR OWN RISK!" Constant time by `subtle` and constant-time formulas, generated assembly not assessed |
| `p384` | 0.14.0 | arithmetic, ecdsa, serde | None (same README text) |
| `primeorder` 0.14.0, `primefield` 0.14.0, `elliptic-curve` 0.14.3 | | (via p256/p384) | None found |
| `ecdsa` | 0.17.0 | (via p256) | None: README says it has never been audited |
| `crypto-bigint` | 0.7.11 | (via p256/p384) | NCC Group audit, no significant findings; README adds the code "has diverged significantly since the last audit" |
| `libcrux-ml-kem` | 0.0.12 | default off, `mlkem768` | None. README: portable and AVX2 arithmetic, NTT, serialization formally verified (hax/F\*); best-effort secret independence. **NEON is not in the verification claim**, and `build.rs` turns on the `simd128` (NEON) code on aarch64 by default: phones and Apple silicon run code outside the stated verification |
| `libcrux-ml-dsa` | 0.0.12 | std, `mldsa65` | None. Same verification statement, same NEON gap. Changelog: 0.0.8 fixed hint decoding and the signer-response norm check; 0.0.9 fixed AVX2 use_hint/iNTT; 0.0.12 made the portable infinity-norm check branch-free |
| `libcrux-sha3` 0.0.12, `-intrinsics` 0.0.10, `-secrets` 0.0.8, `-platform` 0.0.4 | | | None found |
| `frost-ed25519` | 3.0.0 | no default features | Only `frost-core` CHANGELOG: "Audit findings were addressed." (a 0.6/0.7-era entry); no audit report named in the README |
| `frost-core` 3.0.0 (`internals`), `frost-rerandomized` 3.0.0 | | | As above |
| `curve25519-dalek` | 5.1.0 (Vulti) and **4.1.3** (frost) | 5.1: alloc, zeroize, group, serde, precomputed-tables | CHANGELOG mentions a fix from "a Quarkslab audit"; README: constant time "at least on x86_64 targets"; does not zero the stack. Two versions are linked |
| `chacha20poly1305` 0.10.1, `chacha20` 0.9.1, `poly1305` 0.8.0 | | default, alloc, getrandom; chacha20 zeroize | NCC Group audit cited, no significant findings (poly1305: before its AVX2 backend; portable code constant time only with a constant-time multiplier) |
| `hkdf` 0.12.4, `hmac` 0.12.1/0.13.0, `sha2` 0.10.9/0.11.3, `subtle` 2.6.1, `zeroize` 1.9.2, `rand_core` 0.10.1/0.6.4, `getrandom` 0.4.3/0.2.17, `serdect` 0.4.3, `serde_json` 1.0.157 | | | None found locally |

Constant time on arm64: no crate above claims a measured constant-time
property on aarch64. The RustCrypto curves claim constant-time source, not
assembly; dalek claims x86_64; libcrux claims best-effort plus type checks.
Vulti's own code compares tags with `subtle::ConstantTimeEq` and branches on
public values only; no dynamic constant-time test (dudect-style) exists
anywhere in the workspace. **This is the phase's stated need that nothing
meets today.**

## 2. What each construction claims

- **Pairing handshake** (`pairing.rs`, DST `vulti/handshake/v3`, version 3
  only): a three-message, SIGMA-style authenticated key exchange shaped like
  Noise XX with a pre-shared out-of-band secret (the QR), made hybrid. Key
  agreement: ephemeral P-384 ECDH plus an ephemeral ML-KEM-768 (FIPS 203)
  encapsulation; authentication: P-256 ECDSA identity plus ML-DSA-65 (FIPS
  204) signatures over the transcript hash, and an HMAC-like confirmation tag
  keyed with the QR secret. No standard claims this exact pattern; SPEC.md
  calls it Vulti's own.
- **Hybrid combiner, handshake**: `HKDF-SHA256(salt = QR secret (16), ikm = x
  (P-384 shared x, 48) || ss (ML-KEM, 32) || th2)`, labels
  `vulti/hs2/key/i2r`, `vulti/hs2/key/r2i`, `vulti/hs2/confirm/i`,
  `vulti/hs2/code`; the responder's tag before the KEM is `HKDF(salt = QR
  secret, ikm = x || th1, "vulti/hs2/confirm/r")`. th1 covers the offer, the
  responder's identity, ephemeral, ML-KEM key and ML-DSA key; th2 = SHA-256(DST
  || th1 || ciphertext || initiator's ML-DSA key). Both secrets are needed: a
  break of either alone leaves the session keys hidden.
- **Hybrid combiner, sealing** (`seal3.rs`, not mine): `HKDF-SHA256(salt =
  none, ikm = Z (P-384 ECDH, 49 bytes compressed) || ss (ML-KEM-768),
  info = "vulti/seal/v3" || R || ct || Q || SHA-256(ek))`, then
  ChaCha20-Poly1305 with nonce 0. It binds both ciphertexts and both public
  keys, in the manner of X-Wing; the vault key wrap uses `x·R || k` with
  `vulti/vault-key/v3 || R || P`.
- **Threshold vault key** (`sharing.rs`): 2-of-n Feldman VSS DKG on P-384
  (Pedersen-style "each dealer deals, sum the shares"), with a Schnorr proof
  of knowledge of each dealer's constant (DST `vulti/dkg-pok/v1`, binds
  context, dealer, C0, R). Reshare: each old participant deals its
  Lagrange-weighted share; the new verification shares must give the same
  group key. Not a standard; no claim to one.
- **Shamir key k** (`pq_share.rs`): plain Shamir over the P-256 scalar field,
  no commitments; reshare as above.
- **Signing root** (`frost.rs`): FROST per RFC 9591, ciphersuite
  `FROST-ED25519-SHA512-v1`, implemented by ZF `frost-ed25519` 3.0.0. Root
  shares are dealt with Vulti's own DKG over Ed25519 (`dkg_deal_on::<Ed25519>`,
  context `vulti/sign-root/v1 || vault key || epoch || participants`), not
  frost's DKG. Each SSH key is the root plus an additive tweak `t =
  SHA-512-to-scalar("vulti/ssh-key/v1", R, key_id)`; every share gets `+t`.
- **Co-signer enrollment** (`cosign.rs`): two members each give a new id
  their share weighted by its Lagrange coefficient at the new id, masked with
  `vulti/cosign-mask/x|k/v1` from a shared 32-byte seed; the masks cancel in
  the sum. The new x share is checked against `f(new_id)·G`; k is not
  checkable. Proof of holding a share: Schnorr, DST `vulti/cosign-holds/v1`.
- **Identities** (`pq_identity.rs`): ML-DSA-65, 32-byte seed, 1,952-byte
  public key, 3,309-byte signature, context `vulti/id/v3`, hedged signing.

## 3. Messages

Sizes in bytes. "Auth" is what authenticates the message.

**Pairing** (any purpose: Pair 1, Unlock 2, Reshare 3, Share 4, Sync 5,
Cosign 6; purpose is bound into the keys but not enforced by the core):

| # | From → to | Contents | Auth | State held after |
|---|---|---|---|---|
| 1 Offer (QR, 116; text `VULTI1:` + 232 hex) | I → R, out of band | version 3, purpose, session id 16, I's P-256 identity 33, I's P-384 ephemeral 49, QR secret 16 | the channel (camera); nothing in band | I: offer and ephemeral scalar (`Initiator`, wiped on drop) |
| 2 Response (6,559 + DER) | R → I, relay | R identity 33, R ephemeral 49, ML-KEM ek 1,184, R ML-DSA key 1,952, tag 32, ML-DSA sig 3,309, ECDSA DER | tag (QR secret, x, th1); both signatures over `DST/responder || th1`; pin if `allowed` | R: offer, th1, x 48, ML-KEM seed 64, pin (`Responder`, x and seed wiped on drop) |
| 3 Finish (6,381 + DER) | I → R | ML-KEM ct 1,088, I ML-DSA key 1,952, tag 32, ML-DSA sig 3,309, ECDSA DER | tag (`confirm/i`, keyed from x, ss, th2); both signatures over `DST/initiator || th2`; pin | both: `Session` (two ChaCha20-Poly1305 keys and counters, code) |
| n Session message | either | ChaCha20-Poly1305 ciphertext, nonce `0000 || counter (u64 BE)`, AAD session id | the AEAD; order by counter | counters |

Both `finish` and `complete` take `self`: each step runs once, success or
not; the bindings keep them in `Mutex<Option<_>>` and `take()` them.

**Setup DKG / reshare** (app messages over a session, framed by the apps):
dealing `{dealer, commitments[t], proof{R, s}}` broadcast through the host;
private shares `{from, to, share}` over pairwise sessions (relayed 2 ↔ 3
without interpretation); finalize checks each share against the
commitments, the proofs, and for reshare that the group key is unchanged.
Dealings are not signed and there is no echo round (SPEC known issue 6):
consistency rests on the host forwarding the same dealing to all.

**FROST signing** (two devices): asker → co-signer `ssh_ask{id, key_id,
data, commitment (64: hiding || binding), from}` over the code-pieces
channel; co-signer → asker `{commitment, share}` (the co-signer's
commitment and its signature share, made in one call by `cosign`);
asker aggregates and verifies. Auth: the session the ask travels on, and the
final signature check; nothing in the FROST messages names the epoch or the
session.

**Co-signer enrollment**: `cosign_request{challenge, id, seed}` host → owner;
each of two members sends `seal_part(enroll_part(...), cosigner key)`
(ECIES P-256 only, AAD `vulti/cosign-part/v1`); the co-signer opens both and
`enroll_finish`es. `HoldsShare{id, epoch, R, s}` proves a member's share.

## 4. Keys and shares

| Secret | Size | Derivation | Storage | Wiping |
|---|---|---|---|---|
| Identity (P-256) | 32 | device key, platform keystore | platform | platform |
| Identity (ML-DSA-65 seed) | 32 | random | sealed by the apps | seed wiped on drop; libcrux's expanded signing key (4,032) is not |
| QR secret | 16 | random | in the offer only | **now** wiped when the offer drops (was not) |
| P-384 ephemeral (I) | 48 | random | `Initiator` | wiped on drop |
| x (P-384 shared) | 48 | ECDH | `Responder` | wiped on drop |
| ML-KEM seed (R) | 64 | random | `Responder` | wiped; libcrux's expanded private key is not |
| Session keys | 2 × 32 | HKDF | `ChaCha20Poly1305` | chacha20poly1305 wipes its key on drop |
| Vault share s_i (P-384) | 48 | DKG/reshare sum | `KeyShare` (JSON blob sealed by the apps) | `KeyShare` drop wipes `secret` and `pq` |
| k share (P-256) | 32 | Shamir | `KeyShare.pq` | as above |
| Root share (Ed25519) | 32 | DKG on Ed25519 | `KeyShare.sign`, sealed under the device key (`seal_kept`) | as above |
| Dealer polynomial | t × scalar | random, constant = secret | `DealerSecret` / `Poly` | wiped on drop; **now** no freed copies |
| FROST nonces | 2 × 32 | frost-core hedged: H3(random 32 || share) | `Nonces`, never serialized | ZeroizeOnDrop; frost-core frees its hash input unwiped (upstream) |
| Enrollment parts x, k | 48 + 32 | Lagrange-weighted share + mask | `EnrollPart` | wiped on drop; **now** no freed JSON copy when sealed |

## 5. FROST nonces

- Generated in `frost::commit` by `frost::round1::commit(signing_share,
  OsRng)`: frost-core draws 32 random bytes and hashes them with the signing
  share (H3), once for hiding and once for binding. A weak RNG alone does not
  repeat a nonce.
- Kept between rounds only in memory, in `Nonces`, which is moved into
  `sign_share` and cannot be used twice by type; the bindings' `SshSignSession`
  holds it in `Mutex<Option<Nonces>>` and `take()`s it, so `finish` works once
  even if it fails.
- Destroyed: `SigningNonces` is `ZeroizeOnDrop`. Not destroyed: frost-core
  3.0.0 builds `random || share` in a heap `Vec` and frees it unwiped; the
  ignored test `a_commitment_leaves_no_copy_of_the_signing_share` shows 4
  freed blocks holding the tweaked share per `commit`.
- Retried round: a new ask is a new `commit` with fresh nonces; the old
  `Nonces` is dropped.
- Restart mid-round: the nonces are gone; the ask times out (60 s in the
  apps). Nothing is persisted, so nothing can be replayed after a restart.
- Same commitment presented twice to the co-signer: `cosign` makes fresh
  nonces on every call, so two answers to one asker commitment use different
  co-signer nonces. Both answers are valid shares for the same asker
  commitment; the asker can consume only one (its own nonces are single-use).
  The model test checks that no nonce appears twice in 25,920 commitments
  and that answers to a man in the middle never aggregate.
- frost-core's `sign` checks that the signer's own commitment is in the
  package, requires exactly the threshold of commitments, and `aggregate`
  verifies the result (and its cheater detection fails closed).

## 6. Identifiers and participant sets

- `group::check_ids` refuses id 0 and duplicates in every participant list
  passed to Lagrange; ids are `u8` (members 1–5, co-signers 6–15), FROST ids
  are the same numbers as `u16`.
- Threshold below 2 is refused when dealing; `dkg_finalize` needs dealings
  from every listed member.
- `enroll_finish` derives its pair from the parts' `from` fields; a
  duplicate pair is refused only because the summed x does not match
  (`BadShare`), and the `from` label is not bound (fuzzing found that
  relabelling one part's sender to another member still yields the same,
  correct share: harmless, reported).
- `cosign` signs for an asker id that is not a member (harmless: the asker
  can't aggregate without a share), and for the co-signer's own id it is
  refused.
- `Roster` does not check that ids or identities are unique; pairing does
  not refuse the device's own identity as peer (the apps check both).

## 7. Transcript and context binding

- Handshake: both signatures and both tags cover th1/th2, which include the
  whole offer (version, purpose, session id, QR secret), both identities,
  both ephemerals, both ML-DSA keys, the KEM key and ciphertext. A message
  from another handshake fails (model test: 1,516 orders, any cross-delivery
  refused). Not bound: the vault, the roster, the epoch; the purpose is bound
  but not enforced (known issue 13).
- Session messages: AAD is the session id; counters per direction. Reflection
  fails (different keys per direction); replay and reordering fail.
- DKG proofs: bound to the context the app passes (setup id, or
  `root_context(vault, epoch, participants)`), dealer, C0, R; not to the
  threshold or the member set. The epoch is a counter, so two different
  reshares from the same epoch with the same participants share a context.
- FROST: bound to the message and the tweaked key (via the verifying key in
  the challenge); not to the epoch or a session. An old share's signature is
  still a valid signature of the same key.
- Co-signer parts: not bound to the new id or the co-signer (masks are, by
  the seed); `HoldsShare` binds id, verification share, R and context.
- Partials and dealings are not bound to a session (known issues 3, 6).

## 8. Downgrade

There is one handshake version (3) and it always carries both ML-KEM and
both signatures: no negotiation, nothing to downgrade. Device-key sealing of
enrollment parts and kept root shares is P-256 only (classical) by design
(`seal_part`, `seal_kept`), which is a post-quantum gap, not a downgrade.

## 9. The split: P / L / K

P: primitive or construction, must stay in an audited implementation (here:
Rust and its crates). L: framing, state machines, validation, error mapping
that Blood could hold, calling the reverse seam. K: key-handling glue (who
holds which secret, wiping, sealing to device keys) that stays with the
secrets. Lines are by item, rounded; the remainder is module docs, imports
and tests.

| Module | Lines | P | L | K | Docs/tests |
|---|---|---|---|---|---|
| `pairing.rs` | 747 | 290: ECDH, KEM, transcripts, key schedule, tags, signatures, session AEAD, roster fingerprint | 300: QR link/text, offer framing, Pin, Purpose, message splitting, pin checks, roster lookups | 90: identity trait, Keys, ephemeral/secret custody | 67 |
| `sharing.rs` | 463 | 160: polynomials, commitments, PoK, Lagrange in the exponent, share checks | 155: dealing/public-share formats, participant and threshold checks, epoch | 110: DealerSecret, KeyShare, collect | 37 |
| `frost.rs` | 325 | 110: tweak, key packages, commit/sign/aggregate calls | 95: commitment framing, signing package, root_context | 70: OS RNG adapter, seal_kept, Nonces | 50 |
| `cosign.rs` | 287 | 90: masks, weighted shares, Schnorr holds-proof | 95: id ranges, pair checks, with/without co-signer | 70: EnrollPart, seal/open part | 30 |
| `group.rs` | 235 | 160: Lagrange, hash-to-scalar, curve impls, Ed25519 point checks | 50: id checks, encodings | 0 | 25 |
| `pq_share.rs` | 156 | 90: Shamir deal/reshare/interpolate | 0 | 20: Poly | 45 |
| `pq_identity.rs` | 121 | 55: ML-DSA keygen/sign/verify | 10 | 30: seed custody | 25 |
| **Total** | 2,334 | **955** | **705** | **390** | 280 |

**Safe in another language, with the mathematics in Rust:** offer/QR text
framing, message splitting and length checks (Rust re-checks), the roster
and its lookups, purpose routing, the app protocols that move dealings,
shares and asks between devices, timeouts and session lifetimes, participant
list construction, error mapping.

**Not safe to split:** the handshake between its messages (Initiator holds
the ephemeral scalar; Responder holds x and the ML-KEM seed), a dealer
between dealing and sending shares (the polynomial), a key share at any
time, FROST nonces between `commit` and `sign_share`, enrollment parts. If
any of these crossed the seam as bytes, Blood would hold secrets in memory
it cannot reliably wipe (a trap skips `defer`), and a Blood bug could reuse
a FROST nonce. Recommended boundary: opaque Rust-held handles in the style
`seam/crypto.h` already uses (4,096 handles, released once, wiped):
`Initiator`, `Responder`, `Session` (seal/open by handle), `DealerSecret`
(share_for by handle, recipient id in, encrypted share out only through a
Session handle), `KeyShare`, `Nonces` (consumed by the sign call, so the
handle dies with it). Blood then holds public bytes and handles only.

**Residual Rust after phase 7:** P + K ≈ 1,345 lines, plus the module docs
and the seam's exports, ≈ 1,600 lines; ≈ 700 lines of L could move.

## 10. Could Blood ever hold these?

From `blood guide` and `blood map --sig 'std/crypto/*.blood'` (blood 0.0.22,
#609f4152, toolchain `~/.blood/toolchains/v0.0.22`):

| Needed | In Blood 0.0.22 std |
|---|---|
| ML-KEM (FIPS 203) | No |
| ML-DSA (FIPS 204) | No |
| FROST | No |
| P-256 / P-384 (ECDH, ECDSA) | No |
| Ed25519 | Yes: keygen, sign, verify (no scalar or point arithmetic, so no FROST on top) |
| X25519 | Yes |
| HKDF-SHA256/384/512, ChaCha20-Poly1305, SHA-2/3 | Yes |
| Noise-style handshake | No (`pkg/noise` is a media package) |
| Wipeable secrets | `linear struct Secret<T>` with wipe; `ct` helpers |

Maturity, in its own words: README.md, "**Blood is early pre-alpha and will
change a lot, with no backward compatibility before 1.0.**" and "The
cryptography and TLS are unaudited. **Do not use them in production.**";
share/migrations/UPGRADE.md: "Cryptography and TLS packages remain
unaudited; do not use them in production."; the skill file: Crypto and TLS
"are unaudited — not for production". Nothing tests constant time on arm64,
and a trap skips `defer`, so a wipe in `defer` may not run.

So Blood cannot hold this mathematics now, and should not before its
cryptography is audited and has the curves and lattice schemes at all.

## 11. For the owner and a cryptographer

Listed with evidence in `reports/hardening/cproto.md`, section "Needs the
owner and a cryptographer". In short: SPEC known issues 3, 4, 5, 6, 7, 13
and 19 as they touch these modules; a reshare that drops the signing root
if any participant omits it; epoch as counter (contexts repeat across
aborted reshares); PoK context without threshold and members; FROST not
bound to epoch or session; enrollment parts not bound to the new id or the
co-signer, `from` not bound; `cosign` accepting a non-member asker;
`interpolate`/`sum` of nothing returning 0; k shares unverifiable; the
enrollment host can recover a partner's share (accepted in SPEC 6.35, lasts
as x never changes); `allowed = None` accepted for Sync/Unlock by the core;
own identity accepted as peer; roster without uniqueness checks; `hs2`
labels under the v3 DST (cosmetic); device-key sealing P-256 only; a pinned
responder's errors are a membership oracle; large dealings cost about a
second of point decoding per megabyte; libcrux NEON outside the
verification claim; libcrux expanded keys and frost-core's nonce input left
unwiped.
