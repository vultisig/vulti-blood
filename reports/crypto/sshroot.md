# ssh.rs and frost.rs (the signing root) in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships, nothing here is production ready, and no
cryptographer has reviewed it. Blood 0.0.22, Linux x86-64, 2026-12-25. The
reference is the real `vulti-core` at `vultisig/vulti` `3f6bfc16`.

## State

INTERIM: the full signing run, the broken copies, the stack scan and the
speed table are not finished; nothing is claimed for them yet.

**Done, run here**

- Blood tests: 17 pass in `blood/sshroot` (dev and `--release`); 16 pass in
  `blood/seal`, 2 of them new for `seal_kept` / `open_kept`.
- Differential runs at full count, 0 mismatches in each:

| Test | Cases | Comparisons |
|---|---|---|
| signable_parses | 300,000 | 600,000 |
| every_character (all of Unicode, three ways) | 1,114,112 | 3,336,192 |
| keys_and_lines | 150,000 | 1,063,601 |
| signature_blobs | 150,000 | 300,000 |
| agent | 200,000 | 800,001 |
| public_keys_and_contexts | 40,000 | 80,000 |
| kept_round_trips (harness-seal) | 50,000 | 329,047 |
| kept_refusals (harness-seal) | 50,000 | 100,000 |

- `tests/vectors.rs`: the core's pins `ssh::fingerprint` and `ssh key` are
  reproduced by Blood.
- Compile-fail checks: bytes for a `Signable`, nonces used twice, nonces
  dropped, and a forged `Signable` literal are each refused by the compiler.

**Open**

- `signings` and `refusals`: only a 2% run is complete (500 and 800 cases, 0
  mismatches). The first full `refusals` run stopped on a panic in the test's
  own case generator, not in either side; fixed, rerun in progress.
- Broken copies (11 built), stack scan, speed.
- Constant time: x86-64 code of the secret-handling functions read; to be
  written up. Copies of secrets are left on the dead stack (seen in the code,
  not yet measured).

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
  frost-core's nonce generation). Plan for the harness: build with
  `--cfg getrandom_backend="custom"` and supply the stream, so the real
  `vulti_core::frost` is driven, not a transcription. Not tried.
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
- A Rust `KeyShare<Ed25519>` for the harness can be made from JSON (it is
  `Deserialize`; points are lower-case hex), or by `dkg_deal_on` /
  `dkg_finalize_from` as `tests/frost.rs` does.
- Fixtures to include: `tests/hash_pins.rs` pins `ssh::fingerprint`
  (`SHA256:BHc/hybIHK/PoaCagmZLmLANICEDGhcVvKEVTy2tNHI`) and an "ssh key"
  (`frost::public_key`, `0dad63ff…3908`); see that file for their inputs.

