# shares: group.rs, rng.rs and sharing.rs in Blood

**BUILT since (2026-12-25): see `sharing.md`, `group.md` and `rng.md`. What
follows is the design as it was written before, kept as it is.**

## HANDOFF (work in progress)

**State: nothing is written. Only reading and design were done before the
wind-down.** There is no `blood/shares/`, no `harness/shares/`, no test, no
number. Everything below is a plan, from reading the sources; none of it was
compiled or run.

### Finished and tested

Nothing.

### Written but untested

Nothing.

### Not started

All of it: the Blood package, the harness, the differential runs, the
constant-time review, the speed table.

### What was read, and what it settles

Reference: `crates/vulti-core/src/{group,rng,sharing,error}.rs` of Vulti's
branch `align-core` (read in a local worktree of the Vulti repository).
Primitives: `blood/p256`, `blood/p384`, `blood/frost`, `blood/seal` (in
progress, another agent's) and `harness/seal/` in this repository.

1. **The cycle with `vault.rs` is not real for these three files.**
   `sharing.rs` names `crate::vault`, `crate::frost` and `crate::pq_share`
   only in doc comments; `group.rs` names `pq_share` and `seal` only in doc
   comments. No type or helper of `vault.rs` is needed, and no interface to
   it. The only tie is the field `KeyShare.pq: Option<p256::Scalar>`, which
   is a plain P-256 scalar carried along (`with_pq`).
2. **"The second key on Ed25519, made by the same dealings" is not in the
   core.** `sharing.rs` is generic and is instantiated on `Ed25519`; the
   pairing of a P-384 dealing with an Ed25519 one, and the choice between
   `reshare_finalize::<Ed25519>` and `dkg_finalize_from::<Ed25519>` when the
   old share has no root, are in `crates/vulti-ffi/src/lib.rs` (about lines
   2200 to 2415). The reshare decision in `reports/hardening/cproto.md`
   ("The signing root in a reshare": the refusal that was not made) concerns
   that binding code. In `sharing.rs` itself the only hardening change to
   keep is `reshare_finalize` refusing epoch `u32::MAX` with `EpochMismatch`
   before anything else; it is present in `align-core`.
3. **No earlier Blood port exists** of these modules (searched `blood/`,
   `crypto-seam/`, `seam/` for `KeyShare`, `dkg_deal`, `PublicShares`).
4. **Missing in the primitives, needed here** (compositions of existing
   field operations, not new primitives, but they must be written and
   reviewed):
   - `blood/p256` and `blood/p384` have no equality of two projective
     points. Needed four times (share against commitments, proof of
     knowledge, constant term against the weighted old share, sum of
     constants against the group key). As the RustCrypto crates do it:
     `X1 Z2 == X2 Z1` and `Y1 Z2 == Y2 Z1`, which is right for the identity
     `(0 : 1 : 0)` too.
   - Scalars of P-256 and P-384 as a type with add, subtract, multiply and
     invert: `mont.blood`'s `madd`, `msub`, `mmul`, `minv` with `FQ` do it;
     `blood/seal/rng.blood` has the shape for P-256 (`Scalar`, held in
     Montgomery form, `from_bytes`, `to_bytes`, `wipe`, `random_scalar`).
   - `minv` and `frost.scalar.invert` are constant time in the value
     inverted (the exponent is public); the denominators of the Lagrange
     coefficients are made of public ids anyway.

### Design chosen (not built)

**The curve abstraction.** Blood has no array sizes as parameters, so the
abstraction is by namespace and generated copies, as `blood/p384` is of
`blood/p256`:

| Namespace | What | How made |
|---|---|---|
| `shares` | `Error`, `DeviceId` helpers (`check_ids`), the service `Vc` (random bytes, as `blood/seal/rng.blood`), `rng.blood` | written once |
| `shares.p256`, `shares.p384` | copies of `blood/p256/{mont,params,point}.blood`, `blood/p384/{mont,params,point}.blood` | a `sync-copies.sh` like `harness/seal/sync-copies.sh` |
| `shares.frost.field`, `.scalar`, `.edwards` | copies of `blood/frost/{field,scalar,edwards}.blood` | same script, `frost.` to `shares.frost.` |
| `shares.c256`, `shares.c384` | the `VaultCurve` of each NIST curve: `Scalar`, `Point`, `Public`, `public`, `point`, `encode`, `decode`, `hash_to_scalar`, `Scalar.random` | one template, the second made by substitution (p256 to p384, 4 to 6 limbs, 32 to 48 bytes, 33 to 49, SHA-256 to SHA-384) |
| `shares.ced` | the same interface on Ed25519 (`EdPublic`: canonical, not the identity, torsion free) | written by hand |
| `shares.s256`, `shares.s384`, `shares.sed` | `id_scalar`, `lagrange_at_zero`, `lagrange_at`, and all of `sharing.rs` | one template file naming its curve as a placeholder namespace, three generated copies |

Record the commit each copy was taken from with
`git log -1 --format=%h -- blood/<pkg>` (not recorded yet).

**Facts of the Rust to keep exactly** (each a differential case):

- `dkg_deal_on` draws the constant BEFORE `deal` checks the dealer id and
  the threshold: a refused call has still taken one scalar of random bytes.
  Order of draws: constant, `threshold - 1` coefficients, then the proof's
  nonce.
- `Scalar::random` on P-256 and P-384 is rejection, not reduction: 32 or 48
  bytes big-endian, taken if below n, zero included (then `C::public`
  refuses the identity: `BadPoint`). `blood/p384/point.blood`
  `scalar_of_stream` and `blood/seal/rng.blood` `random_scalar` already do
  this. For Ed25519 it is expected to be 64 bytes reduced mod l
  (`from_bytes_mod_order_wide`); this was NOT checked against the
  curve25519-dalek source in the cargo cache and must be.
- `hash_to_scalar`: 4-byte big-endian length before the tag and before each
  part; SHA-256 / SHA-384 reduced mod n (one subtraction is enough, the
  digest being as long as n), SHA-512 reduced mod l (`from_wide`).
  Tag `vulti/dkg-pok/v1`, parts: context, one byte of dealer id, C0, R.
- Order of checks in `collect`: `check_ids(dealers)`, `check_ids(members)`,
  threshold and membership (`BadThreshold`), then per dealer in the order
  given: `Missing(d)`, `BadDealing(d)` (twice, or wrong count), `Missing(d)`
  (no share), `BadShare(d)`. `dkg_finalize_from` first `NotEnoughDevices`,
  then every dealing's proof in the order of `dealings` (not of `dealers`):
  `BadDealing(dealer)`. `reshare_finalize`: epoch, `NotEnoughDevices`, then
  per participant `Missing`, `BadDealing` (no old verification share, no
  commitment, wrong constant), then `collect`, then `GroupKeyChanged`.
- `verification_share_at` takes the first `threshold` member ids in
  ascending order.
- Maps (`BTreeMap<DeviceId, _>`) are sorted by id with one value per id;
  planned as a small sorted list type per curve, with a wipe for the one
  holding shares.
- Secret-holding types (`DealerSecret`, `KeyShare`) become linear structs
  with `wipe`; no `Show`.

**The seam and the harness.** Binary framing for the mathematics (scalars as
their fixed bytes, points compressed, lists with a count), random bytes as
an argument with a count of bytes used (the layer `Given` of
`blood/seal/seam.blood`), error codes carrying the blamed device. The Rust
side is the real `vulti_core::sharing`; `KeyShare.secret` is `pub(crate)`,
so the harness reads and makes key shares through their serde JSON.
`lagrange_at_zero` and `lagrange_at` are `pub(crate)`: drive them through
`reshare_deal` (C0 = λ·share·G) and `verification_share_at`, and transcribe
them in the harness only for the direct comparison (say so).

**Open question for whoever continues: the serde JSON forms.** `Dealing`,
`SchnorrProof`, `PublicShares` and `KeyShare` are stored and sent as serde
JSON. Not yet confirmed from the crate sources: NIST scalars as hex text,
NIST public keys as hex of their DER, an Ed25519 scalar as an array of 32
numbers, `EdPublic` as lower-case hex (this last one is in `group.rs`).
Planned as a second step after the mathematics, with `blood/sjson` as the
reader. `KeyShare<Ed25519>` can itself hold a `sign` (boxed in Rust):
whether Blood can express the recursive type was not tried.

### Next steps, in order

1. `blood/shares/package.blood` (`ffi: Ffi { symbols: ["vsh_*"] }`),
   `.gitignore` with `.blood/`, and the copy script; check it builds.
2. `c256` by hand, tested against `blood/p256`'s vectors; generate `c384`;
   write `ced`.
3. The sharing template and its three copies; port the Rust tests
   (`tests/flow.rs`, `tests/curve_p384.rs`, `tests/frost.rs` in vulti-core).
4. `harness/shares/` modelled on `harness/seal/` (own `[workspace]`, own
   copy of align-core's `Cargo.lock`, `cargo --offline`, build output in
   `target/m-shares`), added to `exclude` in the root `Cargo.toml`.
5. Differential runs the task asks for: 50,000 dealings per curve; 50,000
   reshares with each member absent in turn; every 2-subset interpolation;
   mixed Blood and Rust members; 100,000 tampered inputs with the same error
   and blamed member; encodings incl. malformed. Fixtures:
   `crates/vulti-core/tests/known_answers.json` and `tests/hash_pins.rs`.
6. Two or three deliberately broken copies, each shown to be caught.
7. Disassemble the release arm64 library and review what was added
   (`lt` is `@inline(never)` in the primitives for the reason given in
   `reports/crypto/p256.md`; check the new point equality and scalar code
   the same way).
8. JSON forms; then the "how to build on this" section.

### Known failing tests

None exist.

### Commands

None yet. The toolchain setting used here is
`PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1`
(Blood 0.0.22, `BLOOD_VERSION`), and `harness/seal/build-blood.sh` shows the
build line to copy.

### Scratch files

None were made; nothing outside this file needs carrying over.
