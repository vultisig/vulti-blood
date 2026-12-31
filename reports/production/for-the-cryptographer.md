# For the cryptographer

What you need to review the Blood port of Vulti's core (sections 1 to 10), and what the Blood apps do with keys that the released apps do not (section 11). Written 30 December 2026 on branch `vulti-wip/review-verification`. Nobody with cryptographic training has reviewed any of this. Nothing here ships.

How to read the evidence columns:

- **file** means a results file or log is in the repository at the path given.
- **reported** means a report states the number and no results file was found behind it.
- All counts are from Blood 0.0.22 on Linux x86-64 or macOS arm64 unless said. The apps are built with 0.0.25, and no crypto evidence has been rerun on it.

The Rust original is `vultisig/vulti` at `3f6bfc16` (`crates/vulti-core`). Line numbers for Rust are at that commit.

## 1. Where the arithmetic comes from

Four origins. This matters more than any table below.

| Origin | What | Where |
| --- | --- | --- |
| Blood's standard library, `std.crypto.*` | ChaCha20, Poly1305, ChaCha20-Poly1305, AES-GCM, SHA-1/2/3, SHAKE, HMAC, HKDF, PBKDF2, BLAKE2s, X25519, Ed25519, and the `ct_*` helpers | Not in this repository. Upstream calls it pre-alpha and unaudited. It was called here, not read, and has no known-answer vectors of its own here. |
| Written by hand in Blood, by AI agents | HChaCha20 and the XChaCha nonce split; ML-KEM-768; ML-DSA-65; P-256 and P-384 field, scalar, point, ECDSA, hash-to-curve; Ed25519 field, scalar, point and verification; FROST; GF(2^8); Salsa20 and HSalsa20; every construction | `blood/{xchacha,mlkem,mldsa,p256,p384,frost,totp}`, `blood/net/nacl`, and the packages built on them |
| Rust, called from Blood | `crypto-seam/` exports `vc_*` functions (`seam/crypto.h`); keys stay on the Rust side | Used by `blood/{blob,share,device,vaults}` through `cryp.blood`. It builds `vulti-core` at `336499a3`, not `3f6bfc16`, with `hkdf 0.12.4`, `hmac 0.12.1`, `sha2 0.10.9`. Whether any `vc_*` call is live in an app library was not established. |
| Third-party Blood | Upstream Blood `pkg/tls` with a 218-line patch; bquic at `fe89e484`; a bit-sliced AES adapted from Blood's standard library | `blood/net/tls`, `blood/net/iroh/quic`. `blood/net/tls` has its own P-256, P-384 and RSA verification, separate from `blood/p256` and `blood/p384`. |

The original primitives are RustCrypto (`chacha20poly1305 0.10.1`, `chacha20 0.9.1`, `p256 0.14.0`, `p384 0.14.0`, `ecdsa 0.17.0`, `hkdf 0.13.0`, `hmac 0.13.0`, `sha2 0.11.3`), `curve25519-dalek 5.1.0`, `frost-ed25519 3.0.0`, and `libcrux-ml-kem` and `libcrux-ml-dsa 0.0.12`.

## 2. Primitives

| Primitive | Blood code | Vectors | Differential against the Rust | Constant-time evidence |
| --- | --- | --- | --- | --- |
| XChaCha20-Poly1305, HChaCha20 | `blood/xchacha/xchacha.blood` (164 lines). Hand-written: HChaCha20 on 4-word SIMD rows, the nonce split. The rest is std. | Wycheproof, 280 cases (220 valid, 60 invalid), from the file inside the RustCrypto crate; plaintext 0 to 128 bytes: `verification/aead/evidence.log` (file). Draft and RFC 5869 vectors in `xchacha_tests.blood`, "typed from memory" and cross-checked. | 2,500,000 comparisons (reported, `reports/crypto/xchacha.md`) | arm64 disassembly read; valgrind taint on the copy in `blood/keys` (`harness-ct/results/`, file). std's ChaCha20 and Poly1305 watched, not read. |
| ChaCha20-Poly1305, 12-byte nonce | std only | none of its own | through the constructions only | not read |
| HKDF, HMAC, SHA-2, SHA-3, SHAKE | std only | RFC 5869 cases 1 to 3; RFC 6238 | HKDF 500,000; HMAC and HKDF 200,000 each (reported) | SHA-256 hardware path and Keccak permutation read; absorb and squeeze not |
| TOTP, GF(2^8) splitting | `blood/totp/totp.blood` | RFC 6238; 432 settings against Python's HMAC, every pair of pieces: `verification/algorithms/evidence.log` (file) | 5,000,000 cases a seed: `harness-totp/results/two-seeds.txt` (file) | source comments only; no taint run found |
| ML-KEM-768 | `blood/mlkem/` (written from scratch, not a transliteration of libcrux) | NIST ACVP: 25 key generations, 50 encapsulations, 52 decapsulations, 40 key checks (`verification/algorithms/evidence.log`, file); 167 of 167 in `harness-mlkem` (reported) | 18,560,000 comparisons (reported) | arm64 disassembly; valgrind taint (`harness-ct/results/*/mlkem-taint.txt`, file; 3 accepted); one Welch-t timing run (reported) |
| ML-DSA-65 | `blood/mldsa/`; wrapper `blood/pqid` | NIST ACVP: 25 key generations, 180 signatures, 30 verdicts; pre-hash and external-mu (105 each) excluded, the port has no such entry point. Wycheproof verification, 210 cases, 52 of them for the size of z (`evidence.log`, file) | key generation 50,000; signing 50,000; altered verifications 100,000; field 1,914,494 (reported) | arm64 disassembly; taint (file; 8 accepted). Verification is variable time. |
| P-256: ECDSA, ECDH, hash-to-curve | `blood/p256/` | FIPS 186-4 15; RFC 6979 2; RFC 9380 25; Wycheproof ECDSA 386, taken from the crate's files (reported). No Wycheproof ECDH set. | about 3,978,000 per back end (reported) | taint (file; 7 accepted) |
| P-384 | `blood/p384/` (a hand copy of P-256 with 6 limbs, then optimised) | FIPS 186-4 15; RFC 6979 2; Wycheproof ECDSA 407 (reported) | about 4,018,000 per back end (reported) | taint (file; 8 accepted) |
| Ed25519 group and verification, FROST | `blood/frost/`; `blood/sshroot/root.blood` | RFC 8032 tests 1 to 3 ("typed from memory", cross-checked against dalek); the RFC 9591 vector | 2,580,000 per back end, one seed (reported) | taint (file; 2 accepted) |
| Password KDF | PBKDF2-HMAC-SHA256, 2^20 iterations, through std: `blood/emergency/emergency.blood`, `blood/keys/pbkdf2.blood` | five published vectors (reported) | 2,020 cases (reported) | not read |

Not present in the core: Argon2, scrypt, X25519, AES, plain Ed25519 signing.

The primitive harnesses (`harness-{xchacha,mlkem,mldsa,p256,p384,frost,keys,pqid,passkey}`) have no stored results; their counts are in `reports/crypto/*.md` only. The construction harnesses (`harness-{seal,seal3,vault3,vault,shares,unlock,cosign,emergency,pairing,sshroot,quick,sync,actlog}`) have `results/` files.

What the vectors cannot see, by the repository's own tests: three faults were found that a differential or a vector set passes. The SSWU exceptional case in P-256 hash-to-curve, a second carry in the FROST field, and (found in this review) removing the bound check on z in ML-DSA verification, which the 402 NIST cases pass and the Wycheproof cases now catch.

## 3. Constructions

Each is a port of the named file of `vulti-core`. Code paths are under `blood/`.

| Construction | Code | In short | Points to look at |
| --- | --- | --- | --- |
| seal (v1) | `seal/seal.blood` from `seal.rs` | ECIES on P-256, HKDF-SHA256, ChaCha20-Poly1305 with a zero nonce under a single-use key | Several wipes do not reach the copy that holds the secret (`reports/crypto/seal.md`) |
| pq_share | `seal/pq_share.blood` | Shamir over the P-256 scalar field, no commitments | Its `check_ids` is a different algorithm from the other nine copies |
| seal3 | `seal3/seal3.blood` from `seal3.rs` | P-384 and ML-KEM-768 hybrid, HKDF over both secrets and the transcript, zero nonce | |
| vault3 | `vault3/vault3.blood` | A 32-byte `m` wrapped under a threshold P-384 point and `k`; all entry, retirement and author keys derived from `m` by HKDF labels | The derivation of P-384 scalars from `m` was not compared line by line |
| vault records | `vault/` | Records sealed to the entry key, HMAC compared with `ct_eq`; local seal by XChaCha with a random 24-byte nonce | |
| blind slots, blobs, device sealing | `vaults/`, `blob/`, `share/`, `device/` | All cryptography through the Rust seam | Pinned to older Rust revisions (`11be3688`, `336499a3`) |
| quick store | `quick/` | ECDH with a hash-to-curve point per name, HKDF, XChaCha over padded JSON | The app library draws all nonces and decoy bytes of a rebuild into one buffer first (`mac/blood-ffi/quick_calls.blood:882-925`); the Rust draws on demand |
| shares, unlock, cosign | `shares/`, `unlock/`, `cosign/` | Feldman dealings, DKG and reshare over three groups; threshold ECDH with proofs | Key shares stay on the stack after use; the modules assume an authenticated channel that is outside them |
| emergency keys | `emergency/emergency.blood` | PBKDF2 key, ChaCha20-Poly1305 with a random 12-byte nonce and 16-byte salt | An error from std's PBKDF2 or HKDF was ignored here and in the XChaCha copies, which would have left an all-zero key in use. Since `b5f57927` the port stops there, as the Rust does (`mac/blood-ffi/keys_stop.sh` shows it red before). When those calls can fail is not known without std's source. |
| pairing | `pairing/pairing.blood` from `pairing.rs` | QR offer, P-384 and ML-KEM-768, both sides sign with ECDSA P-256 and ML-DSA-65; session AEAD with a counter nonce | See section 6 |
| passkeys | `passkey/passkey.blood` | P-256, RFC 6979, counter always 0 | No WebAuthn vectors |
| SSH signing root | `sshroot/` | FROST with two parties, tweaked keys | Nonces are a linear type: a reuse does not compile. The 64 random bytes are the caller's. |

In `blood/net` (not used by the core's vault): TLS 1.3 with X25519MLKEM768, QUIC packet protection, WireGuard's Noise handshake written here, NaCl box with Salsa20 written here. QUIC is in no fuzzer and no app uses it yet.

## 4. Randomness and nonces

- Core packages draw from `getentropy(2)` in steps of at most 256 bytes (`blood/keys/rng.blood:25-58`, `blood/shares/rng.blood` and its eight copies). When it fails, the output is zeroed and the call fails; the Rust panics there.
- A second source, `std.sys.Random`, is used for file keys and nonces in `mac/blood-ffi/files.blood:60-67, 103-107` and in the shells. Its implementation is in Blood's standard library and was not read. What stands behind either source on Windows and Android was not traced.
- Nonce sites:
  - random 24 bytes for XChaCha: `quick/quick.blood:1035`, `vault/session.blood:464`, `keys/keys.blood:295`, `mac/blood-ffi/files.blood:105`, `mac/blood-ffi/slots.blood:366`;
  - random 12 bytes and a 16-byte salt: `emergency/emergency.blood:206-209, 567`;
  - counter, 4 zero bytes and a big-endian u64, one per direction: `pairing/pairing.blood:916-920`;
  - zero nonce under a one-time key: `seal`, `seal3`, `vault3`;
  - RFC 6979 for ECDSA; FROST nonces from 64 bytes the caller gives.
- The number of filler slots is `5 + (one random byte mod 7)` (`ui_app/core/stored.blood:137-139`), which is not uniform; the Swift app draws 5 to 11 uniformly.
- Read against the Rust, the order and kind of every draw in pairing, seal, seal3, vault3, vault and emergency match. The samplers inside the Rust crates were not read.

## 5. Constant time and wiping

Evidence:

- `harness-ct/`: valgrind taint, a static listing and a residue search for six primitive ports on two x86-64 baselines, results and accepted lists stored. The same for most constructions (`harness-*/results/taint-*.txt`).
- arm64: disassembly read by hand, one build each. No tool run. Nothing on real phone hardware.
- One statistical timing run, for ML-KEM.

What it found, which is the main thing to know:

- **The compiler undoes constant-time source.** Five recorded cases: the comparison of a secret key with the group order became a branch (P-256, P-384); hex encoding of a key became jumps in one build; the sign select of the inversion and the carries in FROST were turned into branches by LLVM. Each was mended with `black_box`, which the language does not promise (`reports/fork/black-box-list.md`, `mask-branches.md`). The evidence holds for one compiler, one build and one CPU baseline at a time.
- **Wipes are best effort.** LLVM once deleted a call to a wipe helper and once the call that overwrites the stack (`reports/fork/dropped-wipe.md`, `reports/crypto/unlock.md`). A trap skips `defer`. Registers are not cleared. Recorded as left on the stack: key shares, FROST root shares and nonces, the pairing's ephemeral scalar, the emergency key's shares (`reports/crypto/CLOSING.md`, "What is left behind"). Signing and ECDH run in a frame of their own that is then overwritten.
- **Registers.** Every wipe covers memory; none covers registers. After some calls, pieces of 8 bytes of a secret stay in processor registers until other code uses them. Seen on x86-64 and arm64 with Blood 0.0.27 after `enrollPart`, `openEnrollPart` and `newPqIdentitySeed`, and after `KeyShare.fromBytes` on arm64. The Rust was not measured. Measured by the watch and Wear session, not for this document.
- **A lent key share crosses the stack.** `std.hot` lends an object by moving it out of its slot by value, so even reading `deviceId` or `epoch` leaves the share's x and k on the stack; `mac.key`'s `of_key` then overwrites 8 KiB. Measured with and without that overwrite: `reports/production/watch-wear.md`, "Memory" (branch `vulti-wip/wear-production`).
- The residue searches (`residue_*.c`) open a file on the stack they are about to search, and can miss what was left there. `checks/wear/apart.py` on that branch mends this without changing the programs; so far only key, pairing and cosign have been run that way.
- Accepted as variable time by design: acceptance of keys, the RFC 6979 retry, rejection sampling in ML-KEM and ML-DSA, all verification and decoding.

## 6. Where the port differs from the Rust, and what was changed after porting

The owner's rule is that no primitive, format, derivation, nonce, parameter, key handling or random generation changes without a write-up. These are the places, with whether each was read against both sides for this document.

Differences since the first port:

| Difference | Blood | Rust | Read |
| --- | --- | --- | --- |
| A signature in DER is capped at 256 bytes | `pairing/pairing.blood:66, 667-670` | `pairing.rs:113, 132-135` | yes; the three providers found give at most 72 bytes |
| `Session.open` checks a 16-byte minimum itself | `pairing.blood:968` | `pairing.rs:729-745`, the AEAD refuses | yes; same result |
| The session key is held as bytes and copied to a wiped stack array per call | `pairing.blood:906-921` | holds a cipher object | yes |
| The ML-DSA key is expanded once per handshake step and held on the heap until release | `pairing.blood:153-175` | expands per call | yes |
| `power2round` and `decompose` expect a canonical coefficient; libcrux first normalizes a negative one. `use_hint` adds 1 where libcrux adds the hint. | `mldsa/field.blood:209, 225, 261` | `libcrux-ml-dsa` `arithmetic.rs` | yes; every call site passes canonical values and hints of 0 or 1 (`mldsa.blood:85, 155, 250, 381`), resting on the stated bound of `inv_ntt`. The harness entry `field_op` passes raw values. |
| `check_ek` tests each coefficient below 3329; libcrux compares a reserialized key | `mlkem/mlkem.blood:11-24` | `ind_cca.rs:135-151` | yes; a stored sweep of 3,162,113 keys agrees (`verification/cic/kem_key/evidence/compare.log`) |
| ML-DSA's eta sampler has no rejection branch | `mldsa/poly.blood` | libcrux | no |
| No randomness is an error, not a panic | section 4 | `rng.rs:27-29` | yes |
| FROST takes its 64 random bytes from the caller | `frost/frost.blood:124-131` | drawn inside | yes |
| The emergency passphrase minimum: the cores count code points; the Blood UI counted them too and now counts what a person sees as one character, as the Swift UI does (`ea3c3234`) | `ui_app/core/keys.blood:114-123` | `emergency.rs:100-102` | yes |
| Device identity, quick key and SSH keys are software keys in the Blood app, marked as stand-ins | `ui_app/core/device.blood:300-347` | hardware keys | yes |

Changes made on 28 to 30 December by another agent, the least reviewed part:

| Commit | Change | State |
| --- | --- | --- |
| `cd545c3b` | `Session.seal`: the check for an exhausted counter was moved before the AEAD call. The Rust encrypts, then fails on `checked_add` (`pairing.rs:713-727`). The caller sees the same result either way. | **Taken back** on the owner's word: `blood/pairing/pairing.blood` is again byte for byte the file of 28 December (`vulti-wip/review-core`, `1eccce94`); `harness-pairing` 10 of 10. The proofs that pinned the other order were regenerated. |
| `c00ddcc0` | The iroh relay client refuses a second login challenge before signing (`blood/net/iroh/relay/client.blood:163-166`) | Kept. In line with iroh-relay 1.7.0 as read by the author; a test exists (`relay_tests.blood:233`), no recorded run on the older source. On a signing path. |
| `cd545c3b`, `61852d39`, `c66496ca` | Slot storage: a read failure no longer counts as absent, a failed unlink is reported, a save is refused without the lock, fillers are topped up after an interrupted first save, the disk worker's accounting | No primitive or format. They change when key-share files are written and removed. Three of them have tests shown red before (`verification/red-before.sh`). |
| `83943d23` | A comment and a test bound for `reduce32` in ML-DSA | No code changed |
| `b5f57927` | Ten sources (`emergency.blood` and the XChaCha copies): a key derivation that fails now stops the program where it was ignored | In line with the Rust. The proofs that read those files stage the same text as before; their pins were updated, no certificate changed. |

No commit after 28 December touches xchacha, mlkem, p256, p384, frost, seal, seal3, shares, unlock, emergency, totp, keys, sshroot, passkey, cosign, quick, or the network's TLS, QUIC, WireGuard or NaCl code.

Changes before that, each with a report under `reports/crypto/<module>.md`: speed work on every primitive (NTT and reductions, safegcd inversion, fixed tables, windows), the constant-time and wipe mends of section 5, and two changes to where TLS and QUIC take the randomness for the ML-KEM key (`d666a5e9`, `f5d93955`), for which only the commit messages were found.

## 7. What the proofs show

`verification/` has 96 certificates from Blood's experimental prover. Read `verification/cic/README.md` first: one row for each, with what it is a proof of and what it assumes.

- They are of single functions or fragments, and of models written for the proof. None is of a whole algorithm, a key derivation, a MAC or an AEAD computation, and none shows that the port behaves as the Rust does.
- For the primitives they cover: the ML-KEM compress and decompress rounding at five widths, the 12-bit unpacking and the range test of `check_ek`; ML-DSA's Barrett and Montgomery reductions, `power2round`, `decompose`, `use_hint` and `make_hint` on stated ranges for gamma2 = 261,888; the scalar GF(2^8) multiply and inverse and the inner loop of the packed multiply; one HChaCha20 lane as a word model; the P-384 sign mask. Polynomial multiplication, encapsulation, signing and verification are open. There is no proof of any curve arithmetic.
- The prover does not check that a precondition can hold. The preconditions were read by hand; none is empty, several leave out the inputs where the port and the original differ, and the READMEs now say which.
- Ten patches of ours were applied to the prover. Seven change the code that writes the statement to be proved, and one the reading of a contract's text. The checker that accepts the certificates is unpatched, but it checks the proof of the statement it is given, not that the statement is what the code does. The patches have not been reviewed by the prover's authors (table in `verification/README.md`).
- The standard library proved against is that of the proof branch, not of the compiler that builds the product.

## 8. Fuzzing

One run on 27 and 28 December: 64 targets, 1,276,516,154 inputs, 29.9 core hours (reported in `reports/fuzz/status.md`; no logs per target were found). Seventeen targets reach the core's cryptography, the largest `unlock` at 34.9 million inputs and the smallest `record` at 0.5 million. The report itself says that is little for targets that take 100 to 1,700 inputs a second. No target is at the level of a primitive. Not fuzzed: emergency keys, the hidden picture key, QUIC, TLS after the handshake, arm64.

## 9. Copies

Blood has no way to share a file between packages, so each dependent package carries textual copies of the primitives: ML-KEM in five packages, ML-DSA in five, the P-256 files in up to fourteen, XChaCha in seven. Scripts keep them the same (`harness-*/sync-copies.sh --check`, `scripts/sync-cryp.sh`); a diff of the ML-KEM, ML-DSA, XChaCha, P-256, P-384 and FROST field files against their copies shows no differing code line today. Not covered by any script: P-384 against P-256, which are kept alike by hand, and the separate curves inside `blood/net/tls`.

## 10. What we would ask you first

1. Whether hand-written field and curve arithmetic in a pre-1.0 language, tested as in section 2, is a basis to go on from at all, or whether the primitives should come from a reviewed library through the seam.
2. The standard library's symmetric primitives and hashes: nothing here vouches for them.
3. The constant-time position of section 5: source that the compiler may undo, held in place by `black_box`, checked per build.
4. The zero-nonce constructions and the single-use of their keys, given where the randomness comes from (section 4).
5. The differences of section 6, most of all the narrower input domains in ML-DSA (`harness-mldsa/guards.sh` and `tests/domain.rs` now test that no public input leaves them; counts in `reports/review-2026-12-30/core.md`).
6. Whether secret pieces left in registers, and shares that cross the stack when lent, are acceptable (section 5).
7. What evidence you would want rerun on the compiler that builds the app before you read further.

## 11. What the Blood apps do with keys that the released apps do not

Written by the sessions that made these changes, kept here as they wrote it.

What the Blood apps do with keys that the released apps do not. Each is to be read by a person who does this for a living before a build goes to people;
nobody has yet. Nothing here changes a primitive, a format or a derivation that a released version reads.

### 11.1 The network's identity on Android: a new wrapping key

- **What it guards:** `tailcat.identity`, a node's private key and a pre-shared key (JSON, about 1 KB). Whoever has it is this device on the relay. It opens
  nothing of a vault.
- **The key:** `vulti-network` in AndroidKeyStore: AES, 256 bits, GCM, no padding, encrypt and decrypt, `randomizedEncryptionRequired` left on. No question
  to the person: the network runs before the vault is open. In the TEE, not asked for in a StrongBox, since it is read as the app starts.
- **The file:** `network.bin` in the no-backup folder: the keystore's own 12 random bytes of IV, the ciphertext, 16 bytes of tag. No additional data: the key
  has this one use. Written to `network.bin.tmp`, synced, renamed.
- **How often it seals:** when the network makes or changes the identity: a handful of times in a device's life, far from any limit of random IVs.
- **Where it fails:** a keystore that throws, or a file that does not open: this run has a new identity, or the old plain file's, and nothing is written over the old. The key gone from
  the keystore: the file can never be opened, and a new identity takes its place.
- **As the seed is kept:** the same construction as `identity-pq.bin` (`DeviceKeys.java`, `made` and `opened`), which came from the released app.
- **Code:** `android/ui_shell/java/com/vulti/blood/DeviceKeys.java`, `network` (twice). **Test:** `android/ui_shell/tests/network.sh`, with a keystore made up
  on JDK 17. Not seen on a phone.

**Asked:** is additional data wanted (the alias, a version)? Is a level below the TEE (`SECURITY_LEVEL_SOFTWARE`) to be refused here, where the app now
only says so for its own keys?

### 11.2 The same on Windows and Linux: no new key

- **Windows:** DPAPI for this account, as the ML-DSA seed is (`windows/ui_shell/keys_win.blood`, on the Windows session's branch), with its own entropy text
  (`vulti/secret/v1\0tailcat.identity`). Whatever runs as this person can open it.
- **Windows, names alone (30 December):** the two keys in Windows' own store are named by the app's id, so that no two of our apps on one account share or remove them; provider, type, protection and use are as they were.
- **Linux:** an item of the system's keyring (Secret Service), beside the seed (`linux/ui_shell/on_linux/identity_linux.blood`). Whatever runs as this person can
  read it while the keyring is open.

### 11.3 One-device vaults: the backup and the picture are the whole vault

The owner's decisions 81 and 83, 30 December. **The released apps do not have this.** Design, alternatives and what was
run: `reports/design/backup-carries-a-share.md`. Code: `mac/blood-ffi/picture_backup.blood`, `emergency.blood`
(`pair_from_boxes`), `opening.blood` (`vb_mac_restore_with_picture`), `activity.blood`
(`vb_mac_unlocked_vault_backup_header_with_keys`).

A one-device vault is shared 2 of 3: the device (1), a code on paper under a passphrase (4), a picture (5). The picture
holds a random 128-bit key `K`, not a share; share 5 lies sealed under `K` on the device and in the code. Released: a new
device needs the backup, the code, its passphrase and the picture. Here a new vault has no code. Share 4 is sealed under
`K` too, and both boxes stand in the public part of every backup:

    {"p3": .., "wrapped_m": "..", "keys": ["<share 4>", "<share 5>"]}
    box = 4 (1) || nonce (12) || ChaCha20-Poly1305(HKDF-SHA256(K, "vulti/emergency/key/v2"), nonce,
          epoch || s || k_s || r_s, AAD "vulti/emergency/key/v2" || share's number || 4) || tag

The box is the released core's (`HiddenKey::seal`), byte for byte its form. New is what is sealed (share 4 also), where it
lies, and what follows from it.

**What then protects the vault:**

| Someone has | They get |
|---|---|
| the backup | nothing to guess but `K`, 128 random bits |
| the picture | nothing |
| **the backup and the picture** | **the vault**: no device, no passphrase, no approval |
| the device, past its lock, and the picture | the vault, as in the released apps |

**It cannot be revoked.** `P` and `m` do not change with new keys, so an old backup's boxes and its old picture open any
later backup of the vault too (run). In the released apps the same holds for an old code and an old picture.

**A lost picture is a lost vault, with the device in hand.** No second share is left. The owner knows it (decision 83).

**What changes in a file or in the handling of a key** (all of decisions 81 and 83; the app's half: `blood/ui_app/core/alone_key.blood`):

| Where | Before | Now |
|---|---|---|
| a backup's public part | `p3`, `wrapped_m` | and `keys`: both boxes. Version 2 as before; released readers pass over it |
| the vault's slot and its decoy's, inside their seal | share 5's box, with the device's key share | and `"alone":{"four":"<share 4's box>","seen":<time>}`, the same in both. Gone at the next key change |
| `main/alone.bin`, in the clear | | a copy of `main/vault.bin`: a vault here has no code. A decoy's "Make a new key" writes it too, so that it does not tell which of the two did |
| share 4 | shown once as a code under a passphrase | never shown or written, but in its box; in memory while the vault is open, as before |
| a new device | code and picture | the picture opens both boxes, and shares 4 and 5 open the vault and deal new ones at the next epoch |
| the picture's key as read back | ended after the check | is held until the first backup is saved, to prove that it opens |

A slot and a backup of before open here, and one of these opens in the core of before, with the code and the picture (run, both ways).

**An older build drops the box.** It writes the slot without the fields it does not know (run with the core of before; read, not run, in the
released Mac app's `Storage.swift`, `save`). The vault has no code, so its later backups would open for nobody. What the app does without a change of format: it
finds at the next opening that `alone.bin` is there and the box is not, refuses to make a backup, says why, and asks for a new key. The
picture shown again cannot mend it: device and picture give shares 1 and 5, and sealing share 4 needs share 4. Backups that the
older build itself writes meanwhile are not stopped by anything.

**The proper mend is a mark that older builds cannot pass over**, and it is not made. A new `"v"` in the slot is not one: neither the
released Mac app (`Storage.swift`, `load`) nor the core here (`load_from`) reads it. What stops both is a field they
need: the key share under another name (`"share2"` in the place of `"share"`) for such a vault. They then refuse to open it, and so never
write it. The price: whoever goes back to an older build cannot open that vault there at all. It changes the slot's
format, so it waits for this reader and the owner. Read, not run.

**What the decoy's silence costs.** `alone.bin` cannot say whether the vault or its decoy made the new key, or it would tell the decoy. The vault
finds out inside the seal: the decoy's own box is marked there. If that decoy lies beside a vault that still has a code, and an older build then
drops the mark from the decoy's slot, the vault takes itself for one that lost its box: it refuses backups and asks for a new key, though its
code still works. Nothing is lost by it. For the same reason the locked screen of every one-device vault is to offer a way in with a code,
also where there is none. Both accepted by the coordinator, 30 December.

The first backup's mark (`"backup"` in the slot: when, and what the vault held) goes to the decoy's slot as well, in the same round of writes. Both
ask for their first backup, or neither: a page that a device in use shows in one of the two alone would tell which was opened.

**We ask:**

1. Is 128 bits in a picture, beside a file meant for a cloud folder, enough as the only thing between them and the vault?
   The reader that finds `K` in a picture is open source, and every picture in an account can be tried.
2. Two plaintexts under one key derived from `K`, with random 12-byte nonces and the share's number in the AAD. Today one.
3. The boxes are read before anything vouches for them. The header's seal covers the public part, but opens last. A
   changed box can only fail, as far as we see; ChaCha20-Poly1305 does not commit to its key.
4. Should "Make a new key" also give the vault a new `m`, so that old pairs stop to open new backups?
5. The decoy's backup carries the same boxes, since the decoy lies under the same threshold key. Whoever is made to open
   it with the real picture gives away what opens the real backup.

**Run** (Linux x86-64, compiler 0.0.22, both back ends): `checks/picture-backup/run.py`, 20 checks, and ten broken copies of
the library, each caught; the unchanged cores of 26.6 to 26.9 open such a backup with the code and the picture; the search
of memory, after each call and with freed blocks held, finds nothing that is not allowed. **Not run:** the compiler the apps
ship with, arm64, the apps' screens on a device. The app's storage half: `checks/picture-backup/app-core/run.sh`, sixteen tests, the
disk refusing at each write of a new key and of a first vault among them, and 30 broken copies. Nobody outside has read it.

### 11.4 This device's keys in a TPM, on Linux: written, and OFF

`const TPM` is false in `linux/ui_shell/on_linux/keys_linux.blood`, and a release build that is told to set it stops. It waits for your reading: `reports/linux/tpm.md` has what to look at and what was run.

- **Made in the TPM:** a P-256 key that agrees (the quick key) and one that signs (the identity), both under TCG's standard storage key, with the templates and the commands of the released app.
- **Kept, in the keyring:** each key's public part, and its private part as the TPM encrypted it: of use in that TPM alone.
- **Not in the TPM:** the identity's ML-DSA seed, 32 bytes. It stays a software key in the keyring, since a TPM of today has no ML-DSA.
- **Not kept out by it:** another program of the same account, which can use the keys though not copy them. The person's check is the app's, not the TPM's.

## Where to read

`reports/crypto/CLOSING.md`; `reports/crypto/{xchacha,mlkem,mldsa,p256,p384,frost,keys,pairing,seal}.md`; `reports/crypto/linux-ct-primitives.md`, `linux-and-acvp.md`, `copies-review.md`; `reports/fork/{black-box-list,mask-branches,dropped-wipe}.md`; `reports/fuzz/status.md`; `reports/review-2026-12-30/{core,secure,net,verification,verification-fixes}.md`; `verification/README.md`, `verification/cic/README.md`, `verification/{algorithms,aead}/README.md` with their `evidence.log`; `seam/crypto.h`; `harness-ct/`.

## Not checked for this document

- Nothing was run for it except what `verification-fixes.md` records. Counts marked reported are the repository's own.
- The standard library, the Rust crates' samplers, the upstream sources of iroh, Go's tailcat and wireguard-go.
- The network code's nonce and key sites.
- The commits before 28 December, beyond their subjects and the two that were read (`02dcfbbf`, `307eae15`).
- The platform key layers of Android, iOS, Windows, Linux and the watches.
