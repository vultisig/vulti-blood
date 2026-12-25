# Compiler fork: cloud session status (2026-12-25)

Machine: Linux x86-64, 4 cores, 15 GB. Seed: Blood 0.0.22. Every number here was run in this
session unless it says otherwise. Nothing here ships, and no cryptographer has reviewed it.

## State

| Branch (`vultisig/blood`) | Builds? | Tests run / passed | Demonstrated on | Not done |
|---|---|---|---|---|
| `vulti/secret-lint` | yes | its own file 32 / 32 (first run ever: 19 / 32); attribute resolve, codec and print 3 / 3; neighbouring suites pass; full compiler suite not run | ML-DSA and ML-KEM: 15 places flagged, 7 real (all already known and accepted by the standard), 8 false alarms, no new leak. 14 of 14 removed `declassify`s and 15 of 15 planted leaks refused; 26 of 27 roundabout leaks refused | full suite; machine code is not checked, by design |
| `vulti/emit-ir` | yes | emit_ir 62 / 62, cc 148 / 148, cli_parse 80 / 80, targets `-k emit-ir` 5 / 5, examples 52 / 52 | **Usable**, see `read-optimized-code.md`. With `BLOOD_RELEASE_CC=clang` the listing is what ships: ML-KEM 26 of 26 objects, ML-DSA 26 of 26. **A default Linux build does not match its listing (0 of 26)**; the tool prints a note | rest of the targets tests (out of memory), Apple targets, a listing for a program or a shared library |
| `vulti/trap-wipe` | yes | std trap_wipe, secret and slab 55 / 55; library end to end 1 / 1; mutex 32 and 1 refused, as on `dev`. With clang 18, unofficially: trap_wipe 3 / 3, traps 10 / 10, firewall 7 / 7; **as committed 1 / 3, 6 / 10, 6 / 7 here**, they accept only clang 23 | Whole copies in memory after a trap, stock and branch: a program holding a `Secret` 1 and 0; xchacha key and subkey 1 / 1 and 0 / 0, only if the port calls `wipe_array_on_trap` | clang 23, arm64, macOS, Windows, wasm, full suite. Not wiped: heap data behind `Secret<Vec<u8>>`, registers, other threads, crash signals |
| `vulti/scrub` | yes | wrapper 4 / 4 and every return shape 1 / 1 with clang 18; **as committed 3 of these 5 fail here**, they accept only clang 23. Pins, codec, resolve, print: all pass. Full suite not run | **It works.** Leftover forms of the secret, before and after: seal 15 to 0, passkey 3 to 0, vault3's deep key 2 to 0, cosign `prove_holds` 4 to 0. Cost 3 to 6% on calls over 30 us, up to 50% on calls under 2 us | clang 23, arm64, shares, sharing, actlog |
| `vulti/staticlib` | yes | new tests 11 / 11, neighbours 23 / 23 | ML-KEM: Linux x64 and arm64 and Windows x64 and arm64 archives identical to LLVM's archivers; Linux x64 against Rust: 1,856,000 comparisons, 0 mismatches | Android package build (no NDK here), running on Windows, Intel Mac (its objects do not assemble), lint on all files |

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

## Compiler notes from the port sessions, not looked into here

- `@inline(always)` was not honoured for `row` and `add_row` of p384 in the blood/shares build, on
  either back end (reports/crypto/p384.md).
- The call of `overwrite_stack` was dropped on Ed25519 only (reports/crypto/unlock.md). It looks like the fault in
  `dropped-wipe.md`; not checked.
- p384.md now also finds that today's source without the `black_box` compiles without the branch,
  as I did.

## Notes on the machine

- Two compiler builds at once run out of memory here (a build passes 5 GB resident). They are
  serialised with a lock.
- No Mac: nothing in this session checks macOS, iOS or watchOS output.
