# passkey.rs in Blood (experiment, not shipped)

## State (2026-12-25, cloud session, Linux x86-64)

Reference: vulti-core's `passkey.rs` itself, `vultisig/vulti` at 3f6bfc16,
through its public functions. Blood 0.0.22. Nothing here ships and no
cryptographer has reviewed it.

**Done**
- The open mismatch (case 85670) was a fault of the PORT. Fixed.
- The whole differential suite at full counts, on two seeds: **0 mismatches
  in 2,862,409 comparisons**. Known answers 2 of 2. Blood tests 22 of 22.
- 11 broken copies, each caught. The first round had found a hole in the
  harness (below), now closed by a new test.
- Constant-time review of the x86-64 code, static and with valgrind; a wipe
  check that reads a process's memory after a call; speed and size.

- The reader's fix is now in the shared source (`blood/sjson`, 09ee433,
  reports/crypto/sjson-utf8.md). This package's patch is gone and its copy is
  the source again. The whole suite was rerun on both seeds after that: the
  same comparisons and refusals in every test, 0 mismatches.

**Open**
- Key material stays on the stack after `create`, `register`,
  `public_key_*` and `assert` ("Wipes"). It comes from by-value returns in
  the copied p256 code and cannot be wiped from this package.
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

All counts full (`VPK_PERCENT` 100). Run on the final code, and again with the
same numbers after the reader was resynced from `blood/sjson` at 09ee433. The
other sections' measurements were made before that resync; of the broken
copies only the JSON reader's was rerun after it (the same 7,452 of 40,000).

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
   `mmul`, `mul`, `mpow`, `bytes_of` and
   `limbs_of` have only counted loops and `mpow`'s public exponent; `lt`,
   `csel`, `psel`, `is_zero`, `add`, `double` have no conditional jump.
2. valgrind (memcheck) with the key marked as undefined memory, so that every
   conditional jump and every address made from it is reported (the ctgrind
   method). For `create` the 32 random bytes are marked. For a stored key it
   is marked once its JSON has been read (`notes/after_parse.py`), and the
   public key and the signature as public again when they are finished.
3. Instructions executed (callgrind) for 4 keys each: `create`, `json` and
   `cose` the same number for all 4; `assert` 2,504,367 for three and
   2,504,368 for one, one signature being encoded differently. A weak check,
   on few keys.

Everything valgrind reported:

| Where | What depends on the key | Judgement |
|---|---|---|
| `create` (inlined `usable`), 2 jumps | candidate below n; candidate zero | the rejection loop, as in Rust: only a refused, unused candidate goes the other way |
| `public_point`, 2 jumps | key below n; key zero | whether the stored key is a key at all; Rust refuses the same |
| `assert`, 4 jumps | key below n; key zero; nonce candidate usable; r or s zero | RFC 6979's retry, as reports/crypto/p256.md says of the source |
| `entry.put_hex`, 2 loads | table read at each nibble of the key | **a table lookup on secret data**; Rust's `hex` does the same, see "for the owner" |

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

| Call | Blood leaves | Rust leaves |
|---|---|---|
| `create` | key limbs on the stack, 1 place, 16 bytes | key on the stack, 5 places, 8 bytes each |
| JSON read and written | nothing | nothing |
| COSE key | key limbs on the stack, 4 places, 8 bytes each | nothing |
| `register` | key limbs on the stack, 1 place, 8 bytes | nothing |
| `assert` | **the whole key** (limbs) on the stack, 4 places; 8 bytes of the nonce | **the whole nonce** on the stack: 2 places as bytes, 2 as limbs |

- Blood's come from `p256.secret_of`, which gives the scalar by value: the
  copy the caller names is wiped, the compiler's own are not. In `vpk_assert`
  one of them (`0x7a0(%rsp)`) is written once and never cleared. This
  confirms finding 1 of the session before. The source has nothing to wipe
  them with; it is what the fork's `vulti/scrub` is for. The nonce's 8 bytes
  were not traced.
- **Fixed here:** `passkey.Given`, the layer that hands out the caller's
  random bytes, kept its own copy of them, the new private key among them,
  and freed it as it was (16 bytes of the key were still on the heap after
  `create`). It now wipes each byte as it hands it out. The bytes given and
  their order are the same.

Not checked: a refused key, `pick`, entries, registers, swapped-out pages,
and anything a trap leaves (a trap skips `defer`).

## Speed and size

Median of 15 runs, 4-core cloud machine under a load of about 1.6; both sides
read the passkey's JSON and frame the answer (`cargo run --release --bin bench`).

| Operation | Blood | Rust | Blood / Rust |
|---|---|---|---|
| create | 0.8 µs | 41.2 µs | 0.02 |
| read and write its JSON | 1.0 µs | 1.1 µs | 0.90 |
| public key (COSE) | 144.9 µs | 41.0 µs | 3.53 |
| register | 432.3 µs | 122.0 µs | 3.54 |
| assert (sign in) | 161.7 µs | 89.0 µs | 1.82 |
| folds, 100 logins | 76.5 µs | 62.2 µs | 1.23 |

`create` is not faster arithmetic: Rust's `SigningKey` also computes the
public key, which `create` never uses, and Blood's port does not. `folds` in
Blood is handed the Public Suffix List's answers, Rust looks them up.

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
  `blood/p256/{mont,params,point,ecdsa}.blood` at 3cac255 as `p256_*.blood`
  (namespace `passkey.p256`); `blood/sjson/sjson.blood` at 09ee433;
  `blood/merge/entry.blood` at 70ec577; the IP-address part of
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
stack, its constant-time review rests on one build for one CPU family, and it
is two to four times slower where it computes on the curve.
