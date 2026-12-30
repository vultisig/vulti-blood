# Phase 6: the seam turns round

Blood is the core and calls Rust only for cryptography. This is the map of what
Vulti's modules ask of cryptography, the seam that answers it (`vc_*`,
`seam/crypto.h`), and four modules ported on it: `blob`, `device`, `share`,
`vaults`. Read at Vulti 336499a, `crates/vulti-core/src`. Blood 0.0.22.

## 1. What each module asks

"In" and "out" say where a secret is. Sizes are bytes. Hashes, MACs and HKDF are
SHA-256 where nothing else is said. All of Vulti's randomness is `rng::OsRng`
(getrandom 0.4.3), passed in by the caller.

### Crates (Vulti's Cargo.lock)

| Crate | Version | For |
|---|---|---|
| p256, p384 (elliptic-curve 0.14.3, ecdsa 0.17.0, hash2curve 0.14.0) | 0.14.0 | ECDH, ECDSA, hash to curve, scalars |
| chacha20poly1305 | 0.10.1 | both AEADs |
| sha2, hkdf, hmac | 0.10.9, 0.12.4, 0.12.1 | hashes, derivation, MACs |
| libcrux-ml-kem, libcrux-ml-dsa | 0.0.12 | ML-KEM-768, ML-DSA-65 |
| curve25519-dalek, frost-ed25519 | 5.1.0, 3.0.0 | the signing root |
| getrandom, rand_core, zeroize | 0.4.3, 0.10.1, 1.9.2 | |

### Tier 3

| Module | Call | Types and parameters | Errors | Secret | Seam |
|---|---|---|---|---|---|
| blob | XChaCha20-Poly1305 seal, open | key 32; nonce 24, random, in front; AAD `vulti/file/v1`; at most 16 MiB | Malformed (key digits), Decrypt, FileTooLarge | key out as hex (the entry stores it) and in; file in, out | primitives |
| blob | SHA-256 of the blob | 32, as hex | none | no | primitives |
| share, device | `seal::seal`, `ephemeral_of`, `open_with_x` | P-256 point 33 or 65; AAD `vulti/share/v1`, `vulti/device-package/v1` | BadPoint, Malformed, Decrypt, DeviceKey | plaintext in, out; ECDH answer in | primitives |
| share, device, quick, vaults | `DeviceKey::ecdh` | point in, x-coordinate 32 out; the host's hardware; one user approval | DeviceKey | answer out | primitives (a handle) |
| share | SHA-256 in parts | `vulti/shared-digest/v1`, then each part with a u64 BE length | none | the logins, in | primitives |
| vaults, quick | hash to curve, ECDH, HKDF twice | P256_XMD:SHA-256_SSWU_RO_ under the module's tag; no salt; one label for the tag, one for the key | BadVaultName, BadHost | name in; key out | primitives |
| vaults | XChaCha20-Poly1305 | AAD the slot's tag; plaintext padded to 4,096 | Malformed, Decrypt | state in, out | primitives |
| quick | XChaCha20-Poly1305 | no AAD; plaintext padded to 256; labels `vulti/quick/tag/v1`, `key/v1`, and `host-tag/v2:<host>`, `host-key/v2:<host>` from the name's one answer | Malformed, Decrypt | logins in, out | primitives, **nothing new** |
| passkey | P-256 ECDSA key generation, signing, public point | key 32, kept in the entry; signature DER, over authenticator data and the client hash | Malformed, BadPasskey | key out and in | 3 new, below |
| passkey | SHA-256 of the site | 32 | none | no | primitives |
| ssh | SHA-256 fingerprint; is it a P-256 point | 65, first byte 4, checked by the module | BadSshKey | no | primitives |
| ssh | ECDSA signature from DER | to `r`, `s` of 32 each | SignFailed | no | 1 new |
| sync | SHA-256: record ids, sketch, fingerprint, accepted ids | `vulti/sketch/v1`, `vulti/log-fingerprint/v1`, `vulti/accepted/v1`, `vulti/accepted-login/v1` | none | no | primitives |
| sync | verify a retirement batch | ECDSA P-384 (DER) and ML-DSA-65 (3,309; context `vulti/retire/v3`) over `vulti/retire-batch/v3` and the ids; keys from `VaultPublic` | BadRetirement, Malformed | no | tier 4 |
| sync | `sign_retirement`, `open_record_cached`, `seal_exact`, `seal_entry` | the session | Decrypt, Malformed | entries in, out | tier 4 |
| activity | `seal3::seal` to a public key; a random hybrid public key | recipient 1,233; AAD `vulti/activity/v1`; plaintext 256, always | Malformed, BadPoint | event in | tier 4 |
| activity | `open_sealed`, `derived_key`, `open_decoy` | the session; labels `vulti/activity/fill/v1`, `copy/v1` | Decrypt | key out | tier 4 |
| activity | HMAC under those keys; SHA-256 marks | mark: `vulti/activity/mark/v1`, then salt, site, username, password, each with a u32 BE length | none | password in | primitives |
| backup | `seal_authored`, `open_authored`, `owns` | the session; AAD `vulti/backup/v1`, `VULTIBAK`, version u32 BE, the public part | OtherVault | the log is sealed already; no key | tier 4 |
| backup | SHA-256 of each file | as blob | Decrypt | no | primitives |

**Need only primitives:** blob, share, device, vaults, quick, passkey, ssh.
**Call tier 4:** sync, activity, backup. Their operation is the tier 4 function
itself, exported whole.

### Tier 4

These are the constructions. None is taken apart for Blood; where Blood needs one
it calls the function on the left, whole.

| Module, function | Built from | Types | Errors | Secret |
|---|---|---|---|---|
| rng | getrandom | | aborts if the system has none | out |
| seal `seal`, `open_with_x`, `open_with_secret` | P-256 ECDH; HKDF of `S`, `R`, `Q` (99), info `vulti/seal/v1`; ChaCha20-Poly1305, nonce 0 (one message a key) | `R` 33, then ciphertext and 16 | BadPoint, Malformed, Decrypt | plaintext in, out; `x` 32 in |
| seal3 `seal`, `open` | P-384 ECDH and ML-KEM-768; HKDF of `Z` 49 and `ss` 32, info `vulti/seal/v3`, `R`, ct, `Q`, SHA-256(ek); ChaCha20-Poly1305, nonce 0 | version 3, `R` 49, ct 1,088, then ciphertext and 16: 1,154 over | Malformed, BadPoint, Decrypt | plaintext; secret 48 and 64, in |
| vault3 `wrap`, `unwrap`, `Keys::from_m` | P-384 ECDH and `k`, HKDF `vulti/vault-key/v3`, ChaCha20-Poly1305, nonce 0; from `m`: hash to P-384 scalar (SHA-384) and HKDF | wrapped 98; `m` 32 | Malformed, BadPoint, Decrypt | `m`, `k` in, out |
| vault `unlock`, `restore`, `create`, `open_decoy` | unlock, pq_share, vault3 | shares and partials in, a session out | Decrypt, OtherVault, NotEnoughDevices | all |
| vault `open_record`, `seal_entry`, `seal_authored`, `open_authored` | seal3 with AAD `vulti/entry/v1` or the caller's; HMAC over the body, under the author key | JSON `{body, auth}` | Decrypt, Malformed | entry in, out |
| vault `seal_local`, `open_local`, `cosign_proof`, `_ok` | key SHA-256(label, author key); XChaCha20-Poly1305 (AAD the label) or HMAC | label `vulti/local/v1/...`, `vulti/cosign-request/v1` | Malformed, Decrypt | plaintext |
| vault `code_pieces`, `cosigner_pieces` | totp's splitting under the code key | entries in, out | BadOtpauth, BadDeviceId | in, out |
| unlock `partial_unlock`, `combine` | P-384, Chaum-Pedersen proof, `vulti/unlock-dleq/v1` (SHA-384), Lagrange | point 49, proof 2 points and a scalar | BadPartial, EpochMismatch, NotEnoughDevices, BadDeviceId | share in; `x`·`R` out |
| sharing `dkg_*`, `reshare_*` | Feldman sharing on P-384 or Ed25519, Schnorr proof `vulti/dkg-pok/v1` | commitments, scalars 48 or 32 | BadThreshold, BadDealing, BadShare, Missing, GroupKeyChanged | shares out, in |
| pq_share | Shamir on P-256's scalars | 32 | BadThreshold, BadDeviceId | `k`, shares |
| group | hash to scalar: SHA-256, -384, -512 over parts with u32 BE lengths; Lagrange | | BadPoint, BadDeviceId | |
| pq_identity | ML-DSA-65, hedged; context `vulti/id/v3` | seed 32, key 1,952, signature 3,309 | Malformed, HandshakeFailed, BadRetirement | seed in, out |
| pairing | P-384 ECDH, ML-KEM-768, ECDSA P-256, ML-DSA-65, HKDF salted with the QR's 16 bytes, labels `vulti/hs2/...`; then ChaCha20-Poly1305, nonce a counter, AAD the session id | offer 116 | HandshakeFailed, BadPoint, Decrypt | session keys, held |
| emergency | PBKDF2-HMAC-SHA256, 2^20 rounds, salt 16; ChaCha20-Poly1305, nonce 12 random, AAD `vulti/emergency/v1` and 2 header bytes; picture key 16 through HKDF `vulti/emergency/key/v2`; Lagrange on points | body 116, code 162 | BadPassphrase, Decrypt, Malformed, EpochMismatch, NotAPair | passphrase in; shares out, in |
| frost | FROST(Ed25519, SHA-512) from frost-ed25519, keys tweaked by `vulti/ssh-key/v1` | commitment 64, share 32, signature 64, key id 16 | SignFailed, NotEnoughDevices, BadDeviceId | root share in; nonces, held |
| cosign | Lagrange at a new id with masks `vulti/cosign-mask/x`, `k/v1`; Schnorr proof `vulti/cosign-holds/v1`; parts sealed with seal | | BadThreshold, BadShare, BadPartial, EpochMismatch | share parts |

### The smallest set

For the seven modules that need only primitives, ten operations: random bytes;
SHA-256 (whole, in parts); HMAC (make, check); HKDF from a device's answer (a tag,
a key); a file's key (make, from hex, to hex); XChaCha20-Poly1305 (seal, open);
check a P-256 point; hash to the curve; one ECDH of the device's key; the P-256
seal (seal, its ephemeral point, open). Passkeys and SSH add ECDSA P-256, which is
not built: it had no caller here to prove it.

## 2. The seam

`seam/crypto.h` is the reference; `crypto-seam/` is the Rust, `blood/cryp/` the
Blood. 26 functions, 762 lines of Rust without its tests and test mode.

- **Each is one call** of an existing function of vulti-core or of the crate
  vulti-core calls, with its parameters. The nonce of XChaCha20-Poly1305 is made
  inside: a caller cannot choose one.
- **Keys are handles**: a `uint64_t`, a serial number and one of 4,096 places. A
  released one never works again (`VC_BAD_HANDLE`), one of another kind is
  `VC_WRONG_KIND`. The lock is held to look one up, never while an operation runs,
  so the user may take their time to approve. One released meanwhile is wiped when
  the call ends.
- **What crosses as bytes**: plaintexts, a file's key as hex (the entry stores it),
  and random bytes. Who wipes which buffer is in the header.
- **Total**: arguments are checked (null, length, overlap, room), a panic ends in
  `VC_INTERNAL`. Codes are -101 to -122, far from the forward seam's -1 and -2.
- **A trap in Blood skips `defer`**, so it can leave a handle. The host takes
  `vc_mark()` before a call into Blood and `vc_release_since(mark)` after a trap.
  For this reason alone a key should not have to be wiped by Blood.
- **The device's key** is the host's: the app registers a callback, and Blood gets a
  handle. The answer of an ECDH stays in Rust.
- **Test mode** (the feature `test-mode`) makes random bytes from a seed and keys
  from bytes. `tests/release.rs` checks the symbols of a build without it.

### Declaring and linking

A module copies `cryp.blood` (`scripts/sync-cryp.sh`, as sync-sjson does; `--check`
runs in `crypto-seam/tests/copies.rs`). The functions are an `extern service Vc`,
so what calls cryptography says `needs { m.cryp.Vc }`, exports too.

- **Alone** (harness, `blood test`): `package.blood` has
  `ffi: Ffi { symbols: ["vb_<m>_*", "vc_*"], macos: Link { lib_dirs: ["crypto"],
  libs: ["vulti_crypto"] } }`. Blood takes no path outside the package, so the
  package has a `.tbd`, a text that names the symbols; the library is
  `target/crypto/libvulti_crypto.dylib` (`crypto-seam/build.sh`). `blood test`
  needs `BLOOD_TEST_VM=1` and `DYLD_LIBRARY_PATH=<repo>/target/crypto`.
- **In an app** (`scripts/build-apple.sh`): `--emit staticlib` refuses a `Link`. The
  one package has `symbols: ["vb_*", "vc_*"]` and no `Link`, is built with
  `--rt-prefix` as now, and leaves `vc_*` undefined for the app to link. Tried with
  a small module, not with these four; the script is not changed.
- The app must link **one** Rust runtime: make `vc-crypto` a dependency of
  `vulti-ffi` (its rlib) and do not link a second static library. Then it is also
  built with Vulti's own Cargo.lock, which matters (section 6).

### What a call costs

Median of 9 runs of 1,000,000 calls, Apple M5 Max, a busy machine.

| Call | From Blood | From Rust, by pointer |
|---|---|---|
| an empty loop | 0.16 ns | |
| `vc_version` (the cheapest: crossing alone) | 1.03 ns | 1.04 ns |
| `vc_release` of no handle (arguments, guard, table) | 7.28 ns | 7.29 ns |
| `vc_sha256_update` of nothing, by a handle | | 13.14 ns |
| `vc_sha256_new` and release | | 245.71 ns |

### What was tested

`cargo test -p vc-crypto --features test-mode`: known answers 10, misuse 9,
release 1, threads 1, copies 1; 0 failed. The vectors and where each comes from
are in `tests/known_answers.rs` (FIPS 180-2, RFC 4231, RFC 5869, RFC 9380 and
draft-arciszewski-xchacha-03, as the crates' own tests have them, and vulti-core's
own `known_answers.json`). Threads:
24,000 rounds on 8 threads with handles released under running calls; none gave
anything but its result or `VC_BAD_HANDLE`, and none was left.

### What is not wiped

What this seam and the Blood modules make is wiped, measured by looking through the
whole memory of a process after a call (`crypto-seam/kit/wipe.c`; each scan first
finds a planted copy). What stays is on the stack, or in the crates below:

- a file key's hex digits, at one place on the stack after a seal;
- the 32-byte answer and key that `blind_slot` and `derive_input` return by value
  (read in vulti-core, and the same without this seam);
- HMAC and HKDF states, and libcrux's expanded keys, which their crates do not wipe;
- Blood's memory after a trap, which skips `defer`.

## 3. The four modules

| Module | Rust | Blood | Vectors | Random cases | Mismatches | Opened by the other side |
|---|---|---|---|---|---|---|
| blob | 130 (83) | 96 (64) | 333 | 5,000 | 0 | 400 and 400 |
| share | 153 (98) | 135 (93) | 432 | 5,000 | 0 | 600 and 600 |
| device | 159 (109) | 222 (156) | 532 | 5,000 | 0 | 300 and 300 |
| vaults | 231 (159) | 231 (157), and 272 for text, tables and base32 | 423 | 5,000 | 0 | 300 and 300 |

Lines, and in brackets those that are code. The glue (`seam.blood`) is 62, 113,
106 and 118 lines of code; the wrappers, shared, 167. `device.blood` is longer than
its Rust because it holds what `quick.rs` decides for it.

Vectors ran three ways: Rust called directly, Rust through its C exports, Blood.
With a seed both sides seal to the same bytes. Interoperability is with the
system's random bytes. Vaults: 6,672,384 names, each character of Unicode in six
places, are normalised as Rust does.

Wipes: 0 copies off the stack, for each module's plaintexts, keys and answers, on
success and on refusal, short, long and with escapes.

One fault of the port was found by the harness and fixed: `vb_device_quick_view`
trapped on every view that was not empty (`slice_mut` takes an end, not a length).

Hardening is in each module's HARDENING.md.

### Time (Rust and Blood through C; median of 60 runs, second of two rounds)

| Case | Rust µs | Blood µs | Ratio |
|---|---|---|---|
| blob: seal, open 1 KB | 8.7, 5.9 | 10.5, 7.6 | 1.20, 1.30 |
| blob: seal, open 1 MB | 6,480, 5,882 | 6,195, 6,003 | 0.96, 1.02 |
| blob: folder_path | 0.32 | 2.25 | **6.95** |
| share: seal, open 100 KB | 527, 494 | 510, 542 | 0.97, 1.10 |
| share: note seal, open | 295, 202 | 323, 220 | 1.09, 1.09 |
| share: digest of 200 | 245 | 235 | 0.96 |
| device: quick_view, changed_since of 200 | 271, 152 | 218, 110 | 0.80, 0.72 |
| vaults: derive | 171 | 187 | 1.09 |
| vaults: seal, open 200 KB, with derive | 682, 639 | 571, 643 | 0.84, 1.01 |
| vaults: normalize, split_qr | 0.35, 0.64 | 2.27, 2.50 | **6.46, 3.90** |

The machine was busy (load 80 to 150 on 18 cores), so differences under about 20%
say nothing. The calls of a microsecond or two are 4 to 7 times slower, 2 µs each:
by PHASES.md's gate they fail. Everything with cryptography in it is the same.

## 4. The larger modules

### What the seam lacks

| For | New | Notes |
|---|---|---|
| quick | nothing | |
| ssh | `r`, `s` from DER | |
| passkey | make a key, its public point, sign | the key's bytes cross, as the entry stores them |
| activity | `seal3::seal`; a random hybrid public key | both public in vulti-core |
| activity, sync, backup | a **session handle** for `UnlockedVault`, with: open a record, seal a body with the author's tag, open one, open a seal, a derived key as a handle, sign a retirement, owns, open the decoy | |
| sync | verify a retirement batch | |

**A decision is needed first.** Most of the session's functions are `pub(crate)`
(`seal_exact`, `seal_authored`, `open_authored`, `open_sealed`, `derived_key`,
`sign_retirement`, `open_record_cached`), and `Batch::verify` is private.
`crypto-seam` cannot call them, and writing them again there would be a new
construction. Vulti must open them: visibility only, for example a `seam` module
behind a feature. That is a change to `vault.rs` and `sync.rs`, so it is the
owner's.

The session's cache of opened records keeps `Entry` in Rust. When sync moves, the
opened entries live in Blood, and either the cache moves with them or every unlock
opens every record twice. It should move: one place to wipe.

### Order

1. **ssh** (307 lines of code): parsing only, no secret.
2. **passkey** (345): small; adds ECDSA.
3. **quick** (901): the seam is ready. Most of the work is its JSON (`Credential`,
   `NamedCred`, `QuickItem`) and the public suffix list, which Blood is still given
   from outside as DOMAINS.
4. The session handle, and vulti-core opened for it.
5. **backup** (206): the first and smallest user of the session. It holds a
   `VaultLog`, whose JSON must be read, so the log's type comes here.
6. **sync** (1,344): the log, deltas and sketches first (hashes only), then
   reconcile, which needs merge (ported).
7. **activity** (641): last, as it calls sync's reconcile.

### Types defined once

| Type | Where | Used by |
|---|---|---|
| `Entry`, `FileRef`, `Item`, `Totp`, `Passkey`, `PastPassword`, `SecondFactor` | `blood/merge/entry.blood`, copied by `sync-cryp.sh` | device; quick, passkey, sync, activity |
| `normalize_host`, `clean_alt_hosts`, `Domain` | `blood/merge/quick.blood`, copied; to move to `blood/quick` when it exists | device; quick, passkey, sync, activity |
| `VaultPublic` (four texts, checked in Rust) | new, with backup | backup, sync, activity |
| `VaultLog`, `Batch`, `Delta`, `Summary` | `blood/sync`, begun with backup | backup, activity |
| `Error` of the seam | `blood/cryp` | all |

Three copies of `Entry` in one app are three sets of code. The combined package of
build-apple.sh keeps each module's namespace, so before quick is ported it should
let modules share one.

### What cannot move before phase 7

Tier 4 as it is: 4,735 lines (vault 932, emergency 759, pairing 747, sharing 463,
frost 325, cosign 287, group 235, seal3 230, vault3 207, pq_share 156, unlock 124,
pq_identity 121, seal 118, rng 31), but for 153 in vault.rs (labels, note lines,
alternate sites) that reports/archive/early/phase-7/vault-side.md finds could.

From tier 3, by estimate, 60 to 90 lines: batch verification and signing in sync, the
sealed halves in activity, the two sealed ends of backup. They stay because they are
calls of tier 4, not because Blood lacks something. So nearly all of the 6,033 lines of
tier 3 can be Blood in phase 6, and 673 are. The session handle adds Rust of its own to
the seam, not estimated.

`reports/archive/early/phase-7/` advises that tier 4 does not move at 0.0.22 at all. Then this
seam is not a step on the way but the final boundary, and is built to be one.

## 5. Needs the owner and a cryptographer

Nothing here was changed.

1. **Vault names depend on a Unicode version.** `normalize_vault_name` lower-cases
   with the standard library's tables, and the result is hashed into the slot's place
   and key. A compiler with newer tables could move a slot, and the vault would look
   gone. Nor is there NFC: `é` typed as one character or as two are two vaults, and
   keyboards differ. A fix needs a migration.
2. **Notes and share packages share a label.** `UnsyncedNote` is sealed with
   `vulti/share/v1`, as a share package is; only a field in the JSON tells them
   apart. No misuse was found. A label of its own would need both read for a time.
3. **Decoy slots end at 32 buckets.** `decoy` makes blobs of 4 KB to 128 KB. A vault
   whose state is larger cannot be taken for a decoy.
4. **`vc_hkdf_tag` gives any label's output as bytes**, a key's too if a caller asks
   for it. The labels are constants in Blood; a stricter seam would know them.
5. **`p256` takes compact points** (33 bytes starting with 5) wherever a public key
   is read, as Vulti does today. Harmless as far as was seen; not documented.
6. **Copies on the stack** of derived keys (section 2), in `quick.rs`.

For other modules' owners:

- `vulti-ffi`'s `DeviceEntryNote` has no `alt_hosts`: a locked device does not find a
  login on its alternate sites after a device package (blood/device/HARDENING.md).
- `Entry`, `Totp` and `Item` have a `Debug` that prints passwords and secrets
  (`vault.rs`, `totp.rs`, `item.rs`; the branches `harden-totp` and that of blood/item
  fix `Totp` and `Item`, and `Entry` is open).

## 6. The versions under the cryptography

This repository's Cargo.lock is not Vulti's. Since phase 0 it has newer patch
versions of six crates that the ciphers and curves use: ecdsa 0.17.1 (Vulti
0.17.0), crypto-bigint 0.7.12 (0.7.11), ctutils 0.4.9 (0.4.8), cpufeatures 0.3.2
(0.3.1), hybrid-array 0.4.16 (0.4.15), block-buffer 0.12.3 (0.12.1). The rule is
Vulti's versions. The seam's tests and the harnesses were run again in a copy set to
Vulti's six versions, with the same results: 0 failed, 0 mismatches. The lock itself is shared by
every harness and was left alone: the coordinator should set it. A library that
ships must be built with Vulti's lock.
