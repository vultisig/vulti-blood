# ssh.rs and frost.rs (the signing root) in Blood, on the Blood primitives

EXPERIMENT. Nothing here ships. Blood 0.0.22, macOS arm64, 2026-12-25.

## HANDOFF (work in progress)

Stopped early for a handoff. **The code is written and type-checks. Nothing
has been run: no Blood test, no differential test, no build of a library.**
No claim of correctness can be made yet.

### State

| Part | State |
|---|---|
| `blood/sshroot/ssh.blood` (467 lines): all of ssh.rs's public API | Written. `blood check` passes. **Untested.** |
| `blood/sshroot/root.blood` (409 lines): frost.rs but `seal_kept` / `open_kept` | Written. `blood check` passes. **Untested.** |
| `blood/sshroot/error.blood` (27), `package.blood`, `.gitignore` | Written. |
| `blood/sshroot/seam.blood` (306): C exports `vr_*` for a harness | Written. `blood check` passes. **Untested**; `vr_agent_identities` and `vr_share_check` not exported yet. |
| Copies of primitives (`p256_*.blood`, `frost*.blood`) | Made by `harness-sshroot/sync-copies.sh`. |
| `seal_kept` / `open_kept` | **Not ported.** They need `blood/seal` (seal.rs), which another agent was still writing (no report, untracked in git). Its `seal.blood` already has `seal` and `open_with_device` (the core's `share::open_with_key`); when it is finished, copy it in and add the two functions with the label `"vulti/ssh-root/v1"`. |
| Blood tests (`*_tests.blood`): the ports of ssh.rs's 6 unit tests and tests/frost.rs | **Not started.** |
| `harness-sshroot` (Rust differential harness) | **Not started.** Only `sync-copies.sh` exists: no Cargo.toml, no tests. |
| The four differential minimums (200,000 parses; 100,000 key/signature round trips; 20,000 signings; 20,000 refusals) | **Not run: 0 cases.** |
| "Raw bytes cannot be passed" compile-fail demonstration | **Not done.** |
| Broken copies, constant-time disassembly review, speed, size | **Not done.** |
| Root `Cargo.toml` `exclude` entry for `harness-sshroot` | Not added. |

### Rebuild

From the repository root (`vulti-blood`), with Blood 0.0.22 installed at
`~/.blood/bin`:

```
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
harness-sshroot/sync-copies.sh --check     # the copies are still copies
cd blood/sshroot && blood check            # prints "ok: check"
```

For the library, copy the mechanics of `harness-frost/build-blood.sh`:
`blood build sshroot --release --emit staticlib -o target/m-sshroot/blood/libvr_sshroot.a`
(keep any `.dylib` in another folder).

### What was copied, and from where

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

### Design decisions the next person should know

- **Reference is align-core** (`3f6bfc1`), `crates/vulti-core/src/ssh.rs` and
  `frost.rs`. `frost.rs` is the same on align-rules. `ssh.rs` differs in one
  place: align-rules' `unbase64` ends `(bits < 6).then_some(out)` ("one
  letter too long is no key"); align-core ends `Some(out)`. **This port
  follows align-core**: a line with one base64 letter too many still reads.
- **Signing takes a `Signable`, never bytes.** `Signable` has `priv` fields
  and `Signable.parse` is its only constructor; `root.sign_share`, `cosign`
  and `aggregate` take a `Signable`. The seam passes (data, key blob) and
  parses inside Blood. Known limit from the frost report: `priv` is
  package-wide, so code added to this package could build one.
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

### Next steps, in order

1. Port ssh.rs's unit tests and `tests/frost.rs` to `ssh_tests.blood` /
   `root_tests.blood`; run `blood test`.
2. Write `harness-sshroot` after `harness-frost` (own `[workspace]`,
   `Cargo.lock` copied from align-core, `vulti-core` by path, offline).
3. Run the four differential minimums; then broken copies, the compile-fail
   demonstrations (bytes where a `Signable` is wanted; nonces used twice),
   the disassembly review of `key_package`, `commit`, `sign_share`, speed.
4. Port `seal_kept` / `open_kept` once `blood/seal` is done.

### Known failing tests

None known, because none exist.

### Fitness

Not assessable: untested code.
