# passkey.rs in Blood (experiment, not shipped)

## State (2026-12-25, cloud session, Linux x86-64)

Reference: vulti-core's `passkey.rs` itself, `vultisig/vulti` at 3f6bfc16,
through its public functions. Blood 0.0.22. Nothing here ships and no
cryptographer has reviewed it.

**At or under Rust's time in all six operations** (0.02 to 0.91) with Blood's
built-in LLVM, after the resync with `blood/p256` 205e282 and `blood/sjson`
64951c1. Built with clang one is over: `folds`, 1.02.

**Done**
- The open mismatch (case 85670) was a fault of the PORT. Fixed.
- The whole differential suite at full counts, on two seeds: **0 mismatches
  in 2,862,409 comparisons**. Known answers 2 of 2. Blood tests 22 of 22.
- 14 broken copies, each caught. The first round had found a hole in the
  harness (below), now closed by a new test.
- Constant-time review of the x86-64 code, static and with valgrind; a wipe
  check that reads a process's memory after a call; speed and size.

- `register` works the public key out once (Rust three times, with the same
  answer). It had been taken back because of what it left on the stack; with
  the new p256 it leaves nothing there.

**Open**
- After `assert` the key, the nonce and two products that give the key are on
  the stack, whole ("Wipes"). They are left by the copied p256 code (which
  statement leaves each was not traced), out of this package's reach. What the fork's
  `@scrub` does about it: `passkey-scrub.md`.
- What was not checked is listed at the end of each section.

**For the owner**: four points, at the end of this report.

## Case 85670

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
what is accepted there is what `ignore_str` accepts. It was first a patch of
this package's copy and has since landed in `blood/sjson`, which also has
`Doc.parse_text` for Rust that reads with `from_str`. Not used here:
`passkey.rs` reads no JSON outside its tests, and the core reads stored
entries with `from_slice`, so `parse` is right in both places
(`passkey.parse`, `Entry.parse`).

Random damage met this once in 100,000 cases, so there is a new test,
`passed_over`: ill-formed texts and names in unknown and known members,
nested, in a passkey and in an entry. Against the library before the fix it
gave 74,531 mismatches in 400,000 comparisons; after it, 0.

## Differential runs

All counts full (`VPK_PERCENT` 100). Run again on
the final code, after the reader was resynced from `blood/sjson` and after the
last change for speed: the same numbers each time.

| Test | Cases | Comparisons, default seed | Comparisons, `VPK_SEED=20261225` | Mismatches |
|---|---|---|---|---|
| `creations` | 50,000 | 381,408 | 380,792 | 0 |
| `assertions` | 50,000 | 250,000 | 250,000 | 0 |
| `malformed` | 100,000 | 216,907 | 217,302 | 0 |
| `passed_over` (new) | 200,000 | 400,000 | 400,000 | 0 |
| `lists` | 20,000 | 60,000 | 60,000 | 0 |
| `ties` (new) | 20,000 | 40,000 | 40,000 | 0 |
| `texts` | 60,000 | 60,000 | 60,000 | 0 |
| `cbor` | 20,000 | 23,000 | 23,000 | 0 |
| Sum | | 1,431,315 | 1,431,094 | **0** |

`known`: the core's own fixture (JSON, COSE key, SPKI, signature) reproduced
by Blood, and `vectors_tests.blood` up to date: 2 of 2.

Not compared: Rust's `Debug` text of a `Passkey` (`passkey.show` is a
stand-in). There are no WebAuthn specification vectors in the crate sources.

## Broken copies

`harness-passkey/broken-copies.sh <empty folder>` (about 10 minutes) breaks
one place at a time, outside the repo, and runs the differential tests at 10
percent of the counts. Mismatches found:

| What is broken | Caught by |
|---|---|
| "backed up" flag not set | assertions 5,000 of 5,000; malformed 1,881 of 21,581; creations 4,777 of 33,662 |
| CBOR head of 2 bytes from 5 on | cbor 169 of 2,300; malformed 2,213 of 21,581; creations 9,554 of 33,662 |
| no rejection of a key that is 0 or not below n | creations 625 of 34,064 |
| short stored key put on the left | malformed 456 of 21,581; assertions 621 of 22,516 |
| rpId trimmed again after its dots | lists 1 of 6,000; texts 223 of 6,000; malformed 65 of 21,581; creations 26 of 38,257 |
| JSON reader as before the fix | passed over 7,452 of 40,000 |
| fold: the login on the rpId itself not first | ties 689 of 4,000 |
| fold: the oldest login not first | ties 518 of 4,000 |
| fold: lowest id not first | lists 1 of 6,000; ties 291 of 4,000 |
| identities not by user name | lists 119 of 6,000; ties 365 of 4,000; malformed 18 of 21,581 |
| identities: equal ones not in the order given | lists 3 of 6,000; ties 289 of 4,000 |
| `register`: the key looked at before the credential id | malformed 53 of 21,581 |
| the SPKI's last byte | malformed 2,213 of 21,581; creations 9,554 of 33,662 |
| `folds`: the search for a name does not go round | lists 967 of 6,000; ties 1,396 of 4,000; malformed 148 of 21,581 |

**The hole this found.** Before `ties` existed, the copy without "the oldest
login" passed all seven tests at 10 percent: random lists hardly ever offer
two logins for one passkey. `ties` makes lists of nothing else. The port was
right; the tests had not shown it. A trial of a different order in any other
rule not in this table is not shown to be caught.

## Constant time, x86-64

One build: the release static library of Blood 0.0.22 linked into the release
harness. Three looks, each repeatable (commands at the end):

1. `notes/ct_x86.py` on objdump's output: no division in passkey, its p256
   copy or the seam but two in the JSON reader's `Val.fields`, by the number
   of a type's members. Blood's allocator and runtime divide by sizes.
   Of p256, `mont_mul`, `fp_mul`, `fp_sqr`, `lt`, `psel`, `is_zero`,
   `add_affine`, `update_fg`, `to_affine` have no conditional jump; `minv`,
   `divsteps`, `mul_base`, `times_16`, `bytes_of`, `limbs_of` have only
   counted loops (as p256.md says of the source).
2. valgrind (memcheck) with the key marked as undefined memory, so that every
   conditional jump and every address made from it is reported (the ctgrind
   method). For `create` the 32 random bytes are marked. For a stored key it
   is marked once its JSON has been read (`notes/after_parse.py`), and the
   public key and the signature as public again when they are finished.
3. Instructions counted for several keys: done before the resync only, not
   repeated.

Everything valgrind reported, the same in both back ends but for one more jump
in `assert` with clang, which asks twice whether r or s is zero:

| Where | What depends on the key | Judgement |
|---|---|---|
| `create` (inlined `usable`), 2 jumps | candidate below n; candidate zero | the rejection loop, as in Rust: only a refused, unused candidate goes the other way |
| `public_point`, 3 jumps | key below n; key zero; the product the point at infinity | whether the stored key is a key at all; Rust refuses the same. The third never happens for a key |
| `assert`, 4 jumps | key below n; key zero; nonce candidate usable; r or s zero | RFC 6979's retry, as reports/crypto/p256.md says of the source |
| `entry.put_hex` (`create`, JSON), 2 loads | table read at each nibble of the key | **a table lookup on secret data**; Rust's `hex` does the same, see "for the owner" |

The comparison with n is the branch-free `lt` as a call and the jump is on
its answer; the optimiser did not bring back the limb-by-limb branch that
p256.md found on arm64.

**Reading the key's hex from JSON** is not constant time by address:
`std.enc.hex_nibble` reads a 256-entry table at each digit (`Val.is_hex`).
Other jumps in the reader depend on what kind of byte it sees (a quote, a
backslash, a hex digit or not). valgrind also reports many jumps on lengths
and positions there; they follow from marking the text whose end the reader
is looking for. They were not gone through one by one.

Not checked: arm64 (the session before read part of it); other CPUs' builds;
timing on hardware; the paths where a nonce or a signature is thrown away
(never met); `pick` and entries that carry a passkey under valgrind;
micro-architectural leaks. memcheck does not report conditional moves.

## Wipes

`secrets residue`: a child process makes one call, wipes the buffers it was
given and stops; the parent reads all its writable memory and counts the
places that hold 8 or more bytes of the key (as bytes, hex, limbs, Montgomery
form) or, for `assert`, of the nonce and its inverse. Five keys, the same
result for each. Controls: a child that calls nothing leaves nothing, one
that does not wipe its input is found every time.

Per form: places / longest run / different bytes found, of 32. All on the
stack, limbs unless said. "Before" is the code before the resync (d9b91d9).
Both back ends leave the same now.

| Call | Blood before | Blood now | Rust |
|---|---|---|---|
| `create` | key 1 / 16 / 16 | nothing | key 5 / 8 / 24 at most in one form |
| JSON read and written | nothing | nothing | nothing |
| COSE key | key 4 / 8 / 16 | nothing | nothing |
| `register` | key 1 / 8 / 8 | nothing | nothing |
| `assert`: key | 4 / 32 / **32** | Montgomery form 1 / 32 / **32** | nothing |
| `assert`: nonce | 1 / 8 / 8 | Montgomery form 1 / 32 / **32** | bytes 2 / 32 / **32**, limbs 2 / 19 / 19 |
| `assert`: r·d and z + r·d, Montgomery form | 1 / 32 / **32** each | the same | nothing |

- r and z are public, so either product gives the key as well as the key does.
  They were there before too: the search did not look for them.
- **What the two steps did.** The new p256 alone clears `public_key_cose` and
  `register`; `create` kept its 16 bytes until `secret_into` took the place of
  `secret_of` here. In `assert` the plain key is gone and the Montgomery forms
  of key and nonce are there instead. Worse for the nonce, no better for the
  key.
- p256.md has 0 / 0 / 0 for its own `sign`, and its search (`harness-ct`) does
  look for the Montgomery forms of key and nonce, not for the two products.
  Here the same source leaves them, 5 of 5 keys: the compiler puts all of
  signing into `vpk_assert`'s own frame. A result for a package does not carry
  over to a copy of it in another.
- **An offer that clears the stack**, not taken: `p256-offers/sign-frame.patch`
  (its author asks the owner first; decision 11). In a scratch copy of this
  package, both back ends: after `assert` none of the four is left on the
  stack, 5 of 5 keys; the nonce in the registers stays; `assert` 0.31, as
  without. Only residue and speed were run on it, not the differential.
- **At the very return** (`notes/at_return.py`: gdb stops at the instruction the
  export returns to, and looks in the registers too) there is more than the
  table says, which looks a little later: after `assert` the whole nonce in
  registers; after the JSON call the key's 64 hex digits in one of zmm16 to
  zmm31, where glibc's `memcpy` leaves them on a processor with AVX-512, and 16
  of its bytes in the lower ones. Rust was not looked at this way.
- **Fixed here:** `passkey.Given`, the layer that hands out the caller's
  random bytes, kept its own copy of them, the new private key among them,
  and freed it as it was (16 bytes of the key were still on the heap after
  `create`). It now wipes each byte as it hands it out. The bytes given and
  their order are the same.

Refused keys and what a trap leaves: `passkey-scrub.md`. Not checked: `pick`,
entries, swapped-out pages.

## Speed against Rust

Cloud machine, 4 cores, load about 1 (the bench itself); the median of five
runs of `bench`, each the median of 7. Rust is built with Vulti's release
profile (opt-level 3, LTO). Both sides read the passkey's JSON and frame the
answer. The clock wanders by a third between runs: ratios count.

| Operation | Rust µs | Blood µs | Ratio before | Ratio now, built-in LLVM (lowest to highest) | With clang |
|---|---|---|---|---|---|
| `create` | 41.7 | 0.7 | 0.02 | 0.02 | 0.02 |
| JSON read and written | 0.9 | 0.8 | 0.87 | 0.87 (0.86 to 0.90) | 0.91 |
| `public_key_cose` | 33.2 | 18.7 | 3.59 | **0.56** | 0.57 |
| `register` | 99.8 | 19.2 | 3.60 | **0.19** (0.19 to 0.20) | 0.20 |
| `assert` | 71.6 | 21.8 | 1.85 | **0.30** (0.30 to 0.31) | 0.31 |
| `folds`, 100 logins | 69.4 | 62.4 | 0.93 | 0.91 (0.89 to 0.99) | **1.02** (1.01 to 1.10) |

`register` is three times faster than it need be to match: Rust works the
public key out three times, the port once. Without that it is 0.56.

Not measured on their own: `public_key_spki` (the same work as the COSE key),
`pick`, `identities`, `client_data_json`, `base64url`, `check_rp_id`.

**Back end.** "Built-in" is Blood's own LLVM, the default; "clang" is
`BLOOD_RELEASE_CC=clang` (18.1.3). Both as `--emit staticlib`; sha256 of the
libraries `16a50af3` and `a536a309`, after the resync of `entry` `1fc81703` and `97b96a43`.

**Rerun after the last change:** both seeds with both back ends, each time the
same 2,862,409 comparisons and refusals, 0 mismatches; known answers 2 of 2;
Blood tests 22 of 22; 14 of 14 broken copies (built-in only; the one that looks
at the key before the credential id was written anew for the new `register`);
valgrind and residue with both.

After that `entry.blood` was resynced (a1c96fa: names of stamps read faster,
nothing about keys) and all of it run again, with the same counts and the same
residue; ratios 0.02, 0.88, 0.56, 0.20, 0.31, 0.89 in the order of the table,
with clang 0.02, 0.90, 0.56, 0.19, 0.30, 1.04.

`create` is not faster arithmetic: Rust's `SigningKey` also computes the
public key, which `create` never uses, and Blood's port does not. `folds` in
Blood is handed the Public Suffix List's answers, Rust looks them up.

## Size

Stripped programs that create, register and assert: baseline 290,968 bytes;
Blood 783,944 (+492,976); Rust 1,297,096 (+1,006,128). Rough: neither side
was trimmed to only these functions.

## Design decisions the next person should know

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
  `blood/p256/{mont,params,point,ecdsa}.blood` at 205e282 as `p256_*.blood`
  (namespace `passkey.p256`); `blood/sjson/sjson.blood` at 64951c1;
  `blood/merge/entry.blood` at a1c96fa; the IP-address part of
  `blood/merge/quick.blood` at 70ec577 as `ip.blood`. The existing Blood code
  for passkey (the type and its JSON in `entry.blood`) is used as is. No
  primitive was written.

New code of this package: `passkey.blood`, `sites.blood`, `given.blood`,
`seam.blood` and the tests.

## Rebuild and rerun

    export VB_REQUIRE_BLOOD=1      # other harnesses skip without Blood unless set; this one links it, so cannot
    harness-passkey/build-blood.sh                 # library into target/m-passkey/blood
    (cd blood/passkey && blood test)               # 22 tests
    cd harness-passkey
    export CARGO_TARGET_DIR=$PWD/../target/m-passkey
    cargo fetch --locked                           # once: vulti-core at 3f6bfc16
    cargo test --offline --release -- --nocapture  # all, about 70 s after building
    VPK_PERCENT=5 cargo test --offline --release   # a quick pass
    ./broken-copies.sh <empty folder>
    cargo build --offline --release --bins
    R=$CARGO_TARGET_DIR/release
    $R/bench
    $R/secrets residue
    objdump -dr --no-show-raw-insn ../target/m-passkey/blood/libvpk_passkey.a > code.s
    notes/ct_x86.py -v code.s public_point 'p256.*' 'seam.vpk_*'
    valgrind --error-limit=no $R/secrets mark blood create     # or rust; json, cose, register, assert
    valgrind --vgdb-error=0 --log-file=LOG $R/secrets plain blood assert &
    gdb -batch -x notes/after_parse.py $R/secrets
    valgrind --tool=callgrind --toggle-collect='secrets::call*' $R/secrets plain blood json 3

`notes/ct.py` is the same reading for macOS's `otool -tv` (arm64).

## For the owner

Nothing was changed in the Rust. The port matches it in all of these.

1. **`check_rp_id` and the trailing space** (known). The rule is pinned by the
   harness: a copy of the port that trims once more after the dots differs
   from the Rust in 223 of 6,000 text cases, and in one list `pick` finds a
   passkey for an rpId where the Rust finds none. So a corrected Rust will
   answer differently for a passkey already stored with the space: `pick`
   would no longer find it under the name it was stored with. The Blood port
   must then be changed too, or this harness will fail against the new Rust.
2. **A stored key of 24 to 31 bytes** (known). Confirmed on 6,237 signatures
   of the default seed: Rust reads such a key with zeros in front and signs
   with it, and the signatures verify.
3. **Hex by table lookup on secret nibbles** (known). Confirmed in the Rust's
   compiled code: valgrind reports two loads at addresses made from the key in
   `passkey::hex_bytes::serialize` when `create`'s passkey is written as JSON,
   and no other address made from the key there. Blood's writer has the same
   two.
4. **New: the Rust leaves the whole signing nonce on the stack** after
   `Passkey::assert` (32 bytes, 5 of 5 keys, this harness's release build:
   opt-level 3, LTO, x86-64). With the signature, which the site gets, the
   nonce gives the private key. It takes someone who can read the process's
   memory, who may well find the key itself in an unlocked vault, so severity
   looks low. It comes from the `p256`/`ecdsa`/`rfc6979` crates, not from
   `passkey.rs`; which one was not traced, nor whether the shipped builds do
   the same. Blood's port is worse: it leaves the key itself.

## Fitness

Inside the experiment it answers as the Rust does in every case tried, on two
seeds. It is not fit for anything else: it leaves the private key on the
stack after signing, and its constant-time review rests on one CPU family.
