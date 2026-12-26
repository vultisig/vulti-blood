# What upstream offers that we built by hand: what adopting it would take

2026-12-26, against v0.0.23 and dev 20de4302, Linux x86-64. "Run" and "read" say how each is known. The Swift generator has its own page, `blood-swift.md`.

| Upstream's | Ours | Adopt? | Needed first |
|---|---|---|---|
| `std.hot` handles | none | **yes**: the Mac session builds on them | a wiping end for every object; a lock in Swift |
| `tools/blood-swift` | `vbgen` | no; its handle class as a model | `blood-swift.md` |
| `Secret<T>`, `Wipe` | `volatile_zero` by hand: 1,383 mentions in `blood/`, counting packages' copies of each other | not for the frozen ports; for new code, yes | below |
| `tools/ctgrind` | `harness-ct` | no, it is the same method | |
| `tools/binsec` | nothing | **worth having**, for the small kernels | a download the rules do not allow today |
| `tools/wycheproof` | vectors in the harnesses | no | |

## `std.hot` (run)

The Mac session's probe (`mac/probes/handles`) was run again, unchanged, on stock 0.0.23, dev and the moved fork, both back ends: all 12 checks and both memory
searches pass on all six. Its limits are as that session found them on 0.0.22, and none has gone:

- a second thread is refused as busy, not made to wait;
- a trap while an object is lent loses the object: it answers no more and cannot be freed, so it is never wiped;
- 65,536 slots in the process;
- **a plain drop leaves the bytes in memory** (1 copy found); `box_retire_wipe` leaves none, of the object's own cell only.

The fork's `trap-wipe` covers a registered `Secret`; an object lost to a trap was not tried with it. arm64 not run.

## `Secret<T>` and `Wipe` (read)

`Secret<T>` keeps the value in one heap cell, cannot be copied, and the compiler refuses code that forgets to wipe it. That is more than our wipes by hand
give: a forgotten one is found by review alone.

What it does not do, by its own text: a trap goes past the wipe; `Secret.new` can leave a copy on the stack; what the code spills from registers is not its
business. It also needs a heap allocation for each secret, and what is computed *from* a secret is plain data again. So rows 2 to 4 of the gap list stay, and so
do the ports' stack wipes.

Taking it into the ports would change the type of nearly every function that carries a key, and each port would then need its full gate again: differential,
vectors, residue, machine code, speed. For ports frozen byte by byte against the Rust I would not. `genpass` and `net` use it already; new code should.

## The checking tools (read)

- **ctgrind** marks secrets as undefined and runs under Valgrind: what `harness-ct` does. Its 33 suites are upstream's own `std.crypto` and TLS, which the ports lean on
  for SHA-2, HMAC, HKDF and ChaCha20-Poly1305. Upstream runs it on its own builds; we have not.
- **binsec** proves, for one length of input, that no branch or address depends on a secret *for every value of it*, and that a wipe leaves nothing in memory. We have
  no such proof: ours sees the runs it makes. It fits `csel`, `reduce_once`, `ct_eq` and the wipe helpers; whether it copes with a whole scalar multiplication is
  not known. It needs the `binsec` program (upstream pins a Docker image), and plain x86-64 builds only. **Not downloaded: outside what is allowed.** An owner's decision.
- **wycheproof** checks upstream's `std.crypto` and TLS. Our harnesses already run the P-256 (386) and P-384 (407) signature vectors on the ports and the Rust alike.
