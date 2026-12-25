# sharing.rs in Blood (experiment, 2026-12-25)

## State

**At or under Rust's time in every public operation** (0.07 to 0.81; `decisions.md`
13). **Correct: group, rng and sharing are ported and can be built on.** All of
vulti-core's `sharing.rs` (commit 3f6bfc16) is in Blood on P-384, P-256 and
Ed25519, its JSON forms included. It gave the same bytes, or the same error
naming the same device, as the real module in 3,401,336 comparisons
(1,700,765 on the first seed, 1,700,571 on the second), 906,012 of them
refusals, **0 mismatches**. With group and rng: 9,712,164 comparisons, 0
mismatches. The core's stored P-384 key generation (`known_answers.json`) is
read, reproduced and written back byte for byte, and the three pins of
dealings in its `hash_pins.rs` come out of Blood. Fifteen broken copies are
all caught. **Final before the freeze** (`decisions.md` 15). Linux x86-64 only.

Nothing here ships and nothing is production ready: no cryptographer has
reviewed it.

**Open**
- **Copies of secrets are left on the stack** ("What is left behind").
- arm64 was not built, and its machine code not read.
- The `KeyShare::clone` of Rust has no counterpart: a key share is linear.

**For the owner and a cryptographer** (nothing was changed; the port does what
Rust does)
1. **A stored scalar with digits missing is accepted.** serdect 0.4.3 does
   not check the length of a hex text that is too short: `"secret":"01"` in
   a key share, `pq`, or the `s` of a proof is read as the byte 01 followed
   by zeros, and `""` as zero. So a damaged key share can load as another
   key share. Same cause, probably, as item 2 of the hand-off's findings
   (passkey keys of 24 to 31 bytes).
2. **Rust leaves secrets unwiped** where it could wipe them: in
   `dkg_deal_on` the constant and the proof's nonce `k` (who learns `k` can
   work out the dealer's constant from the public proof), in `reshare_deal`
   the weighted share, and in `deal` the vector of coefficients when a
   commitment is refused, which is freed as it is.
   Looked for since: after `reshare_deal` a whole copy of Lagrange x key
   share is on Rust's stack, on all three curves. The coefficient is public,
   so it gives the old share. Blood leaves none of it, but the share itself.
3. **Writing an Ed25519 key share as JSON takes a time that depends on it,**
   on both sides: its bytes are decimal numbers of one to three digits. In
   Rust, serde_json also looks up every character of a NIST scalar's hex in
   a table. Whoever can measure a device storing its share is close to it
   already; a cryptographer should say whether that matters.

## P-384 resynced (2026-12-25, by the p384 session, at the coordinator's request)

**What changed:** only the four copies of blood/p384 here
(`p384_mont`, `p384_params`, `p384_point`, `p384_scalar`), by
`harness-shares/sync-copies.sh`, to blood/p384 as of 06de23b (its "Speed
against Rust": faster product, safegcd inversion, square-root chain, table
of G; reports/crypto/p384.md). Nothing else in blood/shares was touched.
`group_p384` still multiplies G like any other point (`times(generator(),
k)`): `times_base` is not used yet, because group_p256 is generated from
group_p384 and blood/p256 has no `times_base`.

**Not taken:** blood/sjson changed on main (c38483d) and this package's
copy was left as it was, for its owner. So `sync-copies.sh --check` fails
on `sjson.blood` alone; the library below was built with the check
skipped (`VSH_PKG` set), with the old sjson copy.

**Gate, Linux x86-64**, the steps of "How to rerun":

- Blood tests 9 of 9, dev and `--release`.
- Differential, first seed in full: **4,837,374 comparisons, 0
  mismatches**, 1,185,028 refused by both; seed 2 at 25%: **1,170,338, 0
  mismatches**. Both the very counts of `results/`; `known_answers` and
  `hash_pins` pass.
- Broken copies: **12 of 12 caught**, every one with the same counts as
  the table above.
- Taint (`tools/taint.py`): 21 places, as before, 0 addresses; the places
  moved where the compiler inlined differently (`encode` into
  `put_public_json`).
- Residue: no row has more whole copies than in `results/`; two have one
  fewer (`dkg_finalize 384` 4 to 3, key share JSON 384 3 to 2); the drawn
  scalar's limbs after `random_scalar 384`: 0 whole copies, 2 loose words.
  (A first resync left one whole copy there; blood/p384's `limbs_of` was
  inlined to remove it, 06de23b.)
- `harness-ct/tools/branch_budget.py shares`: passes on both back ends.
  On the way it found `fmul` calling `row` and `add_row` out of line in
  this package's build only (fixed in blood/p384, e9f45fc).
- Speed (`bench`, load about 2; Rust with `lto = true`, opt-level 3,
  default codegen units, as the release profile of vultisig/vulti's
  workspace):

| Step | Blood / Rust, built-in back end | clang back end (`BLOOD_RELEASE_CC=clang`) | before |
|---|---|---|---|
| P-384 dkg_deal | 0.50 | 0.53 | 0.80 |
| P-384 dkg_finalize | 0.56 | 0.53 | 0.78 |
| P-384 reshare_deal | 0.48 | 0.53 | 0.80 |
| P-384 KeyShare read, written | 0.42 | 0.41 | 0.50 |

P-256 and Ed25519 rows are unchanged code (0.98 to 1.03 and 2.4 to 2.6).

## Everything resynced, tables of the base points, a constructor (2026-12-25)

The code this describes is the code of this commit; every run below was on it.

**What changed**
- Copies resynced: `sjson` 64951c1, `frost` ef97bce, `p256` 205e282. `p384`
  is 5beed0c's.
- `times_base` in the three groups (k times the base point by its table),
  used for every such product here: commitments, the proof, its check, the
  check of a dealt share.
- `eval_commitments` multiplies by a device id with at most 7 doublings, not
  as by a whole scalar. VARIABLE TIME in the id. Ids and commitments are
  public.
- `times_public` for a challenge or a Lagrange coefficient times a public
  point: variable time on Ed25519 only (`mul_vartime`).
- `KeyShare.from_parts(id, secret, public, pq, sign)`: Rust's struct literal,
  for the packages that stand for the core's other modules; `sealed_key` is
  none. It checks nothing, as there. The scalars stay the caller's to wipe;
  `public` and `sign` are taken over. The harness makes shares anew with it
  and compares with what Rust writes of the same parts: 18,677 comparisons
  on the first seed, 18,853 on the second.

**Gate, Linux x86-64**
- Blood tests 10 of 10, dev and `--release`.
- Differential: first seed in full **4,856,051 comparisons, 0 mismatches**,
  1,186,094 refused by both; seed 2 in full **4,856,113, 0 mismatches**,
  1,184,354 refused (at 25% before the push, in full after it). The cases are the earlier ones; what is added is
  `from_parts`. `known_answers` and `hash_pins` pass.
- Broken copies: 14 of 14 caught (table below), two of them new.
- Taint: 20 places, **0 addresses**, on the built-in back end and on clang:
  the answers listed under "Constant time". Marked are the random bytes and
  the dealt shares.
- `harness-ct/tools/branch_budget.py shares` passes on both back ends. It
  leaves out the table functions, which are used now. A copy of it with those
  and blood/p256's budget: no function over its number, no division, on both;
  `p256.mmul` and `p256.fp_pow_c1` are not in the library as functions, and
  their callers were not read for it. The tool itself is another session's
  and was not changed.
- Residue: "What is left behind". **One count went up:** P-256
  `dkg_finalize` leaves 4 whole copies of the key share, 3 before. How many
  slots a scalar passes through depends on what the compiler puts inline;
  `key_share` and `random_scalar` are forced inline because without that
  P-384 `dkg_finalize` and `random_scalar` each left one more too.

## The last resync before the freeze (2026-12-25)

The numbers of this report are of this code unless a section says otherwise.

- **Copies:** `p384` bcce485 (a key is written into a variable, not
  returned), `sjson` 5ef0227. `p256` and `frost` are 6648ead: the files copied
  here did not change.
- **Hashing** gives short parts to the hash together, by way of 256 bytes that
  are wiped. **`check_ids`** keeps a bit for each id instead of comparing
  pairs.
- **Gate:** Blood 10 of 10, dev and release; both seeds in full, 4,856,051 and
  4,856,113 comparisons, **0 mismatches**; known answers and pins; broken
  copies 15 of 15, one of them new (parts lost when the 256 bytes are full);
  taint 20 places, 0 addresses, on both back ends; the branch budget as
  before; residue: no count of whole copies changed.

## Building on it

- Package `blood/shares`. Curves: `shares.s384` (the vault key),
  `shares.s256`, `shares.sed` (the signing root); under them `shares.c384`,
  `shares.c256`, `shares.ced` (points, scalars, hashing, Lagrange) and
  `shares` (errors, random bytes). `dkg_deal` here is Rust's `dkg_deal_on`.
- **To copy it**, copy every file of `blood/shares` except `package.blood`,
  `seam*.blood` and `shares_tests.blood`, and put your package's name in
  front: `s/\bshares\./yours.shares./g` and `s/^namespace shares/namespace
  yours.shares/`, comments aside. Do it by a `sync-copies.sh` with
  `--check`, as here. Copy THESE files, not `blood/p256`, `p384`, `frost`
  and `sjson` beside them: they are inside, and a second copy would be
  another type.
- Edit only the `_p384` files, `group_ed.blood`, `error`, `json`, `rng`,
  `seam` and the tests. The rest is generated by
  `harness-shares/sync-copies.sh`.
- Random bytes: `needs { shares.Vc }`. The app gives `shares.System`, a test
  its own layer (`Given` in `seam.blood`).
- `KeyShare`, `Shares`, `DealerSecret` and `Dealt` are linear: give them to
  `release`. The buffer of `KeyShare.to_json` is yours to `zeroize`.
  `KeyShare.secret_scalar` and `pq_scalar` stand for Rust's crate-private
  field, for unlock and cosign; `KeyShare.from_parts` for its struct literal.
- **Not settled:** the wipes wait for the compiler (`reports/decisions.md`,
  11), and signatures here may change with that. `shares.Error` has only the
  errors these modules raise, so a package on top needs its own that holds
  it. JSON refusals are `BadJson`, without serde's text.

## What was written

| File | Lines | |
|---|---|---|
| `sharing_p384.blood` | 653 | sharing.rs and its JSON forms; the copies for P-256 and Ed25519 are generated |
| `json.blood` | 107 | hex, small numbers, ids as names |
| `group_*`, `lagrange_*`, `error`, `rng` | 474 by hand | `group.md`, `rng.md` |
| `seam.blood`, `seam_curve_p384.blood` | 429 | 12 C functions for the harness |
| `shares_tests.blood` | 254 | 10 tests |
| `harness-shares/` | about 2,000 | reference, tests, checks, speed |

Copies: `blood/p256`, `p384` (with the scalar type and point equality added
for this), `frost` (field, scalar, edwards), and `sjson`. A stored or sent
form is read with `Doc.parse` (serde's `from_slice`), as the core's callers
read them.

Kept exactly, each a case of its own: the constant is drawn before the
dealer's id and the threshold are looked at; the order of every check; the
FIRST of two dealings is looked at by `reshare_finalize`, two are refused
later by `collect`; `verification_share_at` uses the lowest `threshold` ids;
epoch 4294967295 is refused; serde's array form of a struct, a member given
twice, unknown members, `null`, and 127 levels of nesting.

## Tests

No test here can be skipped for want of the Blood library: it is linked
statically, and the harness does not build without it (`build.rs`). The older
kit's `VB_REQUIRE_BLOOD` is not used.

Blood: 10 of 10, dev and `--release`: the Rust tests of `flow.rs`,
`curve_p384.rs` and `frost.rs` that concern sharing. What those unlock or
sign with is another module, so the shares are put together in the open
instead.

Differential, first seed (`harness-shares/results/`; the second seed ran as
many):

| Part | P-384 | P-256 | Ed25519 |
|---|---|---|---|
| Dealings (`dkg_deal_on`) | 55,793 | 55,817 | 55,988 |
| `dkg_finalize`, `dkg_finalize_from` | 25,603 | 25,570 | 25,557 |
| Reshare dealings | 106,862 | 106,650 | 106,414 |
| Reshares finalized | 50,000 | 50,000 | 50,000 |
| ... with one member absent, in turn | 26,560 | 26,544 | 26,432 |
| Something wrong, all steps | 109,954 | 109,849 | 110,186 |
| JSON read and written, half of it changed | 206,113 | 206,281 | 206,283 |
| A key share out of its parts | 6,113 | 6,281 | 6,283 |

- The steps of one key generation are passed from side to side at random:
  Blood's dealings go into Rust's finalize and the other way round.
- In one key generation in eight every device finalizes: all public shares
  are the same, and every ordered pair of a 2-of-n (40,832 pairs) makes the
  group's key.
- "Something wrong" is 28 kinds of change, sometimes two at once. All 9
  errors these modules can give came up, `BadDealing` most (78,663), with
  the device named compared too.
- A reshare "with every member needed" (about half) cannot have one absent.

**A gap the first version of the tests had.** The JSON reader copied from
`blood/sjson` refuses a member serde does not know when its text is not
UTF-8; Rust passes over it. Another session found this in the passkey port.
The tests here did not try it. Now they do: 56 of 10,304 cases on Ed25519
differed with the old reader, none with the mended one. The source,
`blood/sjson`, has since been mended too (`sjson-utf8.md`), and this package's
copy is again the source as it is. Both runs were repeated after that and
again with the code as it is now: 0 mismatches.

**Broken copies**, each on 2% of the cases (mismatches of comparisons):

| The one change | Blood tests that fail, of 10 | Differential |
|---|---|---|
| share not checked | 1 | tampered-25519 136/2229, tampered-256 148/2205, tampered-384 149/2192 |
| proof not checked | 1 | tampered-25519 198/2229, tampered-256 231/2205, tampered-384 203/2192 |
| id checked before the first draw | 0 | tampered-25519 66/2229, tampered-256 66/2205, tampered-384 54/2192 |
| Lagrange sign | 3 | lagrange-25519 587/6036, lagrange-256 559/6036, lagrange-384 570/6036, reshare-25519 2914/3187, reshare-256 2909/3155, reshare-384 2801/3254, tampered-25519 450/2229, tampered-256 481/2205, tampered-384 476/2192 |
| epoch wraps | 1 | tampered-25519 21/2229, tampered-256 18/2205, tampered-384 15/2192 |
| hash length little-endian | 0 | hash-to-scalar-25519 1945/2000, hash-to-scalar-256 1960/2000, hash-to-scalar-384 1964/2000, dkg-25519 1664/1666, dkg-256 1605/1606, dkg-384 1615/1616, tampered-25519 613/2229, tampered-256 619/2205, tampered-384 651/2192 |
| a second dealing not noticed | 0 | tampered-25519 25/2229, tampered-256 31/2205, tampered-384 38/2192 |
| constant of a reshare not checked | 1 | tampered-25519 61/2229, tampered-256 89/2205, tampered-384 84/2192 |
| Ed25519 torsion not checked | 1 | json-values-25519 266/8000, points-25519 596/2998, json-25519 39/4236, json-256 2/4260, json-384 1/4274 |
| u32 big-endian | 0 | rng 908/4000 |
| short hex scalar refused | 0 | json-values-256 142/8000, json-values-384 166/8000, json-25519 1/4236, json-256 2/4260, json-384 3/4274 |
| random scalar reduced, not rejected | 0 | random-scalar-256 753/2000, random-scalar-384 723/2000, dkg-256 4/1606, dkg-384 6/1614, tampered-256 74/2205, tampered-384 66/2192 |
| ids times a point loses a bit | 0 | reshare-25519 528/3266, reshare-256 540/3247, reshare-384 488/3350, tampered-25519 85/2229, tampered-256 147/2205, tampered-384 113/2192; the three key generations stop at the first refusal |
| parts hashed together lost when there is no room | 0 | hash-to-scalar-25519 707/2000, hash-to-scalar-256 717/2000, hash-to-scalar-384 677/2000 |
| parts: the share of k left out | 1 | json-25519 61/4236, json-256 74/4260, json-384 73/4274 |

Eight of the fifteen pass all of Blood's own tests: only the comparison with
Rust sees them. `harness-shares/tools/broken.py` makes them.

## Constant time

**Read** (release, x86-64, `objdump`, `harness-shares/tools/ct_x86.py`), for
P-384 and Ed25519; P-256 is the same source and was only counted. No
division in this code (two in the JSON reader, on positions). No table is
read at a secret's value. The optimiser made no branch out of the range
check of a secret: `lt` and `point_eq` are functions of their own without a
branch. What branches: ids, thresholds, counts, lengths, buffer room and
runtime flags, and these answers:

- is a random draw below n (NIST; a refused draw is thrown away),
- is a point the identity, or on Ed25519 of small order,
- are the bytes of a share a scalar; does the share match its commitments,
- how many digits a byte of an Ed25519 scalar has (item 3 above).

**Watched** (`secrets taint` under valgrind, `tools/taint.py`, from the seal
harness): random bytes and dealt shares marked secret, 5 operations on 3
curves. Blood branches on a marked value in 20 places, all of them the
answers above or whether a commitment, which is public, is the identity
(`encode`); **no address** depends on one. Raw:
`results/taint-linux-x86_64.txt`.

**Not checked:** arm64; `std.crypto`'s hashes, other than by watching;
reading a key share's JSON, whose text the reader looks at character by
character, as Rust's does; that the watching can fail for THIS package (the
seal harness showed it for the same tool).

## What is left behind

`secrets residue` fills the stack with a pattern, runs one call and looks
for its secrets, for products of one with a public number, and for sums. Ten
sets of secrets. Whole copies, in the form each side holds them in, P-384 /
P-256 / Ed25519; Blood's built-in back end. The longest run, how many
different bytes are there, and clang are in
`results/residue-linux-x86_64.txt`; every row with a whole copy has all bytes.

| Call | Secret | Blood | Rust |
|---|---|---|---|
| `Scalar::random` | the scalar | 2 / 2 / 2 | 2 / 0 / 0 |
| `dkg_deal` | the constant | 0 / 0 / 1 | 1 / 1 / 1 |
| `dkg_deal` | the proof's nonce | 1 / 0 / 1 | 1 / 2 / 1 |
| `dkg_deal` | challenge x constant | 1 / 1 / 1 | 0 / 0 / 0 |
| `dkg_deal` | 3 x the other coefficient | 2 / 2 / 2 | 0 / 0 / 0 |
| `dkg_finalize` | the key share | 3 / 4 / 4 | 4 / 3 / 2 |
| `reshare_deal` | the old key share | 2 / 2 / 2 | 1 / 1 / 1 |
| `reshare_deal` | Lagrange x key share | 0 / 0 / 0 | 1 / 1 / 1 |
| `reshare_deal` | the coefficient | 0 / 0 / 0 | 0 / 0 / 1 |
| `reshare_deal` | 3 x the coefficient | 1 / 2 / 2 | 0 / 0 / 0 |
| `reshare_finalize` | the new key share | 3 / 3 / 2 | 4 / 3 / 4 |
| key share from and to JSON | the key share | 2 / 2 / 2 | 2 / 2 / 2 |
So the wipes in this port do NOT clear every copy. The cause is the one
`seal.md` found: a value returned or moved by value stays in the slot it was
returned in, and the wipe clears another. This holds for the new `Scalar`
of `blood/p256` and `blood/p384` too, which is a value passed by value. Not
found whole on the stack: a dealt share. **The products count too:** the
challenge is public, so challenge x constant gives the dealer's constant, and
3 x coefficient (the id of the last member asked for) gives the coefficient.
Blood leaves both, Rust only pieces of them, up to half or three quarters. Rust
leaves Lagrange x key share whole, Blood does not. The heap and the registers were not
searched; the coefficients' vector is wiped before it is freed (read in the
machine code). The harness's own wrappers run on the same stack.

## Speed against Rust

Intel Xeon 2.10 GHz (4 cores, a cloud machine, load 0.9 when it started),
release, Rust with LTO as Vulti's release profile. Two of three devices. Both
sides through the same byte-level wrappers, so reading and writing JSON is in
it. 20 sets of keys and random bytes, another one each call; median of 31
rounds, the sides in turn (`src/bin/bench.rs`). "Before" is the ratio of the
first version, timed with one fixed input.

| Operation | Rust µs | Blood µs | Before | Blood / Rust | with clang |
|---|---|---|---|---|---|
| P-384 dkg_deal | 2326.4 | 275.1 | 0.80 | **0.12** | 0.12 |
| P-384 dkg_finalize | 17707.2 | 1273.6 | 0.78 | **0.07** | 0.07 |
| P-384 reshare_deal | 1088.4 | 139.7 | 0.80 | **0.13** | 0.13 |
| P-384 reshare_finalize | 10743.8 | 732.6 | not timed | **0.07** | 0.08 |
| P-384 verification_share_at | 1058.5 | 562.8 | not timed | **0.53** | 0.54 |
| P-384 Dealings read, written | 17.3 | 7.2 | not timed | **0.42** | 0.40 |
| P-384 PublicShares read, written | 7.1 | 3.0 | not timed | **0.42** | 0.40 |
| P-384 KeyShare read, written | 8.0 | 3.2 | 0.50 | **0.40** | 0.40 |
| P-256 dkg_deal | 352.1 | 54.5 | 1.01 | **0.15** | 0.16 |
| P-256 dkg_finalize | 4592.4 | 359.6 | 0.96 | **0.08** | 0.08 |
| P-256 reshare_deal | 294.1 | 49.4 | 1.03 | **0.17** | 0.18 |
| P-256 reshare_finalize | 2813.5 | 207.1 | not timed | **0.07** | 0.07 |
| P-256 verification_share_at | 236.0 | 120.2 | not timed | **0.51** | 0.51 |
| P-256 Dealings read, written | 12.9 | 5.5 | not timed | **0.42** | 0.41 |
| P-256 PublicShares read, written | 5.9 | 2.4 | not timed | **0.40** | 0.39 |
| P-256 KeyShare read, written | 8.4 | 3.5 | 0.48 | **0.41** | 0.40 |
| Ed25519 dkg_deal | 156.5 | 100.3 | 2.69 | **0.64** | 0.57 |
| Ed25519 dkg_finalize | 1174.6 | 459.6 | 2.66 | **0.39** | 0.37 |
| Ed25519 reshare_deal | 235.1 | 171.7 | 2.50 | **0.73** | 0.70 |
| Ed25519 reshare_finalize | 1074.6 | 401.9 | not timed | **0.37** | 0.39 |
| Ed25519 verification_share_at | 338.6 | 205.2 | not timed | **0.61** | 0.60 |
| Ed25519 Dealings read, written | 412.2 | 331.7 | not timed | **0.80** | 0.80 |
| Ed25519 PublicShares read, written | 182.9 | 148.3 | not timed | **0.81** | 0.81 |
| Ed25519 KeyShare read, written | 183.2 | 147.4 | 2.43 | **0.80** | 0.81 |

**Every public operation of sharing.rs is under Rust's time, on both of
Blood's back ends.** The gain on the points is the tables of the base points
and the short multiplication by a device id, where the core multiplies by a
whole scalar: another algorithm, the same points.

**Inside, some small functions of group.rs are over 1.00.** Timed in a loop in
each language, 4,096 different inputs, without the wrappers (`loops.sh`; its
exports are in a library of their own), nanoseconds Blood / Rust = ratio,
built-in back end:

| Function | P-384 | P-256 | Ed25519 |
|---|---|---|---|
| random_scalar | 92.9 / 76.1 = 1.22 | 35.0 / 11.0 = 3.18 | 61.9 / 98.4 = 0.63 |
| scalar from bytes | 94.5 / 77.2 = 1.22 | 33.3 / 11.7 = 2.85 | 24.3 / 77.5 = 0.31 |
| hash_to_scalar | 452.5 / 443.6 = 1.02 | 195.6 / 205.9 = 0.95 | 564.2 / 581.9 = 0.97 |
| lagrange_at_zero | 2861.1 / 5643.0 = 0.51 | 2473.2 / 4107.7 = 0.60 | 7150.4 / 12731.5 = 0.56 |
| point decode, encode | 13746.6 / 22434.2 = 0.61 | 6159.3 / 9642.7 = 0.64 | 36188.4 / 46103.5 = 0.78 |
| k G, encode | 51882.7 / 411743.5 = 0.13 | 22116.2 / 143549.7 = 0.15 | 29702.7 / 49949.7 = 0.59 |
| check_ids | 3.1 / 2.6 = 1.19 | 3.5 / 2.6 = 1.35 | 3.4 / 2.1 = 1.63 |

They are private to the core's crate and none shows in an operation above.
- **P-256: reading a scalar, and so drawing one, takes about 3 times Rust's
  time** (some 25 ns more): `Scalar.from_bytes` of blood/p256 gets the number
  returned by `scalar_of` out of `scalar_into`, a call that is kept out of
  line on purpose, to leave no copy of a key. For blood/p256's owner.
- P-384's rows do the same at a fifth over; `Scalar.from_bytes` of both
  could write in place (`after-freeze.md`). `check_ids` is 3 ns, a call.

Size was not measured.

## Which library

Every result of the present code is of `libvsh_shares.a`, `--emit staticlib`. SHA-256,
first 16 digits: Blood's built-in LLVM `c88db44657f56d1a`, `BLOOD_RELEASE_CC=clang`
`b7987be204b9f288`. Two different files, and each came out the same when built again.
The differential and the broken copies ran on the built-in one only; speed,
residue and the watching on both.

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/shares && blood test && blood test --release)
harness-shares/build-blood.sh
harness-shares/run-full.sh <folder> [seed] [percent]     # about 30 minutes on 4 cores
cd harness-shares && export CARGO_TARGET_DIR=$PWD/../target/m-shares
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/bench
./loops.sh <folder>                                      # the small functions
$CARGO_TARGET_DIR/release/secrets residue
python3 -I tools/taint.py $CARGO_TARGET_DIR/release/secrets blood
```

Run cargo from inside `harness-shares`: `.cargo/config.toml` there feeds
`OsRng`. One case alone: `VSH_SEED=<seed> VSH_FIRST=<case> VSH_CASES=1 cargo
test --offline --release --test sharing <test>`.
