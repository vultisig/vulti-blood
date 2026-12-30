# Review: the ports of the Rust core and the Mac library

2026-12-30. `blood/` outside `ui_app`, `ui_shell` and `net`, and `mac/blood-ffi`: every change from 7ce496e4 to c513f7a1, and what main added while this was written, to 1c5f29b3. Linux x86-64, compiler 0.0.22, both back ends.

**Nothing in the core is broken.** The two days' 728 commits touch the ports and the library in three places, all read whole: 3176bdf2 (the public suffix table), 721e12be (one JSON reader for the app), cd545c3b (one check in `blood/pairing`). `blood/apple_glass` is new and is no core.

**Since c513f7a1** (83943d23): six copies of ML-DSA's `field.blood` differ in one COMMENT, the lower bound of `reduce32`, -6283009 where it said -6283008. The new one is right (at -2143289344, by hand and by its test), and the test's wider bound is therefore no weakening: 18 of 18 pass. No code moved: **the library built from 1c5f29b3 is that of c513f7a1 byte for byte** (sha256 `260e631dcec2f9b1`), so all below holds for it. `blood/i18n/pack.py` also checks a language pack before it ships; read, not run.

## Findings, most severe first

1. **The apps ship by 0.0.25; nothing here was tested on it.** `mac/blood-ffi/build.sh:35` takes 0.0.22 and 0.0.23 and refuses 0.0.25 unless `VB_BLOOD` is set, its comment (`:33`) and the README's badge still say 0.0.22, and `verification/` pins 0.0.22. `blood/ui_app/workspace.sh:17` builds by 0.0.25. This session has no access to vultisig/blood, so every figure below is 0.0.22's. Not new in these two days, but it is the largest gap. Someone with the compiler should run the 24 parts, `residue.sh` and `threads.sh` on it.
2. **Nonce handling was touched** (`blood/pairing/pairing.blood:953`, cd545c3b). `Session.seal` refuses at counter 2^64-1 before it encrypts; the Rust (`pairing.rs:725`) encrypts, then refuses. Before, Blood did as the Rust. Error, counter and later calls are the same, and the ciphertext never left in either.
   It is harmless and arguably better, but it is a change in a frozen port that the owner's rule wants named and allowed. `verification/cic/pair_port/README.md:17` says so openly; the commit's title ("guard pairing exhaustion") reads as if a fault had been mended.
3. **`siteLabels` is about 9 % slower** (3176bdf2): 0.98 of the Rust's time, was 0.90, three runs each, no overlap; `normalizeHost` and `siteLabels` take 6 to 7 % more instructions. A name is looked for among about five by length, not by one look in an index. A letter opened (a view and `siteLabels` of 634 rows) 0.55, was 0.50. Still under the Rust, and it buys 57 KB. The commit gives the size and not this cost.
4. **`verification/build-seam.sh` does not run on Linux.** It copies `crypto-seam` without `blood/`, and `crypto-seam/build.sh` then fails at its `cp` into `blood/*/crypto/`. Built in a whole checkout the same tests pass (below).
5. **`verification/check-evidence.py` stops with `IsADirectoryError`** in any checkout where a port was built, as it reads the ignored `.blood` folders as files. In a fresh checkout it passes.
6. **`blood/apple_glass/views.blood`, small:** for each drawn frame it asks Objective-C for its classes, its selectors and every window anew (`surface`, `sync`); the Mac's window is found by its title, "Vulti" (in `surface`), so a build whose main window is called otherwise loses the glass without a word. No secret, key, frame or parser in it. Read only: nothing here can run it.

## Correctness

| What | Result |
|---|---|
| The library against the Rust, all 24 parts (the 25th list, `threads`, has no cases), two seeds, both back ends | **7,120,312 cases, 0 wrong**, 0 traps |
| The new suffix table against the old one: every rule, each with labels before it, letters cut, added and changed, capitals, and 200,000 made-up texts, through `normalizeHost`, `siteOfLogin`, `siteLabels` | **693,298 names, three calls each, the same bytes** |
| `table.py` over `list.blood`, which did not change | `table.blood` byte for byte |
| `harness-pairing`, with the counters set near their end (20,000 cases) | 10 tests, all pass |
| Broken copies: `seal` (2), `open` (1), the new suffix table (2 made for this) | 5 of 5 caught |
| `residue.sh`: the memory searched after each kind of call, and the search over all 335 calls with freed blocks held | nothing left that is not allowed |
| Every `harness-*/sync-copies.sh --check` | clean |
| Files that `gather.py --app` takes for one another | the same code but for the namespace; it leaves out only a file whose code is equal, and the library is not built so |

**Red now and green before: nothing.** The one test changed (`blood/psl/psl_tests.blood:27`) follows the table's new form and still asks for all 10,502 names. None was deleted, skipped or weakened in the area.

**Primitives, formats, derivations, nonces, parameters, keys, random generation:** finding 2, and nothing else. No wipe was removed.

**`proven-wipes` and `new-login`: not merged**, neither as branches nor by their content. They are on hold as written in `reports/mac/status.md`.

## Speed

`mac/differential/speed.sh`, 89 rows, three runs of each commit in turns, the median, one quiet machine. At or under 1.00 of the Rust: 87 of 89, as before.

| Over 1.00 | 7ce496e4 | c513f7a1 | |
|---|--:|--:|---|
| `HiddenPicture.hide` | 1.14 | 1.18 | its code did not change; runs 1.10 to 1.15 and 1.14 to 1.20 |
| `EmergencyKey.fromPicture` | 1.04 | 1.07 | the same; 1.01 to 1.04 and 1.01 to 1.11 |

`reports/mac/step7/picture-speed.patch` is for both and still waits. `newLogin`, 1.23 on a Mac, is 0.77 here. No other row moved by more than its runs differ, but finding 3's.

## Size

The library as a shared one, its calls alone, unused parts left out, stripped: **6,205,240 bytes**, was 6,262,584: 57,344 less, all of it the suffix table. The Rust's is 8,447,976 (measured 27 December). Clang 6,258,488.

The two commits' own figure, 66,048 bytes each off the Mac program, was **not reproduced**: that program needs the toolkit in vultisig/blood.

## Re-use

721e12be is what was wanted: seven copies of one JSON reader and two of one text file become one in the app. The library could take the same list; it does not yet. `apple_glass` is one package for Mac and iOS.

## Docs

`verification/README.md` is careful about what it proves. Tried here:

- "727 ordinary tests passed across 48 core packages": **reproduced**, 727 of 727, the five packages that need the crypto seam with it built by hand. One picture test needs more than the 30 s limit on this machine.
- The hashes of sources and receipts, "45 bundles, 234 contract checks, 3320 goals, 66 derived theorems": the check passes in a fresh checkout. That compares files; **it does not check a proof**.
- The 14 folders of tests laid over the ports: all pass.
- **Not reproduced:** every proof and its replay, the finite models and the known-answer suites (NIST, Wycheproof). Their scripts fetch upstream Blood, which this session may not read, and ask for the build #609f4152.

`reports/mac/speed.md`, `memory-size.md` and `status.md` do not know of the smaller table.

## Not checked

0.0.23 and 0.0.25; macOS, arm64; the app built from these ports, its size and its tests; `threads.sh`; the other broken copies of `mac/blood-ffi/broken` (584 in all, 5 run here); memory at 10,000 logins; the sync, vault and other harnesses, whose ports did not change.

# Added later the same day

On `vulti-wip/review-core`, compiler 0.0.22, Linux x86-64. Finding 2 is settled by decision 69; the stored results of all above are in `core-0.0.22/`.

## For the cryptographer: the last number of a pairing session

`Session.seal` numbers its messages from 0; the number is the ChaCha20-Poly1305 nonce, and no message is ever sent under 2^64-1.

| | at 2^64-1 |
|---|---|
| The Rust (`pairing.rs:672-685`), and Blood again since 1eccce94 | encrypts, then refuses, drops the ciphertext, does not count on |
| Blood from cd545c3b to 1eccce94 | refuses, then nothing |

The caller sees the same in both: `Malformed`, the counter where it was, the same again on each later call. No ciphertext under that number ever leaves. **The earlier refusal is the safer order:** in the other, each further call encrypts another plaintext under the one nonce, and only the drop of the result keeps the two apart. It needs 2^64 messages in one session. The port does what the Rust does, by the owner's word; to change it, change both.

`blood/pairing/pairing.blood` is byte for byte that of 7ce496e4; `harness-pairing` 10 of 10, counters at their end among them. What stated the other order, for the verification session to reword: `README.md:42`, `verification/README.md:37`, `verification/cic/history` (`README.md:23,37`, `stage.py`), `verification/cic/pair_port` (`README.md:17`, `blood.json`, `projections.blood`), the hashes in `inputs.json`. `exhaustion_tests.blood` passes in both orders.

## Would a test miss a deleted check?

`checks/deleted/run.py` takes out each refusing check of five ports, one condition at a time, and runs the port's harness against the Rust at 5 to 10 % of its counts. 150 deletions.

| | deleted | noticed at first | noticed now |
|---|--:|--:|--:|
| ML-DSA | 21 | 17 | 18 |
| ML-KEM | 22 | 15 | 15 |
| P-256 | 44 | 33 | 33 |
| P-384 | 39 | 30 | 30 |
| FROST | 24 | 14 | 20 |

**The z bound of ML-DSA's verify** (`mldsa.blood:332`), which 402 NIST cases do not miss: our harness does. It compares which check refused, not only that one did.

**Gaps found and closed**, each now with a case that fails without the check:

- ML-DSA, a hint count above omega (`poly.blood:737`). Without the check the port reads past the end of the signature, or **accepts** Wycheproof's tcId 160. It is there in the shipped port. Now: 1,200 such hints, and Wycheproof's 210 cases through both sides.
- FROST: a signer twice, a share of l or more, a signer without a known verifying share, and three checks of the moved keys.

**Left, and why no test can or need tell** (34):

- Made twice, the other one refuses: lengths in ML-KEM (`:54`, `:83`, `:120`), DER lengths (`ecdsa.blood:232,256`; P-384 `:235,259`), `h2c.blood:49`, FROST `:191` and `:434` (a share not found).
- Cannot happen: the identity after a multiplication by a scalar that is not 0, the result of a function that wipes and gives 0, FROST's identity commitment, a nonce that gives r = 0, 814 refused attempts at signing. In `verify`, the identity's x reads as 0, which r is not.
- No caller: an empty digest (P-256, P-384: every caller hashes first; the harness's Rust side refuses it by a line of ours), ML-DSA's `sign_internal` with a wrong length.

## Do the callers stay in the domain of the proofs?

The proofs of `power2round`, `decompose`, `use_hint` and `check_ek` leave out inputs where libcrux may answer otherwise. **No input at a public entry takes them there, and no difference was found.**

| Function | Domain | By the code | By running |
|---|---|---|---|
| `power2round` | 0 to q-1 | one caller, on `freeze`'s result | all 8,380,417 residues right |
| `decompose` | 0 to q-1 | two callers and `use_hint`, each after `caddq` of a transform's result in (-q, q) | the same |
| `use_hint` | hint 0 or 1 | the only writer of the hint sets 1, or clears | the same, both hints |
| `check_ek` | all | compares each coefficient with q; libcrux decodes, reduces and encodes again: the same for all 4,096 values | every value at every one of 768 places, 3,148,032 keys, both of libcrux's back ends |

Against the Rust, 0 differences: 100,000 verifications with keys and signatures of any bytes (3,322 accepted, 16,605 malformed hints, 6,340 beyond the z bound, 73,733 mismatches), 20,000 signatures by signing keys of any bytes (s1, s2 outside eta, any t0: the same bytes), ML-KEM as before with 100,000 malformed encapsulation keys, 100,000 damaged ciphertexts and 10,000 random decapsulation keys. `harness-mldsa/guards.sh` runs all of ML-DSA's tests on a copy that stops when one of the three is called outside its domain: 16 of 16 pass; four copies that do leave it are caught.

## Swallowed errors

Eleven calls of PBKDF2 and HKDF had `catch { _ => {} }`: two in `blood/emergency`, one in `xchacha.blood` and its eight copies. The Rust has `expect` for HKDF, and its PBKDF2 has no error. **None can fail:** 32 bytes is within both limits, and the count is 1 to 2^24. Had one failed, the key would have been zeros. All stop now. `mac/blood-ffi/keys_stop.sh` puts a failing call in each place: before, 11 of 11 went on; now 11 of 11 stop. `mac/blood-ffi/parts_c384.blood:8` has the same form for a public point that is always valid; left.

The library with these changes and decision 69 (b5f57927): 24 parts, two seeds, both back ends, **7,120,312 cases, 0 wrong**; `residue.sh` clean; `harness-xchacha` 6 of 6, `harness-emergency` 9 of 9; 6,205,240 bytes, as before. Speed not measured again.

## std.crypto by itself

`checks/std-crypto/run.py`: Wycheproof at one pinned commit, and OpenSSL through Python. ChaCha20-Poly1305, AES-GCM, HMAC, HKDF, PBKDF2, X25519, Ed25519 verification, SHA-1, SHA-2, SHA-3, SHAKE: **10,042 cases, 0 wrong**. Not in it: SipHash, BLAKE2s, X25519 and Ed25519 public keys.

`checks/primitives.sh <folder>` runs it and the nine harnesses and keeps the counts with the compiler's and the sources' commits. All ten pass on 0.0.22 (`core-0.0.22/primitives/`); on Linux `keys` with `reports/crypto/linux-keys-harness.patch` on a copy, as that patch still waits for the owner. To be run again on the compiler that builds the apps.

## The second random source

The ports draw by `getentropy`; file keys and nonces, the ids of imported logins and generated passwords draw by `std.sys.Random` (`mac/blood-ffi/files.blood:60`). Read in std 0.0.22, not in the fork's:

| | `getentropy` (ours) | `std.sys.Random` |
|---|---|---|
| Android | bionic's, the kernel's `getrandom`; there since Android 9, we need 12 | the same call, 256 bytes at a time |
| Windows | `windows/ui_shell/c/posix.c:8`: `ProcessPrng`, as the Rust | `BCryptGenRandom` with the system's preferred generator |
| macOS, iOS, Linux | the system's | the same call |

Both end at the system's generator, and an error is passed on: no key is made from a buffer that was not filled. On Windows the two calls differ from one another, and the Rust uses only the first: **for the cryptographer to see**. bionic and Windows were not read or run here.
