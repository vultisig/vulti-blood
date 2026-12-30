# The Blood port of Vulti's core: closing report, 2026-12-25

Written by the cloud coordinating session from the reports of the sessions
that did the work. Every figure is that session's own unless marked
"coordinator". Each module's report (`reports/crypto/<module>.md`) has the
commands, the library hashes and what was not checked; this page only
gathers them.

**Nothing here ships. It is an experiment. No cryptographer has reviewed
any of it.**

## Verdict

- **Does the port do what the Rust does?** For the modules of this cloud
  run (the cryptographic ones and sync): yes, 0 mismatches in every final
  differential run against vulti-core 3f6bfc16, and every harness was shown
  able to fail on deliberately broken copies.
  **CORRECTION, 2026-12-26:** for the OLDER ports this sentence was wrong as
  first written. Their harnesses compare with older Rust commits, not
  3f6bfc16, so their 0 mismatches say nothing about what the Rust changed
  since. Shown by running (`reports/mac/first-pass.md`, "Older ports"):
  through 12 exports over `genpass`, `totp`, `usage` and `health`, 15,818 of
  2,077,674 cases differ from vulti-ffi at 3f6bfc16, in 3 functions (`totp`
  takes a Steam link the Rust refuses; `health` gives a link for hosts the
  Rust refuses and words one time differently). By reading only:
  `password_import`, `list_model`, `login_page` and `code_import` are behind
  too; `picture` and `picture_key` name no commit and were not checked.
- **Is it as fast?** Yes on the built-in LLVM back end, which is the one the
  owner chose to judge by, with the exceptions listed under "Over the bar".
  The primitives are 2 to 7 times faster than the Rust crates.
- **Does it leave secrets behind?** On the stock compiler 0.0.22: fewer than
  the Rust in the signing paths (after the sign-frame patches the nonce and
  the products are gone from the stack), but whole copies of key shares
  stay in several modules, and registers are not cleared. With the compiler
  fork's `@scrub` (`vulti/all` b15c6dbe) marked functions leave nothing, in
  the modules where it was tried. A trap and the heap are not covered.
- **Not answered:** anything on a Mac or in the apps; speed, wipes and
  constant time on arm64; a cryptographer's review.

## Frozen sources (decision 15)

p384 bcce485; p256 and frost 6648ead; sjson 5ef0227; blood/shares 08f6e04;
mldsa 145d845. Ideas that came later are in `after-freeze.md` and
`picture-offers/`, not in the ports.

## Final runs on the frozen sources

Linux x86-64, `--emit staticlib`. "Comparisons" are on the built-in back
end unless a clang count is given. Speed is Blood's time over Rust's (LTO,
inputs changing each call); under 1.00 is faster.

| Module | Commit | Comparisons, mismatches | Broken copies caught | Speed, public operations |
|---|---|---|---|---|
| p256 | 6648ead | 3,978,311 + 3,978,106; clang 3,978,311; 0 | 6 of 6 | sign 0.28 |
| p384 | bcce485 | 4,018,230 + 4,018,921; 0 | 22 of 22 | sign 0.26; all at most 0.73 |
| frost | 6648ead | 2,580,000 per back end (one seed); 0 | 9 of 9 | sign 0.46 to 0.47 |
| shares | 08f6e04 | 9,712,164 (two seeds in full); 0 | 15 of 15 | 0.07 to 0.81 |
| unlock | 1226024 | 2,276,150; 0 | 12 of 12 | 0.41 to 0.82 |
| cosign | a2d1634 | 2,249,163; 0 | 14 of 14 | 0.12 to 0.90 |
| vault | 3589006 | 6,165,526; clang 770,673 (25% of cases); 0 | 41 of 41 | highest 0.94 |
| sshroot | 3589006 | 13,225,066; clang 6,612,794; 0 | 19 of 19 | highest 0.96 |
| seal | cd64c7e | 2,201,576 + 2,200,575; 0 | 15 of 15 | 0.31 to 0.79 in-library |
| seal3 | cd64c7e | 793,463 + 793,559; 0 | 20 of 20 | 0.54 to 0.59 |
| vault3 | cd64c7e | 764,657 + 764,495; 0 | 21 of 21 | 0.41 to 0.61 |
| passkey | e01d34b8 | 2,862,409 (both seeds, both back ends); 0 | 14 of 14 | 0.02 to 0.96 |
| pairing | e01d34b8 | 6,011,175 (both seeds, both back ends); 0 | 33 of 33 | 0.16 to 0.67 main operations |
| sync | a13d6b4b | 6,305,380 two seeds; clang 3,151,584; 0 | 124 of 124 | no row over 1.00; JSON rows 0.88, 0.95 |
| emergency | c09cd6ad | 15,974,157; clang 7,987,129; 0 | 25 of 25 | none over 1.00 built-in |
| actlog | c09cd6ad | 4,952,190; clang 2,476,151; 0 | 35 of 35 | one row 1.01 |
| quick | f1d0672 | both seeds; 0 | 17 of 17 | see quick.md |
| pqid | 1bfeac9 | see pqid.md; 0 | see pqid.md | 0.67 to 0.95 |
| sjson | 5ef0227 | both seeds, both back ends; 0 | 37 of 37 | see "Over the bar" |
| sites | 4c5022d | 53,567,082 a seed; 0 | see sites.md | 0.5 to 1.0 |

mlkem, mldsa, keys, xchacha and the older helper modules (health, genpass,
item, merge, totp, behind, code_import, password_import, vaults, blob,
share, device): final earlier in the day, 0 mismatches; their counts are in
their own reports and in `older-modules-speed.md`, `seam-modules.md`.
idscan, picture, picture_key, picture_gallery: 0 mismatches on both back
ends; picture_key's 1,062 vectors were NOT rerun on the final code.

## Over the bar on the built-in back end

Recorded, not worked on, under the freeze.

- sjson: checking a document without reading it, up to 1.20; a struct with
  a map 1.01 to 1.20 (the harness's own map); 500 numbers 1.02.
- actlog `read_blobs` 1.01 (the standard library's SHA-256).
- picture_key, looking for a key where there is none, 1.33; picture_gallery
  JPEG damage 1.46; FFT 1.15 to 1.26; resize up to 1.12; idscan 1.10 to
  1.15. Two patches offered in `picture-offers/` bring most under 1.00, not
  the 1.33 one; they were not gated.
- item, writing a large ID, 1.02 to 1.03; merge's stamp and read and
  behind's `of_devices` 1.12 to 1.14; several rows of 1 to 3 ns.
- Core-private helpers, no public row depends on them: P-256 scalar from
  bytes 2.85 and random scalar 3.18 (about 24 ns over), P-384's 1.22.

With clang only: passkey folds 1.08, pairing Purpose 1.21 (about 0.1 us),
emergency's PBKDF2 rows 1.00 to 1.03.

## What is left behind, stock compiler

Counted as whole copies on the stack after the call; registers and heap
were searched only where a report says so.

- **Clean on the stack:** p384 (key, nonce, r d, z + r d, 1/k); p256 and
  frost after sign (four builds, six keys); passkey after all five key
  operations; sync (up to 49 forms); vault after `sign_retirement`;
  sshroot's FROST products.
- **Still in registers at return:** P-256's nonce in the v3 builds; 8 bytes
  of FROST's lambda c s in two builds; passkey's nonce after assert and the
  key's hex digits in zmm16-31.
- **Still on the stack:** key shares in shares, unlock and cosign (2 to 5
  copies); P-256 `dkg_finalize` 4 copies; cosign `prove_holds` nonce, share
  and challenge x share; vault, both members' shares after restore and a
  one-use key after three operations; sshroot root share (2), key share and
  nonces after commit and sign; pairing, the initiator's ephemeral P-384
  scalar whole in 2 places; quick, the device key after generate and ecdh;
  emergency x, k and the root; actlog, both keyed HMAC states after
  `set_decoy_with`; seal, k_me after `vs_reshare_part`.

## The compiler fork (vultisig/blood, `vulti/all` b15c6dbe)

Status and build steps: `reports/fork/cloud-status.md`. Four independent
checks by another session: `passkey-scrub.md`.

- `@scrub` on a function clears the stack frame, general registers,
  xmm/ymm/zmm and k0-k7 at return. Marked passkey (33 marks) leaves nothing
  and stays under Rust's time (JSON 0.87, folds 0.96); 62 marks cost
  JSON 1.02, folds 1.08. Patch and `@scrub` together leave nothing for
  P-256, P-384 and FROST (`sign-patch-or-scrub.md`).
- **Not covered:** a trap; the heap; `--opt 0/s/z` for marked code; arm64
  not run.
- **The compiler's own tests on b15c6dbe** (1,132 files, built with stock
  0.0.22): 17,454 picked, 16,815 passed, 638 failed, 1 refused. On dev
  589866c, 620 of the failures and the refusal are the same, with the same
  message. 18 fail only on the fork: 12 timeouts that pass alone, and 6
  checks whose expected value the fork changed and did not update (two size
  limits, a declaration count, linker arguments, the format version, a
  digest); no wrong behaviour was found behind them. NOT fixed: a fix makes
  a tip nobody has checked. **Limit:** 390 of the shared failures stop
  because clang 23 is not on the machine and 127 more name clang 23; those
  judge the emitted LLVM code, so the run says nothing about the fork
  there.
- The "gets no secret" mark is listed, not built (decision 16).
- The marks are applied by scripts (for seal, `harness/passkey/scrub/
  mark_seal.py`); the ports' sources stay buildable with stock 0.0.22.

## arm64

Final: `linux-arm64.md` (23425d29). Under qemu-user on x86-64, static
archives, Blood 0.0.22. 0 mismatches everywhere it ran.

- Seven primitives on both back ends (built-in / clang): xchacha 1,000,000 /
  1,000,000; mlkem 1,856,000 / 1,856,000; mldsa 2,466,994 / 2,466,994;
  frost 2,580,000 / 2,580,000; p256 3,978,311 / 397,891; p384 4,018,230 /
  401,853; keys 200,000 cases a group / 20,000. All vectors, ACVP
  ML-KEM-768 167 of 167 and ML-DSA-65 235 of 235.
- Broken copies of the primitives: 35 of 36 caught; the one missed
  (frost-second-carry) is missed on x86-64 too and caught only by Blood's
  own tests.
- 16 ports above them, built-in back end only, a twentieth of their counts.
- Stack residue on arm64: P-256 nothing; signing leaves nothing of key or
  nonce; **P-384 k P and ECDH leave 8 bytes of key limbs, and ECDH the
  whole shared secret.**
- Could not run: one shares test that catches a panic (the unwinder is a
  stub) and one of quick's (it starts an arm64 child).
- Two mistakes of that session, both rerun: a keys run whose harness loaded
  an x86-64 library, and broken copies built in the folders of sound runs.
- **Not run on arm64:** Blood's own tests, valgrind constant time (code
  read by eye, in part), registers at return, speed, real hardware; for
  the 16 ports: clang, full counts, broken copies.

## For the owner and a cryptographer, about the Rust

Nothing was changed in vulti for any of these.

- **ECDSA nonce on the stack** (`rust-nonce-residue.md`): after a bare
  `sign` with the locked p256/p384/ecdsa crates the whole nonce is in dead
  stack, 20 of 20; in vulti-core `Passkey::assert` leaves it after the
  passkey is dropped. Reported as known upstream (RustCrypto/signatures
  1472; the coordinator could not open it). A draft for the owner to send
  or post: `rust-nonce-residue-upstream-draft.md`. By reading, the core's
  `seal3::off_the_stack` is not used round `Passkey::assert`,
  `UnlockedVault::sign_retirement` or `SoftwareIdentity::sign`.
- The locked `ecdsa` 0.17.0 is reported yanked (advisory on P-521 only).
- frost-ed25519 leaves share, nonces and products whole; `reshare_deal`
  leaves Lagrange x key share whole; `prove_holds` half of challenge x
  share (`sharing.md`, `cosign.md`, `sign-patch-or-scrub.md`).
- Each module's report has its own "for the owner" section.

## Not done

- A Mac: nothing compiled or run there.
- arm64: as above; no native machine.
- Full differential on clang for shares, unlock, cosign (3% sample on an
  earlier version) and vault (25%).
- vault's `pq_share::interpolate` is answered by the real Rust in its
  harness.
- Constant time is a reading of the optimized code plus valgrind runs, in
  the builds named in each report; it is not a proof.
- Commits 5ef0227, f05357a, 9ed2413 and 5aa7ac8 in this private repository
  carry a `Claude-Session:` line, against decision 14; history was not
  rewritten.
