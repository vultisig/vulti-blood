# `shareable` on the system's random generator

**It is a marker and nothing more.** `shareable.patch` puts the word on `extern service Os` (getentropy) in the ten files that have it. The app then needs no patched copy.
EXPERIMENT, Linux x86-64, Blood 0.0.22; not run on a Mac or on 0.0.23.

- **What it changes:** what the compiler lets through. Without it a use of `Os` in a thread's work is refused: "`t.Os` cannot be captured by a `par_map` / parallel task closure because `t.Os` is not `Shareable`". With it the same program builds. The layer `System` and the service `Vc` stay as they are: work on a thread wires its own.
- **What it does not change:** the code. The static library of each of the nine modules, the shared one of `keys` and the Mac's arm64 library are the same bytes with and without it. No draw, length, order or check of an error is touched.
- **Two threads can now draw at once.** `Os` has no state and no buffer: a call is getentropy(2) into the caller's own room, and each thread's room is its own (Blood lends it `mut` to one alone). The system's generator is made to be called so: on Linux getrandom(2), on macOS a system call; the Swift app's threads already call it so through this library.
- **Tried:** 20 rounds of 16 MiB drawn by four threads together, 256 bytes a call: 10,485,760 pieces of 32 bytes, none twice, none zero. That shows no shared buffer; it is no test of the generator.
- **Other externs in the Mac library:** `Vc` in `blob`, `share`, `vaults` and `device` (`cryp.blood`: the seam to Rust's primitives) has not the word; no export calls it, and it should not get it unasked. `Libm` and `Libmf` have it.

Run again with the word: `harness-shares/run-full.sh`, seed 11: 4,857,965 comparisons, 0 mismatches. `harness-shares` rng, 5 of 5. `harness-keys` differential, vectors, pbkdf2: 14 of 14.
Not run: `harness-keys` `random` and `wipe` do not link on Linux (they call macOS), and `release` fails there with and without the word (it reads the macOS symbol table). `sync-copies.sh --check` of all harnesses agrees.

**To take it over:** `blood/ui_app/direct.py` stops when `shares/rng.blood` has not exactly `pub extern service Os`: its last lines go in the same commit.
