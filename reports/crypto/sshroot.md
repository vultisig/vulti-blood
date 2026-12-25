# ssh.rs and frost.rs (the signing root) in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships, nothing here is production ready, and no
cryptographer has reviewed it. Blood 0.0.22, Linux x86-64, 2026-12-25. The
reference is the real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

**SLOW** (`reports/decisions.md`, 13): signing is 1.08 to 1.81 of the Rust's
time, 97% of it field arithmetic of `blood/frost`; `agent_request` 1.4 and
`Signable.parse` about 1.1, a few nanoseconds in the allocator. The rest is at
or under the Rust's. See "Speed against Rust".

**Done, all run here**, two seeds after the speed work: 0 mismatches in
13,225,066 comparisons, and `kept_*`, which is `harness-seal`'s, was not touched
and has one seed

| Differential test (Blood against the real module) | Cases a seed | Comparisons, both seeds | Mismatches |
|---|---|---|---|
| signable_parses (20 kinds of request) | 300,000 | 1,200,000 | 0 |
| every_character (all of Unicode, in a name, a comment, a line) | 1,114,112 | 6,672,384 | 0 |
| keys_and_lines | 150,000 | 2,126,680 | 0 |
| signature_blobs | 150,000 | 600,000 | 0 |
| agent | 200,000 | 1,600,002 | 0 |
| public_keys_and_contexts | 40,000 | 160,000 | 0 |
| signings (whole two-device signatures, also Blood with Rust) | 25,000 | 450,000 | 0 |
| refusals (27 kinds of damage, five operations each) | 40,000 | 400,000 | 0 |
| roots_of_the_core_and_reshares | 1,000 | 16,000 | 0 |
| kept_round_trips (harness-seal) | 50,000 | 329,047 | 0 |
| kept_refusals (harness-seal) | 50,000 | 100,000 | 0 |

- Blood tests: 17 pass in `blood/sshroot` (dev and `--release`); 16 in
  `blood/seal` (same), 2 of them new for `seal_kept` / `open_kept`.
- `tests/vectors.rs`: the core's pins `ssh::fingerprint` and `ssh key`
  (hash_pins.rs) are reproduced by Blood.
- `seal_kept` / `open_kept` are ported in `blood/seal/kept*.blood`; no
  existing file there was touched.
- `refusals`: 37,376 of the 40,000 scenes had at least one refusal, the same
  on both sides.
- 15 broken copies of this package, all caught (`broken.py`); of 4 of
  `seal_kept` / `open_kept`, 3, explained below.
- x86-64 machine code read for branches on secrets; leftover secrets on the
  stack measured; speed measured.

**Open**

- **Wipes are incomplete.** After a call, copies of the root share, the key
  share and the nonces are still on the dead stack (table below).
- Not checked: any target but x86-64 Linux; timing by measurement; registers
  and the heap; the seal primitives' own review (another session's piece).
- `two_devices_make_a_root...` and `the_emergency_key_carries...` of
  tests/frost.rs have no Blood test: dealing and emergency.rs are not in this
  package. The harness signs under roots the core dealt and reshared,
  emergency id 4 included.

**For the owner**

1. An `authorized_keys` line with one base64 letter too many is accepted at
   `3f6bfc16`; the handoff says the branch align-rules refuses it. The port
   follows `3f6bfc16`.
2. Whether leftover secrets on the stack are acceptable, or wait for the
   compiler fork's `scrub`. Rust leaves copies of the key share and nonces
   too, but none of the root share.

## The harness can fail

`harness-sshroot/broken.py`, at 20% of the cases.

| Fault | Caught by (mismatches / comparisons) |
|---|---|
| space-1681 | agent 299 / 160001, every_character 6 / 662325, keys_and_lines 82 / 212719, signable_parses 87 / 120000 |
| space-ascii | every_character 1 / 662325 |
| hidden-to-180E | every_character 1 / 662325, signable_parses 26 / 120000 |
| name-in-bytes | signable_parses 4253 / 120000 |
| letter-too-many-refused | keys_and_lines 1063 / 212719 |
| base64-tail | keys_and_lines 37990 / 212719 |
| printable-with-del | agent 108 / 160001, every_character 1 / 662325, keys_and_lines 32 / 212719 |
| mpint-no-zero | signature_blobs 4978 / 60000 |
| key-not-checked | refusals 384 / 40000 |
| with-itself-later | refusals 339 / 40000 |
| tweak-length | public_keys_and_contexts 4510 / 16000, refusals 27821 / 40000, roots_of_the_core_and_reshares 462 / 1600, signings 28320 / 24984 |
| nonces-of-another | refusals 192 / 40000 |
| member-not-checked | public_keys_and_contexts 830 / 16000, refusals 485 / 40000 |
| commitments-after-all | refusals 6 / 40000 |
| share-not-moved | refusals 13794 / 40000, roots_of_the_core_and_reshares 400 / 1600, signings 15000 / 15000 |

Of `seal_kept` / `open_kept` (`harness-seal`, at 4%, from before the speed
work, which did not touch them):

| Broken copy | Caught by (mismatches) |
|---|---|
| kept: label `v2` | kept_refusals 165, kept_round_trips 7,172 |
| kept: a device's refusal given as `Decrypt` | kept_refusals 143 |
| kept: only the even point tried | kept_refusals 65, kept_round_trips 879 |
| **`open_with_shared`: `Malformed` for a blob with no tag** | **not caught** |

The last cannot show here: `open_with_x` turns every failure into `Decrypt`,
so `open_kept` answers the same with or without the change. It is not
evidence about harness-seal's own tests, which were not run on it.

Refused by the compiler, with a control that compiles: bytes where a
`Signable` is wanted; nonces used twice; nonces dropped; a `Signable` literal
outside its namespace.

## Constant time (x86-64, `--release`)

`harness-sshroot/tools/ct.py` lists every conditional jump, division and
register-indexed load in `objdump` output. Secret: the root share, the key
share, the 64 random bytes, the nonces.

| Function | Conditional jumps | On |
|---|---|---|
| `root.key_package` | 8 | whether the device id is 0, the search for it among the public ids, whether a public point is the identity |
| `root.commit` | 3 | error results, key id length |
| `root.sign_share` | 13 | lengths, public key ids, ids, error results |
| `root.cosign` | 9 | ids, lengths, error results |
| `RootShare.new`, `seam.share_of` | 1, 3 | whether the share's bytes are a scalar below l; lengths; error results |
| `frost.commit`, `frost.h3` | 0 | |
| `frost.sign` | 15 | counts, ids, bounds, the public commitment's comparison, whether the share is a scalar, the runtime's own thread flags |
| `edwards.mul` | 2 | loop counters (64 windows, 16 entries) |
| `scalar.mont` | 1 | loop counter |
| `scalar.add`, `cond_sub`, `from_canonical`, `from_wide`; `edwards.add`, `double`, `select`, `compress`; `field.mul`, `square`, `add`, `sub`, `carry`, `encode` | 0 | |
| `field.pow22501` | 3 | loop counters |
| `Sha512.update` and its helpers | several | lengths and CPU features |

No division in any of them. Indexed loads are by loop counter, length or id.
**No branch, division or index on a secret's value was found**, except that
a share that is no scalar is refused, as Rust does.

How it was read: `key_package`, `root.commit`, `sign_share` and `cosign` again
after the speed work, by the tool's list of jumps and what set them;
`RootShare.new`, `frost.commit` whole, `h3` and `frost.sign` in large part; the rest by the
tool's list. `seal_kept` and `open_kept` add only calls: `vs_seal_kept` and
`vs_seal` call the same compiled `seal`, and `vs_open_kept` and
`vs_open_device` the same `open_with_device`. As in Rust, `open_with_x` tries
the even point first, so time tells the parity of the shared point.

This is one build by one compiler, not a proof. No timing test was run.

## Wipes

`src/bin/stackscan.rs` zeroes 256 KB of stack, runs one operation, and counts
exact 32-byte copies left there. A control copy left on purpose is found.

| Operation | Root share | Key share | Hiding nonce | Binding nonce |
|---|---|---|---|---|
| Blood commit | 2 | 1 | 1 | 1 |
| Blood sign_share (with its commit) | 2 | 2 | 1 | 1 |
| Blood cosign | 2 | 1 | 0 | 0 |
| Rust commit | 0 | 0 | 1 | 1 |
| Rust commit and sign_share | 0 | 2 | 1 | 2 |
| Rust cosign | 0 | 2 | 1 | 2 |

Before the speed work `sign_share` left 2 of each nonce, and `cosign` 2 of
everything. How a function is inlined decides these counts: with the
benchmark's function in the package too, `commit` had a second caller, was no
longer inlined, and left one more copy of each nonce. So the benchmark has a
library of its own, and the tweak a frame of its own (`key_package_for`).

Not a like-for-like race: the Blood export also reads the share from bytes,
which puts the root share on its stack; Rust's was read before. The explicit
wipes are all in the machine code. What stays are copies the compiler makes:
values returned or moved (`key_package`'s result in `root.commit`, `Nonces`
out of `frost.commit`) and temporaries such as the unreduced sum in
`key_package`. Any of them is sensitive.

## Speed against Rust

One thread; each row 25 batches of each side in turns, the fastest and the
median; what an operation works on is made before the clock starts, on both
sides. Ratios move by about 0.05 between runs. (The table that stood here timed
the harness's crossing too.)

| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |
|---|---|---|---|---|---|---|
| public_key | 76.651 | 42.292 | 1.81 | 77.611 | 43.721 | 1.78 |
| commit | 220.866 | 200.262 | 1.10 | 223.374 | 207.072 | 1.08 |
| commit and sign_share | 791.419 | 597.316 | 1.32 | 798.934 | 629.450 | 1.27 |
| cosign | 703.726 | 599.538 | 1.17 | 710.104 | 618.369 | 1.15 |
| aggregate | 725.690 | 604.386 | 1.20 | 729.280 | 622.989 | 1.17 |
| Signable::parse, a host-bound sign-in | 0.072 | 0.068 | 1.06 | 0.073 | 0.069 | 1.06 |
| authorized_key | 0.056 | 0.171 | 0.33 | 0.057 | 0.173 | 0.33 |
| authorized_key_blob | 0.153 | 0.167 | 0.92 | 0.156 | 0.172 | 0.91 |
| fingerprint | 0.086 | 0.118 | 0.73 | 0.087 | 0.119 | 0.73 |
| ecdsa_p256_blob (checks the point) | 0.144 | 0.161 | 0.89 | 0.147 | 0.162 | 0.91 |
| ecdsa_p256_signature | 0.065 | 0.106 | 0.61 | 0.066 | 0.108 | 0.61 |
| ed25519_blob | 0.008 | 0.009 | 0.84 | 0.008 | 0.009 | 0.84 |
| agent_request | 0.025 | 0.017 | 1.47 | 0.025 | 0.018 | 1.44 |
| agent_identities, 10 keys | 0.245 | 0.602 | 0.41 | 0.254 | 0.611 | 0.42 |
| agent_signature | 0.023 | 0.042 | 0.56 | 0.024 | 0.043 | 0.55 |

The slowest against Rust: 1.81

| Operation | Blood µs before | after |
|---|---|---|
| public_key | 401 | 77 |
| commit | 778 | 221 |
| commit and sign_share | 1,881 | 791 |
| cosign | 1,943 | 704 |
| aggregate | 1,837 | 726 |

(Before: with the crossing, which read the public description again.)

**Done.** The root's points are kept as points, as the core keeps them; they
were read and their subgroup checked again at every use, each check a whole
multiplication. t·B is worked out once an operation, not up to four times. A
commitment's points are checked once, by the round itself: when something else
is refused first they are checked then, so that the refusal is still the
core's (`after_commitments`). Base64, words and comments go by bytes.

**What is over 1.00 and why.** In `cosign` and `aggregate`, of the
instructions: `frost.field.mul` 62 to 64%, `square` 27%, `edwards.double` 5%,
`edwards.add` 2%. `root.blood` itself is about 1%. It waits for `blood/frost`:
a table for multiples of the base point is what `public_key` (1.8) lacks.
`agent_request`: 7 ns, two copies the answer owns, 47% of the instructions in
the runtime's allocator (`std.rt.buf_regrow_u8_val`).

The static library is 1,146,026 bytes (before the speed work); added size in a
linked program was not measured.

## Rerun

```
harness-sshroot/build-blood.sh && cd harness-sshroot   # inside it: .cargo/config.toml matters
export CARGO_TARGET_DIR=../target/m-sshroot
cargo test --offline --release -- --nocapture --test-threads 1     # about 8 minutes on 4 cores
python3 -I broken.py <scratch folder>
cargo run --offline --release --bin stackscan
./build-blood.sh bench
VR_BLOOD_LIB_DIR=$PWD/../target/m-sshroot/blood-bench cargo run --offline --release --bin bench --features bench
../harness-seal/build-blood.sh && cd ../harness-seal
CARGO_TARGET_DIR=../target/m-seal cargo test --offline --release --test kept -- --nocapture
```

A broken copy: `VR_PKG=<copy> VR_OUT=<dir> build-blood.sh`, then the tests
with `VR_BLOOD_LIB_DIR=<dir>`. `VR_PERCENT`, `VR_SEED`, `VR_FIRST` and
`VR_CASES` scale and replay.

## What was copied, and from where

`harness-sshroot/sync-copies.sh` writes these; repository head was `a2de57e`.

| Copy in `blood/sshroot/` | Source | Source's last commit | Change |
|---|---|---|---|
| `p256_mont`, `p256_params`, `p256_point`, `p256_ecdsa.blood` | `blood/p256/{mont,params,point,ecdsa}.blood` | `3cac255` | namespace `p256` → `sshroot.p256` |
| `frost_field`, `frost_scalar`, `frost_edwards.blood` | `blood/frost/{field,scalar,edwards}.blood` | `8693b72` | namespace `frost.*` → `sshroot.frost.*` |
| `frost.blood` | `blood/frost/frost.blood` | `8693b72` | namespace; and two parts left out: `Nonces.export_for_harness` / `restore_for_harness` (so nothing in this package can write nonces or make them from bytes), and "the core's moved keys" (`tweak`, `moved`, `public_key`, `key_package`), which are now in `root.blood` |

`ssh.blood` started from the existing port `blood/helpers/ssh_agent`
(`020fb74`), with its `Core` seam calls replaced: the point check is
`sshroot.p256.decode_key`, the DER reader `sshroot.p256.sig_of_der`, SHA-256
is `std.crypto.sha256`. Base64, the white-space and control-character tables
are written out here rather than taken from std, to mirror the Rust exactly.
No new primitive was written.

## Design decisions the next person should know

- **Reference is align-core** (`3f6bfc1`), `crates/vulti-core/src/ssh.rs` and
  `frost.rs`. `frost.rs` is the same on align-rules. `ssh.rs` differs in one
  place: align-rules' `unbase64` ends `(bits < 6).then_some(out)` ("one
  letter too long is no key"); align-core ends `Some(out)`. **This port
  follows align-core**: a line with one base64 letter too many still reads.
- **Signing takes a `Signable`, never bytes.** `Signable` has `priv` fields
  and `Signable.parse` is its only constructor; `root.sign_share`, `cosign`
  and `aggregate` take a `Signable`. The seam passes (data, key blob) and
  parses inside Blood. `priv` is per namespace: a literal from another
  namespace of this package is refused (shown), but a file that declares
  `namespace sshroot.ssh` could build one.
- **Randomness is an input**: `commit` and `cosign` take `random: [u8; 64]`.
  The Rust `commit` calls `getrandom::fill` twice for 32 bytes (through
  frost-core's nonce generation). The harness is built with
  `--cfg getrandom_backend="custom"` and supplies the stream, so the real
  `vulti_core::frost` is driven, not a transcription.
- **Nonces never cross the seam.** `vr_sign_share` takes the same 64 random
  bytes as `vr_commit` and remakes the nonces inside Blood. `nonce_key_id`
  is separate from `key_id` to test "nonces of one key do not sign with
  another".
- **`RootShare` and `Nonces` are `linear`**; `RootShare.wipe` stands for the
  Rust `Drop`.
- **Error order** follows the Rust by reading, e.g. in `signing_package`:
  count (`NotEnoughDevices`), then `check_ed25519` (`Malformed`, `BadPoint`,
  `NotSignable`), then per signer in id order id 0 (`BadDeviceId`) before a
  bad commitment (`SignFailed`); in `aggregate` a bad share (`SignFailed`)
  before id 0. `root.blood` does not check the commitments' points itself when
  all goes well: see `after_commitments`.

## Fitness

Byte-exact against the Rust on everything tried. Usable inside the
experiment; not for real keys: wipes are incomplete, and the constant-time
reading covers one build on one target.
