# seal.rs and pq_share.rs in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships.

## State (2026-12-25, Linux x86-64 cloud machine)

**At or below Rust's time in every operation, measured inside the libraries** (0.30 to 0.75; `Scalar::random` 0.75 since the scalar is held plain, "A plain Scalar" below). Through the C exports four rows of the smallest operations are over 1.00 by the cost of the call alone (80 to 280 ns), which a caller inside Blood does not pay.

The port matches the Rust modules on every case tried, the harness is shown to fail on broken ports, and the x86-64 code has been read. The one bad finding is about wipes: **several of them do not wipe the copy that holds the secret.** Not production ready; no cryptographer has reviewed it.

Done, all rerun in this session on Linux x86-64:

| | result |
|---|---|
| Differential against vulti-core `3f6bfc1` | two seeds, 575,000 cases each, 2,201,576 and 2,200,575 comparisons, **0 mismatches** |
| The core's fixtures | 4 of 4 tests |
| Blood's own tests | 14 of 14, dev and `--release` (16 of 16 with the two tests the sshroot session added for `seal_kept`/`open_kept`) |
| Broken copies | 15 built, **15 caught**; the unbroken control passes |
| Branches on secrets, x86-64 | **none but accept-or-refuse decisions** (6 places) and 2 on the form byte of a point; no address made from a secret; no division |
| Leaky copies, to test that check | 3 built, 3 caught |
| Wipes, x86-64 | the cipher key, HKDF input, plain-limb scalar and table are wiped; **the returned copies of scalars and of the shared point are not** |
| Speed (shared cloud machine) | see SLOW above and "Speed against Rust" |

Open:

- The wipes (see "Wipes" below): the source would need another shape, or the compiler `vulti/scrub`.
- Constant time on arm64: still nobody has read that code for this package.
- Added binary size: not measured.
- `seal_kept` and `open_kept` (`kept*.blood`, `tests/kept.rs`) are the sshroot session's and are not covered by this report.

For the owner:

1. **Wipes miss their target.** Decided (`reports/decisions.md`, 11): wait for the compiler fork's `vulti/scrub`; the port is not reshaped. What is left on the stack until then is listed under "Wipes on x86-64". It probably concerns every port that wipes a returned array, blood/p256 included; only this package was looked at. The Rust core leaves copies too, though not the same ones.
2. A sealed blob has more than one encoding (first byte 05), and `open_with_x` tells the parity of the shared point's y by its timing. Both are Rust's behaviour, kept, and described under "Found on the way".

## Final run (2026-12-25, frozen primitives)

The last run before the freeze (decision 15). seal's copies of blood/p256
(`p256_mont`, `p256_params`, `p256_point`) and blood/xchacha did not change
with p256's last commit (6648ead touched its signing, which seal does not
copy): the static archives are byte for byte those of the plain-Scalar run,
built-in `84b2676afbf0d019c0848927e4e7a4a23bfd617ea4ccc8d2cb8ccd79ef6ee2e7`, clang `43a01705062a9456b614335565bc6c8a2a814061fcd60543c7cb03e9996f127b`. `sync-copies.sh --check` passes.

- Blood tests 16 of 16; differential 2,201,576 and 2,200,575 comparisons,
  **0 mismatches**; vectors 4 of 4; `kept` 2 of 2.
- Broken copies 15 of 15 caught, control passes; leaky copies caught.
- Taint 8 places, no address; residue the same as in the run before.
- Speed as before: every operation at or below Rust's time inside the
  libraries (0.31 to 0.79); through the harness's exports `Scalar::random`,
  `deal` and `sum` above 1.00 by the cost of the seam (see "A plain Scalar").
- **Scrub (the fork session's, not built here):** with the fork's `@scrub`
  marks, `k_me` stayed once on the stack after `reshare_part` until
  `vs_reshare_part` and `reshare_part` were marked too; marked, nothing was
  left. `random_scalar` must keep its mark: without it a whole polynomial
  coefficient stays after `deal` and `reshare_part`. The list is
  `harness-passkey/scrub/mark_seal.py` (the passkey session's); stock
  0.0.22 does not know `@scrub`, so the port itself carries no marks.
  **Done.**

## A plain Scalar (2026-12-25)

`Scalar::random` was 3.0 to 3.5 times Rust's time: every drawn scalar
was turned into Montgomery form, a multiplication mod n. Now `Scalar`
holds the number itself, as blood/p256's scalar type does since 205e282
(seal and cosign were the last two with a Montgomery `Scalar` of their
own). `from_bytes`, `to_bytes`, `limbs` and `random_scalar` convert
nothing. In pq_share.blood the ids and Lagrange coefficients stay in
Montgomery form, and a Montgomery number times a plain one (`mmul`) is
plain, sums are the same in either form: so polynomial coefficients are
stored plain, Horner at a Montgomery id gives a plain share, the weighted
`λ · k_me` and the interpolated `k` come out plain, and no conversion is
added anywhere. The same random bytes are asked for, 32 at a time, in the
same order, with the same rule (refused if not below n); every output byte
is the same.

Reruns (built-in back end; libvs_seal.a, `--emit staticlib`, sha256
`84b2676a…`; clang `43a01705…`):

- Blood tests 16 of 16, dev and `--release`.
- Differential 2,201,576 and 2,200,575 comparisons, **0 mismatches**, the
  counts of before; vectors 4 of 4; `kept` 2 of 2.
- Broken copies 15 of 15 caught (among them "random scalar reduced, not
  rejected"); the control passes.
- Leaky copies: the control 4 places; `index` 5, `skip` 5, `reduce` 37,
  each caught; `lt_inlined` 4, as before.
- Taint: 8 places, 0 addresses, as before.
- Residue (three ways): fewer whole copies than with the Montgomery
  scalar: after `Scalar::random` 1 (was 2), after `sum` and `interpolate`
  none (was 1 each); `deal` and `reshare_part` 1, as before, now plain.
- Speed, inputs changing every call, Rust with LTO; Blood time / Rust
  time, fastest and median; built-in back end, clang within 0.06:

| operation | inside the libraries | through the exports |
|---|---|---|
| Scalar::random | **0.75, 0.73** (7.9 ns against 10.5; was 3.48) | 7.9 (90 ns against 10: the call) |
| deal, 2 of 3 | 0.74, 0.74 | 1.75 (650 ns against 370) |
| deal, 3 of 5 | 0.75, 0.74 | 1.23 (980 ns against 800) |
| reshare_part, 2 of 3 to 2 of 4 | 0.58, 0.58 | 0.67 |
| interpolate, 2 shares | 0.34, 0.34 | 0.40 |
| sum, 2 parts | 0.31, 0.31 | 10.2 (310 ns against 30) |
| seal / open_with_secret / open_with_x / ephemeral_of | | 0.49–0.50 / 0.50–0.51 / 0.61–0.67 / 0.64 |

**Over 1.00, and why:** only the four export rows above, and inside the
libraries each of them is under. What they pay is the C call of the
harness (the bytes read and written, the scalars checked again), 80 ns for
`Scalar::random`, about 280 ns for `deal` 2 of 3 and `sum`, 180 ns for
`deal` 3 of 5, on calls Rust makes inside one crate.

**Where the 280 ns of `sum` go** (callgrind, 10,000 calls of the export
with 2 parts, the built-in back end's static library; instructions per
call): about 2,100 in all. 1,600 of them are the seam's own: `vs_sum`
holds a fixed array of 255 scalars (8,160 bytes), zeroes it, copies it and
wipes all 255 entries on every call (`vs_sum` itself and `memcpy`), for
the room of the largest input the harness may send. The work proper,
`Scalar.from_bytes` with `lt` and the sum, is about 150. The export's
entry and exit (`__blood_export_enter`, `__blood_export_leave`, the trap
guard's `setjmp`) are about 100: that much, perhaps 15 to 20 ns, a C caller
of the static library would pay too. The rest (about 130) is `malloc` and
`free` of the Rust wrapper's output buffer. So the row measures the
harness's seam, not seal: a Blood caller pays none of it (0.31 of Rust's
time inside the libraries), a C caller the entry and exit only. Not
brought down: the seam is the harness's, and the other export rows
(`deal`, `Scalar::random`) are built the same way.

## Resync to the faster P-256 (2026-12-25, blood/p256 205e282)

**What changed.** The copies `p256_mont`, `p256_params`, `p256_point`
(blood/p256 at 205e282, reviewed in `p256-speed-review.md`) and
`xchacha.blood` (blood/xchacha as on main); `sync-copies.sh --check`
passes. Nothing in seal's own files. seal still multiplies G with the
generic `mul` (`times(generator(), k)`); the table of G is not used here.

- Blood tests 16 of 16, dev and `--release`.
- Differential: 575,000 cases each seed, 2,201,576 and 2,200,575
  comparisons, **0 mismatches**, the counts of before; vectors 4 of 4;
  `kept` 2 of 2.
- Broken copies 15 of 15 caught; the control passes. `carry` was mended in
  `tools/broken.py`: it broke the generic `mmul`, which the new P-256 no
  longer uses for p; it now drops the carry of the product mod p.
- Taint: 8 places, 0 addresses, as before.
- Leaky copies, mended for the new `mul` (eight entries read by masks):
  the control 4 places; `index` 5 (1 an address), `skip` 5, `reduce` 37,
  each caught; `lt_inlined` 4, as before: no leak on x86-64 with this
  compiler.
- Residue, now counted three ways (`secrets residue`; whole copies /
  words; longest run, different bytes in runs of 8 or more), the shared
  point of the ECDH (the agreed x and its y) among the secrets: no row has
  more whole copies than before; the shared y one fewer after `seal`.
  **The agreed x is left whole once on the Blood side after every seal and
  open** (32 of 32 bytes), where Rust leaves no whole copy after `seal`
  (runs giving 24 of 32) and none after `open_with_x` (28 of 32): the
  cosign session's finding (cosign.md, 2e8ead3), a value returned by
  value, decision 11.
- Speed, inputs that change every call (64 sets), Rust with `lto = true`
  as vultisig/vulti's workspace release profile; Blood time / Rust time,
  fastest and median, built-in back end; clang within 0.05 but where said:

| operation | through the exports | inside the libraries |
|---|---|---|
| seal, 32 B / 1 KiB / 64 KiB | 0.50, 0.44 / 0.50, 0.45 / 0.50, 0.48 | |
| open_with_secret | 0.50, 0.45 / 0.50, 0.59 / 0.51, 0.51 | |
| open_with_x | 0.61, 0.52 / 0.61, 0.60 / 0.66, 0.65 | |
| ephemeral_of | 0.64, 0.65 | |
| Scalar::random | 12.1, 12.4 (an export call of 150 ns against Rust's 10) | **3.48, 3.18** (clang 3.07, 3.04) |
| deal, 2 of 3 / 3 of 5 | 2.03 / 1.45 (the export) | 0.78 / 0.78 |
| reshare_part, 2 of 3 to 2 of 4 | 0.71 | 0.53 (was 3.20) |
| interpolate, 2 shares | 0.39 | 0.30 (was 1.80) |
| sum, 2 parts | 8.5 (the export) | 0.22 |

`Scalar::random` stays over: 50 ns against 14. The cause is the one given
before: a drawn scalar is checked below n and turned into Montgomery form
(a multiplication), where the crate keeps scalars in plain form for this
check. A plain representation of the scalar type would reach Rust's time;
that is a change of representation, left to the owner.

## Broken copies: the harness can fail

`harness-seal/tools/broken.py` copies the package out of the repo, makes one change, builds it, and runs 2% of the differential cases (11,500), the fixtures and Blood's own tests. Raw: `harness-seal/results/broken-linux-x86_64.txt`. A case can count a mismatch without a comparison (the number of random bytes taken), so mismatches may exceed comparisons.

| copy | what is broken | mismatches | differential tests failed, of 10 | fixtures failed, of 4 | Blood's tests failed, of 16 |
|---|---|---|---|---|---|
| `intact` | nothing (control) | 0 | 0 | 0 | 0 |
| `info` | the HKDF info is "vulti/seal/v2" | 7,339 | 3 | 3 | 2 |
| `reduce` | a random scalar not below n is reduced, not rejected | 2,357 | 6 | 0 | 1 |
| `deal_order` | deal writes the shares in the members' order, not by id | 921 | 2 | 1 | 1 |
| `x_sign` | open_with_x tries the even point only | 1,067 | 3 | 2 | 3 |
| `short_body` | a body shorter than a tag is Malformed, not Decrypt | 108 | 1 | 0 | 1 |
| `kdf_order` | recipient and ephemeral change places in the HKDF input | 7,339 | 3 | 3 | 2 |
| `nonce` | the nonce ends in 1 in seal and in open | 7,339 | 3 | 3 | 2 |
| `no_aad` | open does not look at the aad (seal does) | 4,830 | 3 | 2 | 5 |
| `compact` | ephemeral_of refuses the compact form (05), which Rust reads | 311 | 1 | 1 | 0 |
| `ask_early` | the device is asked before the blob is looked at | 778 | 1 | 1 | 0 |
| `lagrange` | the Lagrange denominator has the wrong sign | 1,775 | 5 | 0 | 1 |
| `one_inversion` | interpolate's one inversion is not taken apart rightly | 1,709 | 3 | 0 | 2 |
| `dup_ids` | an id given twice is not refused | 183 | 4 | 0 | 1 |
| `threshold` | deal takes a threshold above the number of members | 894 | 2 | 1 | 1 |
| `carry` | the carried bit is forgotten at the end of mmul | 18,394 | 10 | 4 | 10 |

Two copies pass all of Blood's own tests; only the comparison with Rust catches them.

## Constant time on x86-64

Two methods, on the release library.

**Reading the code.** `harness-seal/tools/ct-objdump.py` is `ct.py` for objdump: the same three counts (conditional branches, divisions, loads and stores with an index register) in the same functions. Raw: `harness-seal/results/ct-linux-x86_64.txt`. There is no division. These functions were read, and each conditional branch in them traced to what it tests:

| function | instructions | branches | on what |
|---|---|---|---|
| `p256.add`, `p256.double`, `p256.lt`, `p256.curve_rhs` | 1,077 / 772 / 23 / 155 | 0 | |
| `p256.mmul` | 132 | 1 | limb counter |
| `p256.mpow` | 149 | 8 | bit counters, and bits of the exponent, which is a public constant |
| `times` (with `mul` and `to_affine` inlined) | 490 | 4 | three loop counters; whether the product is the identity |
| `random_scalar` | 131 | 6 | random bytes left; **below n or thrown away**; runtime flags |
| `Scalar.from_bytes` | 84 | 4 | length; **below n or refused**; runtime flags |
| `PublicKey.put`, `cipher` | 59 / 98 | 1 / 1 | length; runtime flag |
| `PublicKey.from_bytes` | 242 | 12 | length, form byte, **x below p, on the curve** |
| `eval`, `Poly.new`, `deal` | 125 / 89 / 259 | 6 / 7 / 36 | counters, bounds, ids, threshold, whether a draw failed |
| `lagrange_at_zero`, `lagrange_parts` | 79 / 119 | 9 / 3 | ids and counts (public), and whether the denominator made of ids is zero |
| `seal` | 244 | 8 | room; whether each step failed; runtime flags |
| `open_with_shared`, `open_with_x`, `open_with_device` | 138 / 167 / 181 | 8 / 9 / 7 | lengths; whether each step failed; runtime flags |
| the bodies of the `vs_*` exports (not `vs_public` and `vs_ephemeral`, which have no secret) | | | lengths, counters, whether a step failed, the state cell of the harness's generator |

The table of sixteen multiples is read in full with masks (`times`, one loop of 16). The indexed loads and stores are by loop counter.

**Watching it run.** `harness-seal/src/bin/secrets.rs` marks the secret inputs as undefined for valgrind's memcheck, which then reports every branch on, and every address made from, anything computed from them, `std.crypto` included. 12 operations, the ones with a cipher at plaintext lengths 0, 32, 200, 1,024 and 5,000: 32 runs. In Blood it reports 8 places and no address (raw: `harness-seal/results/taint-linux-x86_64.txt`):

| place | what is tested | why it may be seen |
|---|---|---|
| `random_scalar` +0xad | the drawn bytes are below n | what is thrown away is never used; Rust does the same |
| `Scalar.from_bytes` +0x4c | the bytes are a scalar | they are refused otherwise |
| `times` +0xb25 | the product is the identity | only for the scalar zero |
| `PublicKey.from_bytes` +0x1f5, +0x29a | x is below p, and on the curve | true for every x a device gives |
| `std.crypto` `chacha20_poly1305_open_into` +0x124 | the tag is right, all 16 bytes at once | the answer; in `open_with_x` it is the parity bit |
| `PublicKey.from_bytes` +0x2c, +0x320 | the form byte (02, 03, 04 or 05) | only when the harness passes the shared point as bytes |

**That check can fail.** `harness-seal/tools/leaky.py` builds copies that give right answers (Blood's 14 tests pass) but leak. Raw: `harness-seal/results/leaky-linux-x86_64.txt`.

| copy | places reported for `seal` and `open_with_secret` |
|---|---|
| `intact` | 4 |
| `index`: the table is read at the scalar's digit | 6, four of them addresses in `times` |
| `skip`: no addition when the digit is zero | 5 |
| `reduce`: the last subtraction of the arithmetic is a branch | 44 |
| `lt_inlined`: `lt` as it was before blood/p256's fix | 4: **no leak on x86-64 with this compiler**. The branch that report found was in arm64 code |

**arm64.** blood/p256 was read on arm64 by its own session, and `reports/crypto/p256.md` gives the numbers (`mmul`, `add`, `double` and `lt` without a branch; `mul` 3 loop counters). They are that report's, were not rerun, and are for that package's own library. The arm64 code of blood/seal has not been read by anyone.

**Not checked:**

- Any machine code but this one build: Blood 0.0.22, `--release`, x86-64. The compiler picks some code by processor: under valgrind SHA-256 does not use the SHA instructions this processor has. That routine (`__blood_sha256_shani`) has one branch, the block counter, but was not run under the check.
- `std.crypto` was not read, only run under memcheck, at five plaintext lengths and one aad length.
- One set of inputs per operation and length: code that only runs for other inputs was read, not watched.
- `vs_poly` was read, not watched. The C wrappers around the exports were sampled (`vs_open_secret` in full, the branches of `vs_seal`): they test pointers, lengths and runtime state.
- Timing was not measured, nor anything below the instruction level (speculation, power, `mulx` on other processors).
- What memcheck says of the Rust side is in the raw file and was not analysed.

## Wipes on x86-64

**Several wipes write their zeros to a stack slot that never held the secret.** When a function returns an array or struct by value, the compiler leaves the value in the slot it was returned in and uses it from there; `volatile_zero` of the variable then clears a separate copy. In `seal`, for example, `r.wipe()` clears a slot nothing reads, while the scalar stays where `random_scalar` put it. Wipes of a variable that was filled through a `mut` argument, or loaded in place, do hit it.

From the machine code:

| wiped where it lies | not wiped where it lies |
|---|---|
| the cipher key, the HKDF input, the HKDF prk | `r` in `seal`, and the scalars the exports read (`s`, `ks`), in Montgomery form |
| the scalar as plain limbs (`k` in `seal`, `open_with_secret`) | `shared` in `seal`, `open_with_x`, `open_with_secret` |
| the table of multiples, the picked entry, the product in `times` | `x` and `y` in `PublicKey.put` |
| the drawn bytes and their limbs in `random_scalar` | `s` in `Poly.new`; `x` in `Scalar.to_bytes` |
| the coefficient in `eval`; the heap buffer of `Poly` before it is freed | the returned value inside `random_scalar`, `Scalar.from_bytes` |
| the 33 bytes in `open_with_x`, the device's x in `open_with_device` | the running point and the affine result inside `times` |
| all of `out` on a failed open | |

**Checked by looking at the stack.** `secrets residue` fills 256 KB of stack with a pattern, runs one operation, and searches it for the secrets. Whole 32-byte copies / 8-byte words found (controls: a scalar left there is found, a wiped one is not). Raw: `harness-seal/results/residue-linux-x86_64.txt`.

| operation | secret | Blood: whole copies / words | Rust: whole copies / words |
|---|---|---|---|
| seal | ephemeral scalar, limbs | 0 / 0 | 0 / 2 |
| seal | ephemeral scalar, Montgomery | 0 / 2 | 0 / 0 |
| seal | shared x, Montgomery | 1 / 5 | 1 / 5 |
| seal | shared y, Montgomery | 2 / 8 | 2 / 8 |
| seal | cipher key | 0 / 0 | 1 / 4 |
| open_secret | private scalar, limbs | 0 / 0 | 1 / 4 |
| open_secret | private scalar, Montgomery | 1 / 4 | 0 / 0 |
| open_secret | shared x, Montgomery | 1 / 5 | 2 / 8 |
| open_secret | shared y, Montgomery | 1 / 4 | 2 / 9 |
| open_secret | cipher key | 0 / 0 | 1 / 8 |
| open_x | shared x, Montgomery | 1 / 4 | 0 / 6 |
| open_x | shared y, Montgomery | 1 / 4 | 0 / 0 |
| open_x | cipher key | 0 / 0 | 1 / 8 |
| open_shared | shared x, Montgomery | 1 / 4 | 0 / 5 |
| open_shared | shared y, Montgomery | 1 / 4 | 2 / 8 |
| open_shared | cipher key | 0 / 0 | 1 / 8 |
| open_device | shared x, bytes | 0 / 0 | 1 / 4 |
| open_device | shared x, Montgomery | 1 / 4 | 2 / 8 |
| open_device | shared y, Montgomery | 1 / 4 | 1 / 5 |
| open_device | cipher key | 0 / 0 | 1 / 8 |
| public_of_secret | private scalar, limbs | 0 / 0 | 1 / 4 |
| public_of_secret | private scalar, Montgomery | 1 / 4 | 0 / 0 |
| random_scalar | drawn scalar, bytes | 0 / 0 | 0 / 1 |
| random_scalar | drawn scalar, limbs | 1 / 4 | 0 / 1 |
| random_scalar | drawn scalar, Montgomery | 1 / 4 | 0 / 0 |
| deal | k, limbs | 0 / 0 | 1 / 8 |
| deal | k, Montgomery | 1 / 4 | 0 / 0 |
| reshare_part | k_me, limbs | 0 / 0 | 0 / 5 |
| reshare_part | k_me, Montgomery | 1 / 4 | 0 / 0 |
| sum | a part, limbs | 0 / 0 | 1 / 7 |
| sum | the sum, bytes | 0 / 0 | 0 / 2 |
| sum | the sum, limbs | 1 / 4 | 1 / 4 |
| interpolate | k, bytes | 0 / 0 | 0 / 4 |
| interpolate | k, limbs | 1 / 4 | 1 / 5 |
| interpolate | k, Montgomery | 0 / 3 | 0 / 0 |

- Blood's cipher key is never found; Rust's is, in every seal and open.
- `seal_rejected` (a first draw thrown away) gives the same as `seal`; it is in the raw file.
- What is found depends on what later calls happen to overwrite, so 0 does not mean wiped. The Poly coefficient is an example: its wipe misses, and it is not found.
- The harness's wrappers run on the same stack. Rust's take the scalar by value, so some of its scalar copies may be theirs, not vulti-core's; for Blood the exports are included.
- Not checked: registers, the heap, the Blood runtime's own memory, and what a trap leaves (Blood runs no `defer` on a trap).

Nothing was changed in the port for this: a source that happens to compile well is no guarantee on the next build.

## Speed against Rust

Shared cloud machine (Xeon, 4 virtual cores), load 3.97 at the start, release, Rust with LTO, 41 batches of each side in turns, three runs. Times are the median of the first run; ratios are the range over the runs, fastest and median. Raw: `harness-seal/results/bench-linux-x86_64.txt`.

| operation | Rust | Blood | Blood / Rust now | before |
|---|---|---|---|---|
| seal, 32 bytes | 305.11 µs | 292.06 µs | 0.95 to 0.96 | |
| open_with_secret, 32 bytes | 313.84 µs | 301.53 µs | 0.96 to 0.96 | |
| open_with_x, 32 bytes | 52.50 µs | 53.11 µs | 1.01 to 1.02 | |
| seal, 1024 bytes | 305.54 µs | 292.41 µs | 0.95 to 0.96 | |
| open_with_secret, 1024 bytes | 314.13 µs | 302.13 µs | 0.96 (one median of three at 1.08) | |
| open_with_x, 1024 bytes | 45.35 µs | 45.47 µs | 1.00 to 1.02 | |
| seal, 65536 bytes | 324.33 µs | 287.35 µs | 0.87 to 0.89 | |
| open_with_secret, 65536 bytes | 331.79 µs | 296.95 µs | 0.89 to 0.90 | |
| open_with_x, 65536 bytes | 131.16 µs | 116.51 µs | 0.89 to 0.89 | |
| ephemeral_of | 9.68 µs | 10.39 µs | 1.07 to 1.10 | |
| Scalar::random | 11.4 ns | 32.3 ns | 2.73 to 2.83 | 2.69 |
| deal, 2 of 3 | 392.9 ns | 328.2 ns | 0.82 to 0.84 | 1.51 to 1.59 |
| deal, 3 of 5 | 874.6 ns | 717.9 ns | 0.81 to 0.82 | 1.31 to 1.43 |
| reshare_part, 2 of 3 to 2 of 4 | 4548.5 ns | 14623.3 ns | 3.20 to 3.27 | 3.32 to 3.37 |
| interpolate, 2 shares | 8022.9 ns | 14616.2 ns | 1.80 to 1.84 | 3.54 to 3.57 |
| sum, 2 parts | 38.0 ns | 8.4 ns | 0.21 to 0.22 | 0.30 to 0.32 |

The rows from `Scalar::random` down are timed inside each library, 200 at a time (`vs_repeat` in the seam). The earlier numbers for them (up to 12 times) were mostly the harness's exports, which make a shared cell or clear room for 255 scalars at every call.

**A correction.** The first report gave sealing and opening as 0.73 to 0.88 of Rust's time. That does not hold: the same source and bench, built and run again later the same day, gave 0.92 to 0.94 for small messages and 1.02 to 1.03 for `open_with_x`, because the Rust side ran much faster than in the first runs. Why was not found; the machine is shared.

What was done, in `pq_share.blood` alone; same bytes, same random bytes, same refusals:

- `deal` looked at all 255 possible ids for every deal. It now picks the next id out of the members.
- `interpolate` inverted one denominator per share, as Rust does. It now inverts their product once (Montgomery's trick). The denominators are made of ids, which are public. It is inlined, because otherwise it left one more whole copy of `k` on the stack.

What is still over 1.00, and why:

- `interpolate` and `reshare_part`: one inversion mod n is left in each, which is nearly all of their time. It is `minv` of `blood/p256` (square and multiply, about 14 µs; a whole reshare in Rust takes 4.5). This is for the session that owns `blood/p256`.
- `open_with_x` and `ephemeral_of`: a square root and `mmul`, both `blood/p256`'s.
- `Scalar::random`: 20 ns more. Blood holds a scalar in Montgomery form, which costs one `mmul` per draw; the rest is the range check, which must stay a call of its own (`lt`), and the wipes.

After the last change everything was run again: both seeds, the fixtures, all broken copies, the taint check, the stack check, and the machine code of `deal`, `interpolate` and `lagrange_parts` was read. Their branches are on ids, counts and bounds.

## Rerun on Linux

```
harness-seal/build-blood.sh
cd harness-seal && export CARGO_TARGET_DIR=../target/m-seal
cargo test --offline --release --no-run                                  # names the two test binaries
python3 tools/split.py <differential binary> <vectors binary>            # all cases, 4 at a time: under 3 minutes
python3 tools/broken.py <scratch dir>
cargo build --offline --release --bins
$CARGO_TARGET_DIR/release/secrets residue
python3 tools/taint.py $CARGO_TARGET_DIR/release/secrets                 # needs valgrind
CARGO_TARGET_DIR=<another dir, absolute> python3 tools/leaky.py <scratch dir>
$CARGO_TARGET_DIR/release/bench
objdump -dr --no-show-raw-insn -M intel $CARGO_TARGET_DIR/blood/libvs_seal.a > dis.txt && python3 tools/ct-objdump.py dis.txt
```

## The previous session (arm64 macOS)

What the session that wrote the port did and reported there. Its numbers are its own; what it left open is done or listed above.

### Finished and tested

- **The port**: `blood/seal/` holds `seal.rs` (all five public functions), `pq_share.rs` (all public functions and `Poly`), the part of `rng.rs` they use (`Scalar::random`: 32 bytes at a time, rejection, never reduction, zero accepted), and share.rs's `open_with_key` as `open_with_device`. No new primitive was written.
- **Blood tests**: 14 tests pass, in the dev build and in `--release` (`ok listed=0 picked=14 executed=14 passed=14 failed=0`). They include pq_share.rs's own unit test, the pinned seal of `hash_pins.rs` reproduced byte for byte, and `known_answers.json` `sealed1` opened three ways.
- **Differential against the real vulti-core modules**: 10 tests, 0 mismatches, one full run (406 s). The raw output is `harness-seal/results/differential-full.txt`.

| test | cases | comparisons | mismatches |
|---|---|---|---|
| seal_open_round_trips | 100,000 | 1,070,822 | 0 |
| mutated_blobs | 100,000 | 518,495 | 0 |
| opening_with_the_device | 20,000 | 66,668 | 0 |
| random_scalars | 50,000 | 50,000 | 0 |
| pq_deal | 50,000 | 139,151 | 0 |
| pq_reshare_part | 50,000 | 50,000 | 0 |
| pq_poly (half `new`, half `reshare`, with `share_for` and `constant`) | 100,000 | 142,654 | 0 |
| pq_sum | 50,000 | 50,000 | 0 |
| pq_interpolate | 50,000 | 50,000 | 0 |
| pq_reshare_across | 5,000 | 63,786 | 0 |

  - Round trips: both sides seal from the same random bytes and give the same blob (96,758 sealed, 1,590 refused for the scalar zero, 1,652 for a generator that ran dry; 39,379 thrown-away blocks were in the streams). Each side then opens the other's blob by secret, by x or by shared point.
  - Mutated blobs: 22 kinds of change (every field, cuts, extensions, wrong recipient, wrong aad, wrong or negated shared point, bad keys). Each is run through `ephemeral_of` and all three openers on both sides, and must give the same bytes or the same error.
  - Device: the key belongs to the host and both sides ask it through the same callback. Both asked it equally often, and never for a blob that is cut before the ephemeral point.
- **Fixtures** (`tests/vectors.rs`, 4 tests pass):
  - `known_answers.json` `sealed1` is opened by Blood.
  - The `hash_pins.rs` seal pin is reproduced.
  - `vectors/share.tsv`: 92 seal lines reproduced from their seeds, 107 open lines opened or refused alike.
  - `vectors/device.tsv`: 47 seal lines and 96 open lines likewise.

## What was written

| file | lines | what |
|---|---|---|
| blood/seal/rng.blood | 112 | `Error`, the services `Vc` (random bytes) and `Device` (the hardware key), `Scalar`, `random_scalar` |
| blood/seal/seal.blood | 211 | `PublicKey`, `seal`, `ephemeral_of`, `open_with_shared`, `open_with_x`, `open_with_secret`, `open_with_device` |
| blood/seal/pq_share.blood | 203 | `deal`, `reshare_part`, `Poly` (linear), `sum`, `interpolate`, and group.rs's three helpers |
| blood/seal/seam.blood | 314 | C exports `vs_*` for the harness |
| blood/seal/seal_tests.blood | 434 | 14 tests and their test-only layers |
| blood/seal/p256_mont.blood, p256_params.blood, p256_point.blood | 595 | copies of blood/p256 at commit 3cac255, namespace `seal.p256` |
| blood/seal/xchacha.blood | 162 | copy of blood/xchacha at commit 6117630, namespace `seal.xchacha` (only `hkdf32` is used) |
| harness-seal/src/lib.rs | 583 | both sides of every operation, and the host's device keys |
| harness-seal/tests/differential.rs | 857 | the 10 differential tests |
| harness-seal/tests/vectors.rs | 156 | the fixtures |
| harness-seal/src/bin/bench.rs | 68 | the speed table |
| harness-seal/src/bin/secrets.rs | 328 | the taint and stack checks |
| harness-seal/tools/ | | `split.py`, `broken.py`, `leaky.py`, `taint.py`, `ct-objdump.py`; `ct.py` (otool) has never been run |

Other changes:

- The copies are made by `harness-seal/sync-copies.sh`, which only changes the namespace line.
- `"harness-seal"` was added to `exclude` in the root `Cargo.toml`, the one edit to an existing file.
- `blood/seal/.gitignore` ignores `.blood/`.

## How it differs from the task as given, and from Rust

- **The cipher is ChaCha20-Poly1305 (RFC 8439) with a 12-byte zero nonce, not XChaCha.** That is what seal.rs does. The port calls `std.crypto.chacha20_poly1305_*_into` directly, as blood/xchacha does underneath.
- **Random bytes are a service** (`seal.Vc`, the shape of blood/keys' `Vc`). The package has no source of its own. The exports take the bytes as an argument and report how many were taken, and that count is compared with Rust's.
- **The device key is a service** (`seal.Device`, the shape of crypto-seam's `VcEcdh`: 65-byte uncompressed peer in, 32-byte x out). In the exports it is the extern C function `vs_host_ecdh`, which the harness supplies. A software key exists only in `seal_tests.blood` and in the harness's host.
- **Three errors are Blood's only**:
  - `Room`: the caller's buffer is too small. It is checked before any random byte is asked for.
  - `NoRandom`: the generator failed. Rust's panics.
  - `BadScalar`: bytes that are not a scalar. In Rust such a `Scalar` cannot be built.
- **Extra wipes** (in the source; see "Wipes on x86-64" for which of them work). Blood zeroes `out` on a failed open, and also wipes the shared point and rejected random blocks, which Rust does not.
- **`deal` output.** It writes shares ascending by id (the `BTreeMap`'s order) into the caller's room.
- **Namespace.** pq_share lives in namespace `seal`, not `seal.pq_share`, because `priv` fields are private to a namespace and it needs `Scalar`'s limbs.
- **`Scalar` is `Copy`** with a `wipe`, as Rust's is, not linear. `Poly` is linear, and the compiler refused a `?` while one was held.

## Found on the way (same on both sides; for the owner)

- **A sealed blob's first byte can be changed and it still opens.** `ephemeral_of` reads the point with `PublicKey::from_sec1_bytes`, which also accepts the crate's compact form (tag 05), and the key is derived from the re-encoded point. In `mutated_blobs`, 2,306 of 4,546 blobs whose first byte was set to 05 opened to the right plaintext on both sides. Nothing is forged, but the blob has more than one encoding. Left as it is.
- **`open_with_x` leaks one bit by timing.** It tries the even point first, so the time tells the parity of the shared point's y. Same in Rust.

## Blood notes

- `try { ...; Option.None } catch { e => Option.Some(e) }` needs the binding's type written out (`type_argument` refusal).
- A layer cannot be handed state it shares with its caller except through `std.sync.Shared<Mutex<..>>`, which is linear and must be released by hand.
- `blood test` linked although the package declares an extern (`vs_host_ecdh`) that nothing defines.

## Fitness

Byte-exact against the Rust modules on everything tried, including the core's own fixtures, and without a branch on a secret in the one build that was read, beyond accept-or-refuse. Fit to stand in for the Rust modules inside the experiment, on Linux x86-64, where secrets left on the stack are acceptable. Not production ready: no cryptographer has reviewed it, several wipes do not work, and arm64 is unread.
