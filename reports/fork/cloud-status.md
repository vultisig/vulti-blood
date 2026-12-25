# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | yes | its own file 32 / 32 (first run ever: 19 / 32); attribute resolve, codec and print 3 / 3; neighbouring suites pass; full compiler suite not run | ML-DSA and ML-KEM: 15 places flagged, 7 real (all already known and accepted by the standard), 8 false alarms, no new leak. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 26 of 27 roundabout leaks refused | full suite; machine code is not checked, by design |
| `vulti/emit-ir` | yes | emit_ir 62 / 62, cc 148 / 148, cli_parse 80 / 80, targets `-k emit-ir` 5 / 5, examples 52 / 52 | **Usable**, see `read-optimized-code.md`. With `BLOOD_RELEASE_CC=clang` the listing is what ships: ML-KEM 26 of 26 objects, ML-DSA 26 of 26. **A default Linux build does not match its listing (0 of 26)**; the tool prints a note | rest of the targets tests (out of memory), Apple targets, a listing for a program or a shared library |
| `vulti/trap-wipe` | yes | its own 4 / 4 as committed with clang 18; std trap_wipe, secret and slab 55 / 55. Existing `dev` tests in files it touched: 5 of 17 want clang 23 and fail the same on `dev`, named in `trap-wipe.md` | Whole copies in memory after a trap, stock and branch: a program holding a `Secret` 1 and 0; xchacha key and subkey 1 / 1 and 0 / 0, only if the port calls `wipe_array_on_trap` | clang 23, arm64, macOS, Windows, wasm, full suite. Not wiped: heap data behind `Secret<Vec<u8>>`, registers, other threads, crash signals |
| `vulti/scrub` | yes | its own 7 / 7 as committed, with clang 18. Pins, codec, resolve, print: all pass | **It works.** Leftover forms of the secret, before and after: seal 15 to 0, passkey 3 to 0, vault3's deep key 2 to 0, cosign's five operations 34 to 0; AVX-512 registers and masks cleared too. Cost now 1 to 4% on calls over 30 us, about 20% on passkey's JSON, up to 74% under 1 us | clang 23, arm64, shares, sharing, actlog |
| `vulti/staticlib` | yes | new tests 11 / 11, neighbours 23 / 23 | ML-KEM: Linux x64 and arm64 and Windows x64 and arm64 archives identical to LLVM's archivers; Linux x64 against Rust: 1,856,000 comparisons, 0 mismatches | Android package build (no NDK here), running on Windows, Intel Mac (its objects do not assemble), lint on all files |
| `vulti/keep-wipes` (new) | yes | its test passes; 109 around it, same 26 failures as `dev` (clang 23) | a wipe helper's call is no longer deleted: the minimal package, and `unlock` on all three curves, with and without full LTO | full suite, arm64 |
| `vulti/no-mask-branches` (new) | yes | 241 / 241 in the four files it touches | masks and carries stay free of branches with every `black_box` taken out of frost, p256 and p384. No measurable cost. LTO and shared libraries covered since | arm64, full suite |
| `vulti/inline-copies` (new) | yes | the selection's tests 4 / 4, two of `direct_tests` | small helpers are inlined again: passkey JSON 865 to 717 ns, stock 731; p384's 12 calls to 0 | the rest of `direct_tests` |
| **`vulti/all`** (new): all eight, and the warning for a forgotten mark | yes | seal 16 / 16, passkey 22 / 22, cosign 5 / 5, marked and not; nothing left in the marked copies | **compiler's own suite: running** | |

## scrub: does it work?

Yes, on Linux x86-64, if the marks are in the right places. Details: `scrub.md`.

| Case | Covered by `@scrub`? |
|---|---|
| secret returned by value (seal, passkey) | Yes, when the **callers** are marked too. Marking only the function that returns it leaves the copy in the caller |
| wipe helper whose call LLVM deletes | Yes: mark the helper, the call stays |
| copy deeper than a 96 KiB overwrite (vault3) | Yes, at any depth, when the functions on that path are marked |
| cosign `prove_holds`: the nonce that gives the share away | Yes: nonce, share, and challenge times share all 0, on both back ends, for 5% |
| functions that return a number | Fixed (c5157ee); before, the compiler made invalid IR |

- Marking everything, the field multiplication included, costs 43 to 49% on the large seal and passkey
  calls. That is not needed: marking the point and power functions instead leaves nothing found at 3 to 6%.
- "Nothing found" means no copy in stack memory for one set of inputs. Registers and other inputs were not searched.
- Not covered: a trap, the heap, unmarked functions in the standard library.

## Mask select turned into a branch

`secret-lint` would **not** have flagged it: it reads the source, and LLVM adds the branch later.
Reading or counting the jumps in the shipped machine code does. Tried on `blood/p384`; the branch
itself did not appear in my builds. See the end of `secret-lint.md`.

## Findings for the ports

- **A wipe that is deleted in `--release`** (`dropped-wipe.md`): reproduced. LLVM removes the call
  to a helper that only wipes its own stack. Not a Blood pass. A one-line compiler fix is checked
  in IR only. The issue draft is there, not posted.
- **Secrets returned by value**: closed by `@scrub` on seal and passkey, see above. `sharing` and
  `actlog` were not tried.

- **cosign `prove_holds` leaves one more secret** than its report lists: the challenge times the key
  share, whole, once. The challenge is public, so it gives the share. `@scrub` clears it. Its harness
  should look for it, on the Rust side too.

## Compiler questions from the port sessions

| Question | Answer | Where |
|---|---|---|
| Why is `@inline(always)` ignored for `row` and `add_row`? | Blood gave `fmul`'s unit no copy of them. Found and fixed on `vulti/inline-copies` | `inline-always.md` |
| When is a wipe deleted? | When the helper only wipes its own memory and LLVM sees body and call in one unit. Fixed on `vulti/keep-wipes` | `dropped-wipe.md` |
| Why does a mask become a branch? | Two LLVM passes that act on loops. Minimal cases found. Prototype on `vulti/no-mask-branches` | `mask-branches.md` |
| Does all this hold for a shared library? | Yes on `vulti/all`; marks cost more there | `emit-kinds.md` |
| Does `@scrub` clear products of a secret in cosign? | Yes, in all five operations | `scrub.md` |

## Notes on the machine

- Two compiler builds at once run out of memory here (a build passes 5 GB resident). They are
  serialised with a lock.
- No Mac: nothing in this session checks macOS, iOS or watchOS output.
