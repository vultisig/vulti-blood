# secret-lint: compile-time secret-flow check (`@constant_time`)

## State (cloud session, 2026-12-25, Linux x86-64)

Branch `vulti/secret-lint`. It builds, its tests pass, and it has been run on the ML-DSA and ML-KEM
ports. It reads source, not machine code, so a function it accepts is **not** proven constant-time.
Nobody but its authors has reviewed it.

| What | Result |
|---|---|
| Compiler with the check (seed 0.0.22, `--dev`) | builds, about 2.5 min on a quiet machine |
| `compiler/check/secret_flow_tests.blood` | 32 / 32 (first run ever: 19 / 32) |
| New tests: resolve, codec round-trip, printer round-trip of the attribute | 3 / 3 |
| Neighbouring suites: codec function, print items, resolve items_more, diag render, `std/crypto/ct` | 257 / 257, plus 1 refused for a pinned array length, since fixed and passing |
| `cfg_passes`, `check`, `range_cfg`, `sig_node` tests | 139 / 139 |
| `compiler/derive/ir_tests` with codec function tests | 28 / 28 |
| `skill_drift_tests` | 22 / 23. The failure, `SKILL.md install snippet aborts safely on failure`, also fails on unmodified `dev` here |
| `blood lint` on touched files | five notes on this branch's own code, fixed; lint not rerun after |

Not run: the whole compiler test suite, and `check-examples`.

### What the first run found

- **A real fault in the check.** It refused every range slice of a secret array: the intrinsics
  `buf_slice` and `buf_slice_mut` were missing from its table. They, and `buf_get`, `buf_set` and
  `buf_swap`, now need only their positions to be public. Most of the 13 failures were this.
- **A real fault in the message.** The compiler printed the general rule and dropped the sentence
  saying which use was refused. Fixed.
- **Wrong fixtures.** Blood has no `&` on `bool`; closures are written `|x| ..`; an `@intrinsic`
  may be declared only in `std`; `assert` becomes a branch unless the function has the assertion
  service. The fixtures were rewritten and the rules they test were kept. One was replaced: the
  test combining two `bool`s with `&` now combines the two words before a single comparison. The
  trait test now asserts the refusal the check gives for a trait call ("no one body to check").

## Demonstration on the ports

Scratch copies only; `blood/mldsa` and `blood/mlkem` are unchanged. `secret-lint-demo/annotate.py`
marks every function that handles secrets (36 in ML-DSA, 28 in ML-KEM), with every parameter secret
except sizes, counters and published values. `secret-lint-demo/mutants.py` runs the experiments;
its output is `mutants.log`.

**No division, no overflow trap and no secret index was found in either port.** Everything
flagged is one of these 15 places:

| Port | Place | Flagged as | Verdict |
|---|---|---|---|
| ML-DSA | `sample_eta`, `if z0 < 15`, `z1 < 15`, `z0 < 9`, `z1 < 9` (4) | branch | **Real.** Keeps or rejects half-bytes derived from the key seed. The standard's own sampler; key generation only. ML-DSA-65 uses the `< 9` pair |
| ML-DSA | `sign_mu`, `if bad == 0` and `if ((far \| many) & 1) == 0` (2) | branch | **Real**, public by design: accept or retry |
| ML-DSA | `sign_mu`, `sample_in_ball(ctilde)` | secret passed to variable-time code | **Real**, accepted by the specification: the challenge of a rejected attempt is never published |
| ML-DSA | `pack_hint`, `if h.p[i].c[j] != 0` | branch | False alarm: runs only after acceptance, when the hint is published. The check ignores program order |
| ML-DSA | `keygen_internal` and `sign_mu`, `expand_a(rho)` (2) | secret passed to variable-time code | False alarm: ρ is in the public key, but sits in a buffer with secrets |
| ML-DSA | `sign` and `sign_internal`, `message_rep(sk[64..128])` (2) | secret passed as a `public` parameter | False alarm: that part of the key is a hash of the public key |
| ML-KEM | `kpke_keygen`, `gen_matrix(rho)` | secret passed to variable-time code | False alarm: ρ is public |
| ML-KEM | `decaps_internal`, `kpke_encrypt(dk[ek_at..h_at])` | secret passed as a `public` parameter | False alarm: the public key stored inside the private one |
| ML-KEM | `decaps`, `if !check_dk(dk)` | branch | False alarm: depends only on the public key and its hash, both inside `dk` |

So 7 real and 8 false. Seven of the false alarms have one cause: a public field inside a buffer that
also holds secrets. The 7 real ones were already listed as exceptions in
`reports/crypto/mldsa.md`; **the check found no new leak.** All 15 are cleared by 14 `declassify`
edits (one edit covers two places), after which both copies pass with no refusal.

### Can it fail?

- Each of the 14 `declassify` edits removed alone: 14 of 14 refused, at that line.
- 15 deliberate leaks, one at a time: 15 of 15 refused, at the leaking line. ML-DSA (8): no
  `@overflow(wrap)` on `sign_mu` (the trap branches once found by hand in the machine code) or on
  `hint_poly`, an early exit in the norm check, a table lookup by a coefficient, `%` in the
  reduction, `/` in Decompose, a branch on a sign, `&&` over two secret comparisons. ML-KEM (7):
  `/ q` in Compress (the KyberSlash fault), an early exit in the ciphertext compare, a branch on
  implicit rejection, no `@overflow(wrap)` on addition, a branch on a sign, a branch on a decoded
  message value, a secret passed to a function outside the check.
- 27 small functions that leak by a roundabout path (`secret-lint-demo/probes.py`: through a method,
  a loop, a swap, a slice, an enum, a caught error, a `Vec`, a hash, a `defer`): 26 refused. The one
  accepted is the documented gap where a callee creates the secret itself.
- The marked and declassified copies still pass the ports' own tests with this compiler: 16 / 16
  each. They were not rerun against the Rust libraries.

## Design
- All parameters of a `@constant_time` function are secret unless listed in `public:`; a slice
  length is always public. Not allowed on impl/layer ops or intrinsics.
- Per-function, flow-insensitive taint over the checked CFG: marks on temps and on index-erased
  place paths; references share marks with what they may point into (origin sets), so a write
  through a `mut` argument or a slice taints the underlying local.
- Refused when tainted: `Branch`/`Switch` condition (covers `if`, loops, `&&`, `||`, `match`,
  `requires`), any `Element` index in a place, `/` and `%` operands, any `Pure` op with
  `traps=true` (overflow-checked arithmetic; fix is `@overflow(wrap)`), `Assert`, closure capture,
  argument to a callee that is not `@constant_time` (or to a parameter the callee lists `public`),
  trait/layer/closure calls, intrinsics outside an allow-list, offset/bound operands of memory
  intrinsics.
- Call result is secret iff any argument is; `declassify*` result public; `classify` result secret.
- std cannot carry the new attribute until the seed compiler (pinned v0.0.22) knows it, so the pass
  holds a name table `SECRET_VOUCHED_STD` (`std.crypto.ct_*`, SHA-2/SHA-3/SHAKE, `std.slice.copy_bytes`),
  honoured only for rows whose package is vouched std. Cutover glue, to become attributes later.
- Secret shift amounts are NOT flagged (constant-time on arm64 and x86-64; not on every target).

## Known gaps

- **Machine code is not checked.** LLVM may turn a mask into a branch or a select. The P-256 case in
  `reports/crypto/p256.md`, where the optimiser put the branch in, would pass this check.
- Only marked functions are checked. The exported C functions in `seam.blood` are not marked.
- std's SHA-2, SHA-3, SHAKE and `ct_*` are taken on trust by name, not checked. The seed compiler
  does not know the attribute, so std cannot carry it yet.
- A `@constant_time` function that makes a secret itself from public arguments returns "public" to
  its caller unless the caller uses `classify`.
- A `match` or `is` on an enum or `Option` that carries a secret payload is refused even when the
  variant itself is public.
- Program order is ignored: a local that ever holds a secret is secret everywhere.
- Secret shift amounts are not flagged (constant time on arm64 and x86-64, not on every target).
- The driver prints one refusal per function, also with `--all-errors`; the next one appears once
  the first is dealt with. The check itself collects them all. This is how the compiler renders
  every refusal, and was left alone.

## Rerun

```sh
W=<fork worktree on vulti/secret-lint>; O=<empty folder outside it>; cd $W
export BLOOD_DB=$W/.blood/store
blood load --stage-only . && blood test compiler/check/secret_flow_tests.blood
blood build --dev blood.drive.main -o $O/blood-dev
BLOOD_CACHE_DIR=$O/cache BLOOD_DB=$O/store $O/blood-dev build --std-store $O/std-store
```
Then `secret-lint-demo/README.md`.

## Open

- Run the full compiler suite and `check-examples`.
- Let a caller mark part of a slice public, which would remove most false alarms.
- The upstream issue draft is in `upstream-issues.md`, not posted.

## Would it have caught the mask select that became a branch? No

Asked about `select-to-branch.md`. Tried on two copies of `blood/p384` with `invert` and what it
calls marked, one with the `black_box` and one without. The check gives the same answer for both,
with nothing against the select. A third copy with the choice written as an `if` is refused at that line ("a branch
depends on a secret"). The check reads the source's control flow before LLVM, and there the select
has no branch. (Some helpers called by `invert` are refused in all three copies for other reasons: calls to
unmarked functions, and carry flags in `if`.)

What does catch it is the machine code of the build that ships: count the conditional jumps
(harness/ct's static listing found this one), or memcheck with the secret marked undefined. Nothing in the fork does that by
itself. `emit-ir` gives the listing to read. It is LLVM's choice, so a check in Blood's own
passes cannot see it.

I could not reproduce the branch: with the `black_box` removed, both `invert_p` and `invert_n`
have one conditional jump (the loop) in the current source and in commit 0be2190, in the default build and
with `BLOOD_CPU=-march=x86-64`. `reports/crypto/p384.md` says the same of today's source: the branch
came with the code as it stood earlier.
