# ssh.rs and frost.rs (the signing root) in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships, nothing here is production ready, and no
cryptographer has reviewed it. Blood 0.0.22, Linux x86-64, 2026-12-25. The
reference is the real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

**Done, all run here**

| Differential test (Blood against the real module) | Cases | Comparisons | Mismatches |
|---|---|---|---|
| signable_parses (20 kinds of request) | 300,000 | 600,000 | 0 |
| every_character (all of Unicode, in a name, a comment, a line) | 1,114,112 | 3,336,192 | 0 |
| keys_and_lines | 150,000 | 1,063,601 | 0 |
| signature_blobs | 150,000 | 300,000 | 0 |
| agent | 200,000 | 800,001 | 0 |
| public_keys_and_contexts | 40,000 | 80,000 | 0 |
| signings (whole two-device signatures, also Blood with Rust) | 25,000 | 225,000 | 0 |
| refusals (27 kinds of damage, five operations each) | 40,000 | 200,000 | 0 |
| roots_of_the_core_and_reshares | 1,000 | 8,000 | 0 |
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
- 13 broken copies: 12 caught, 1 not, explained below.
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

Each copy has one change; the runs were scaled down (10% ssh, 4% others).

| Broken copy | Caught by (mismatches) |
|---|---|
| white space U+1680 read as U+1681 | agent 144, every_character 6, keys_and_lines 48, signable_parses 44 |
| hidden range ends at U+180E | every_character 1, signable_parses 13 |
| a name's length counted in bytes | signable_parses 2,114 |
| one base64 letter too many refused | keys_and_lines 543 |
| mpint: no zero before 0x80 | signature_blobs 2,545 |
| sign-in for another key not refused | refusals 85 |
| co-signing with itself: another error, later | refusals 71 |
| tweak hashes a wrong length | all four signing tests |
| nonces of another key accepted | refusals 36 |
| kept: label `v2` | kept_refusals 165, kept_round_trips 7,172 |
| kept: a device's refusal given as `Decrypt` | kept_refusals 143 |
| kept: only the even point tried | kept_refusals 65, kept_round_trips 879 |
| **`open_with_shared`: `Malformed` for a blob with no tag** | **not caught** |

The last cannot show here: `open_with_x` turns every failure into `Decrypt`,
so `open_kept` answers the same with or without the change. It is not
evidence about harness-seal's own tests, which were not run on it.

Two full `refusals` runs stopped on panics in the test's own case generator
(it sliced a commitment another spoil had already cut); fixed, then rerun.

Refused by the compiler, with a control that compiles: bytes where a
`Signable` is wanted; nonces used twice; nonces dropped; a `Signable` literal
outside its namespace.

## Constant time (x86-64, `--release`)

`harness-sshroot/tools/ct.py` lists every conditional jump, division and
register-indexed load in `objdump` output. Secret: the root share, the key
share, the 64 random bytes, the nonces.

| Function | Conditional jumps | On |
|---|---|---|
| `root.key_package` | 9 | key id length, device ids, error results of public steps |
| `root.commit` | 2 | error result, key id length |
| `root.sign_share` | 13 | lengths, public key ids, ids, error results |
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

How it was read: `key_package`, `RootShare.new`, `root.commit`,
`frost.commit` whole, `h3` and `frost.sign` in large part; the rest by the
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
| Blood sign_share (with its commit) | 2 | 2 | 2 | 2 |
| Blood cosign | 2 | 2 | 2 | 2 |
| Rust commit | 0 | 0 | 1 | 1 |
| Rust commit and sign_share | 0 | 2 | 1 | 2 |
| Rust cosign | 0 | 2 | 1 | 2 |

Not a like-for-like race: the Blood export also reads the share from bytes,
which puts the root share on its stack; Rust's was read before. The explicit
wipes are all in the machine code. What stays are copies the compiler makes:
values returned or moved (`key_package`'s result in `root.commit`, `Nonces`
out of `frost.commit`) and temporaries such as the unreduced sum in
`key_package`. Any of them is sensitive.

## Speed

Median of 9, Intel Xeon at 2.30 GHz, shared cloud machine, second of two runs.

| Operation | Blood µs | Rust µs | Blood / Rust |
|---|---|---|---|
| public_key | 401 | 43 | 9.3x |
| commit | 778 | 206 | 3.8x |
| commit and sign_share | 1,881 | 613 | 3.1x |
| cosign | 1,943 | 617 | 3.1x |
| aggregate | 1,837 | 611 | 3.0x |
| Signable.parse, host-bound sign-in | 0.18 | 0.16 | 1.1x |
| authorized_key | 0.31 | 0.17 | 1.8x |
| authorized_key_blob | 0.32 | 0.17 | 1.9x |
| fingerprint | 0.16 | 0.12 | 1.4x |
| ecdsa_p256_blob | 0.15 | 0.16 | 1.0x |

Blood's rows include unpacking the seam's records, and for the signing rows
reading the public description again (several subgroup checks), which Rust's
do not. The static library is 1,146,026 bytes; added size in a linked
program was not measured.

## Rerun

```
harness-sshroot/build-blood.sh && cd harness-sshroot   # inside it: .cargo/config.toml matters
export CARGO_TARGET_DIR=../target/m-sshroot
cargo test --offline --release -- --nocapture --test-threads 1     # about 15 minutes on 4 cores
cargo run --offline --release --bin stackscan
cargo run --offline --release --bin bench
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
  before id 0. Commitments are therefore validated in `root.blood` before
  blood/frost validates them again: each point's subgroup check runs twice.
  This costs speed and is unmeasured.

## Fitness

Byte-exact against the Rust on everything tried. Usable inside the
experiment; not for real keys: wipes are incomplete, and the constant-time
reading covers one build on one target.
