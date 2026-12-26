# Moving to upstream 0.0.23

2026-12-26, Linux x86-64, 4 cores, clang 18, built-in LLVM 20. Nothing here ships and no cryptographer has reviewed any of it.
Nothing was sent upstream. Scripts, raw output and corrections to them: `upstream-0.0.23/`.

## State

| Step | |
|---|---|
| 1. Get and build 0.0.23 | done |
| 2. Gap list | done |
| 3. Move the fork | pushed: `vulti/all-0.0.23` at 0236ff9a. Its own test files pass but for what plain 0.0.23 fails too. **The compiler's whole suite is running on it**, not finished |
| 4. Ports | stock 0.0.23: 7 primitives on both back ends, 16 ports above them on the built-in one, 0 mismatches; the primitives' constant-time check, stack search and broken copies pass. The moved fork: the 7 primitives, both back ends, 0 mismatches. Not finished: the 16 on clang and on the fork, their broken copies. **Not run:** speed, arm64, the older helpers |
| 5. Adopting upstream's own | done: `upstream-0.0.23/adopting.md`, and the Swift generator in `upstream-0.0.23/blood-swift.md` |

## Answer so far

**Upstream does not yet meet our requirements, and has not moved towards them since 0.0.22.** Neither v0.0.23 nor dev HEAD covers any of the
fork's eight branches in full; dev covers half of one (row 8). So the whole fork moves, and that half can go at the next release.

## The compilers

| | Commit | How | SHA-256 of the binary |
|---|---|---|---|
| 0.0.23, built here | f3fc22cb, tag v0.0.23 | release self-build with 0.0.22, then its own std store; 20 minutes | `b3e72d86252f864d...` |
| 0.0.23, upstream's binary | the same | official archive, `22bc7b48966...`, as the release notes say | |
| dev HEAD | 20de4302, 25 Dec 20:44 -0800; 916 commits on | `--dev`, with 0.0.23 | `aae778d9ec679c7b...` |
| moved fork | v0.0.23 + `vulti/all` b15c6dbe, c1884176, local | `--dev`, with 0.0.23 | `4f233e4b272e2e36...` |

The two 0.0.23 make the same bytes for xchacha, mlkem and p256; results below are from upstream's binary. `/opt/vt` and 0.0.22 were not
touched. **Downloads:** that archive and its UPGRADE.md; upstream's git; the crates the harness locks pin (`--locked`); a read-only
clone of `vultisig/vulti`; NIST's 14 ACVP files, by the repo's script, every sum right.

**Migration notes that bear on us:** the cache leaves `.blood/` for the user's cache folder; a checkout's version pin must be 0.0.23; the
Apple floor is 17.4; `mut` arguments that are expressions are refused (none in the packages that were built). In the ports' code only `code_import` is refused, and wrongly:
`upstream-0.0.23/README.md`. The UI scouts' lock files need a new pin (`blood pkg update`, not run).

## The gap list

"No" was run, unless it says read. Rows 1 to 9 are the fork's.

| # | What we carry | 0.0.23 | dev HEAD | Plan |
|---|---|---|---|---|
| 1 | `@constant_time` (`secret-lint`) | no: unknown attribute | no | stays |
| 2 | `@scrub`, and the 33 marks on passkey | no: unknown attribute | no | stays |
| 3 | `trap-wipe`: a trap wipes each `Secret` | no: 1 whole copy left | no: 1 | stays; the fork leaves 0 |
| 4 | `keep-wipes`: a wipe helper's call survives | no: deleted, both back ends | no | stays |
| 5 | `no-mask-branches` | no: 2 and 4 jumps where 1 and 3 are honest | no, the same | stays |
| 6 | `emit-ir`: optimised listing of a library | no: refused. 6f000bc5 on dev only drops the need for clang | no | stays |
| 7 | `staticlib`: Windows; no `llvm-ar` needed | no: refused; starts `llvm-ar` | no | stays. Android: we allow it, not built here (no NDK). Intel Mac: neither |
| 8 | `inline-copies`, fault 1: tiny helpers starved | no: it has the fault (0.0.22 did not) | **yes**, by speed; de04d7f0 is the commit that says so | drop ours when a release has it |
| 9 | `inline-copies`, fault 2: chains cut | no: our test of it fails there | no: the same; it passes on the moved fork | stays |
| 10 | `BLOOD_RELEASE_CC=libllvm` for a shared library | no: ignored | no | stays |
| 11 | a warning for unmarked functions under `@scrub` | no (needs 2) | no | stays |

Row 8, timed on passkey, whose JSON showed the fault: static archives, built-in back end, 6 rounds taking turns, my other work paused,
the Rust with LTO. Blood's time over Rust's, median (range):

| | 0.0.22 | 0.0.23 | dev | moved fork |
|---|---|---|---|---|
| read and write its JSON | 0.85 (0.81-0.86) | **1.00 (0.99-1.09)** | 0.84 (0.83-0.86) | 0.87 (0.86-0.87) |
| folds, 100 logins | 0.88 | 0.88 (0.86-0.98) | 0.89 | 0.84 |
| assert | 0.31 | 0.31 | 0.30 | 0.31 |

So **stock 0.0.23 puts passkey's JSON on the bar of decision 13**: two of six rounds were over 1.00 (1.01 and 1.09), two at it, two under. dev as a whole was timed, not de04d7f0
alone.

Workarounds in the ports and harnesses:

| # | Workaround | Could go when | Now |
|---|---|---|---|
| 12 | sign-frame patches (p256, p384, frost), `scalar_into` | upstream clears frames and registers | keep |
| 13 | stack-wipe helpers (`clear_below`, `overwrite`, `unlock/stack.blood`) | row 4 upstream, and 2 | keep |
| 14 | `black_box` on masks and carries | the compiler promises it; row 5 is no promise | keep |
| 15 | helpers written out by hand (p384 product) | row 9 | keep |
| 16 | archive relinked to test the built-in back end (`builtin-lib.sh`) | row 10 | keep |
| 17 | hand-written export bridges, `vbgen` | upstream's generator takes lists, text in records, callbacks, one call a result, wiped buffers | keep: `blood-swift.md` |
| 18 | trap check after every call | an export can say it failed | keep; upstream's own Swift does the same (read) |
| 19 | call-floor work | not a compiler gap | nothing to do |

The eight issue drafts' subjects:

| Draft | 0.0.23 and dev |
|---|---|
| 1 secrets checked by the compiler | no. `ct_eq` still gives a `bool` (read) |
| 2 a constant-time checker in `blood test` | no. Outside it, `tools/ctgrind` and `tools/binsec` check upstream's own crypto (read, not run) |
| 3 wipes at a trap | no (row 3) |
| 4 wipes of registers, moves, `Copy` structs | no. dev has exact-width volatile stores (3e98848c), but they need `Unsafe`, which the ports may not use (read) |
| 5 IR of a library | no (row 6) |
| 6 arm64_32 watches | no: refused, "LP64 only" |
| 7 more static libraries | no (row 7) |
| 8 smaller gaps | 128-bit integers, named array lengths: no. A `priv` field still opens to another namespace of the package. `try f() catch` still refused, with a better message. A trapped export still returns 0. No XChaCha20. P-256 and P-384 signing exist, in `pkg/tls`, unaudited, not compared with ours |

## The move

One real clash: upstream's system-call gate and our trap-wipe lock had both taken bytes 452 to 456 of the runtime's root block. Ours is now at 436,
free in v0.0.23 and dev. Git would have let either text win and the two share a word. The other files merged by themselves.

**The branch** is upstream v0.0.23 and ten commits, one for each feature, without the old branches' work-in-progress history. Its files are
those of the merge that was built and probed (tree d59afabf), but for one comment and the tests below. The commits were not built one by one.
Nothing of ours was dropped: no patch is covered by v0.0.23.

**Its tests.** The 29 test files the fork changes, by the 0.0.23 compiler: 984 passed, 45 failed. The failures were compared by name with plain v0.0.23:

- one was ours, an old expectation, now corrected;
- the other 44 fail there as well, nearly all for want of clang 23, so they say nothing of the fork.

The six old expectations left on b15c6dbe (`cloud-status.md`) are corrected and pass. The digest was not just replaced: with the one zero byte
of the `@scrub` flag taken out, the bytes give upstream's old digest. `llvm_unit_tests` and `emit_bir_tests` still have 18 and 5
failures; the 18 are upstream's by name, the 5 are clang 23 or missing sanitizer libraries.

## The ports on stock 0.0.23

38 packages build unchanged (`upstream-0.0.23/ports-23rel.txt`, which also says what was not judged).

Both back ends give the same counts; library sums are SHA-256, first 16 digits.

| Primitive | Comparisons | Mismatches | Tests | Library, built-in | clang 18 |
|---|---:|---:|---:|---|---|
| xchacha | 1,000,000 | 0 | 6 | `084f68e8aa02beb1` | `1dea4e4c8eea82c1` |
| mlkem | 1,856,000 | 0 | 7 | `b5af667c22453e23` | `e09ca6cf01c7c37a` |
| mldsa | 2,466,994 | 0 | 9 | `2260aa117d483fd0` | `7953c151a4a40001` |
| frost | 2,580,000 | 0 | 11 | `333b9b508ecce3dd` | `3c16352ec670a788` |
| p256 | 3,978,311 | 0 | 17 | `bdb99e5cccc406cd` | `f793477f64af37ec` |
| p384 | 4,018,230 | 0 | 16 | `d7943a67c247d0fe` | `68666116434d3146` |
| keys | 197,446,439 | 0 | 22 | `d6b9453659a8eb97` | `38aad56338e6b45d` |

`keys` ran with `reports/crypto/linux-keys-harness.patch` on a scratch copy of its harness; without it the harness does not link on Linux.
NIST ACVP: ML-KEM-768 167 of 167, ML-DSA-65 235 of 235 (210 do not apply, as before), built-in back end only. Constant time, leftovers on the stack and the
broken copies of the primitives: `upstream-0.0.23/constant-time.md`.

The ports above them, built-in back end only so far (sources of main as of this morning, before today's added wipes):

| Port | Comparisons | Mismatches | Tests | Library |
|---|---:|---:|---:|---|
| shares | 4,856,051 | 0 | 33 | `a6bb57cf1f56fc15` |
| seal | 2,630,623 | 0 | 16 | `5a7f867a9b37ffbc` |
| seal3 | 793,463 | 0 | 9 | `8f96e5358f81a065` |
| vault3 | 764,657 | 0 | 6 | `1211bf5efbf9a6cb` |
| unlock | 1,138,200 | 0 | 12 | `2af933eee04a523d` |
| cosign | 1,125,496 | 0 | 5 | `90fb4f56885e2b80` |
| passkey | 1,431,315 | 0 | 10 | `38921d17d2e2dc7d` |
| pairing | 3,005,971 | 0 | 10 | `a9fa5bd2a3169369` |
| pqid | 748,298 | 0 | 8 | `f4c94b96e0f0dbb5` |
| quick | 11,659,183 | 0 | 13, 2 ignored | `bda3cbb08a229245` |
| siterules | 45,934,164 | 0 | 4 | `b2086ee119afd712` |
| sshroot | 6,612,794 | 0 | 11 | `487d45c78e97e1c2` |
| actlog | 2,476,151 | 0 | 16 | `1b67e7867edaf55f` |
| emergency | 7,987,129 | 0 | 9 | `725916cafad2d196` |
| vault | 3,082,831 | 0 | 15 | `480bc88a8c356496` |
| sync | 3,153,050 | 0 | 12 | `1a7edd716262e33b` |

The machine's disk filled twice, with this work's own caches: the runs it stopped are not counted above and were or are being repeated.

## The primitives on the moved fork

The same runs, compiler built from tree d59afabf (the branch's files but for one comment and six test files). 0 mismatches in every row, both back ends.

| Primitive | Comparisons, each back end | Tests | Library, built-in | clang 18 |
|---|---:|---:|---|---|
| xchacha | 1,000,000 | 6 | `6508c0628cb449e6` | `6a67a3130e3f0dec` |
| mlkem | 1,856,000 | 7 | `eff273160bdba93e` | `29c69df407744e24` |
| mldsa | 2,466,994 | 9 | `f14386f0572d1091` | `3b111c1f218960a2` |
| frost | 2,580,000 | 11 | `845fa3a51dd1de9a` | `759cf558124477b6` |
| p256 | 3,978,311 | 17 | `6efe53b90f7495cd` | `40b18a24db71f61b` |
| p384 | 4,018,230 | 16 | `b79af05ecc5543fe` | `f6b24fa05f896cf3` |
| keys | 197,446,439 | 22 | `57ce65164e574dba` | `e833c3193350bf24` |

Also on the fork, on Linux: the Mac app's whole library, 184 functions, against the Rust, 5,939,390 cases on both back ends together, 0 wrong (`build-macos.md`). Its broken copies did not
finish: the run reached its time limit there.
