# Memory of the ports with a `secrets` program, the heap too

2026-12-26, Linux x86-64. An experiment; no cryptographer has reviewed it. Blood 0.0.22 and 0.0.23 (upstream's own binary), each with the built-in back end and with clang: four rounds.

Ten of these twelve programs looked at the stack only, so nobody had searched the heap of their ports. `harness/ct/heap.rs` does: with `VC_HEAP=1` and glibc's settings named there, all that Rust allocates lies in one region, and what stands in every other nameless one
is searched for the program's own secrets, in runs of 8 bytes or more. Each run first plants a secret and finds it. `pairing` and `passkey` always searched the whole memory of a child process.

| Port | Heap searched before | Heap now, all four rounds |
|---|---|---|
| cosign, pqid, seal, seal3, shares, sync, unlock, vault3 | no | nothing |
| emergency | no | nothing; the test's own entry had left 12 of a passphrase's 28 bytes, mended |
| vault | no | nothing; the test's own entry had left 16 of a password's 32 bytes, mended |
| pairing | yes; with clang by pairing.md | nothing (the ephemeral scalar, Montgomery form, on the stack, as before) |
| passkey | yes; no clang run of that search found in its report | nothing, nor on the stack |

`blob`, `device`, `share` and `vaults` have their ECDH done by the Rust side; their tests search all memory. Whole harnesses passed with both back ends: on 0.0.22 and 0.0.23: `device` with 100,000 cases for each of two seeds, `blob`, `share` and `vaults` with 5,000 of one. `quick`: short-texts.md.

**Both leftovers were in `blood/<port>/seam.blood`, the entry the harness calls, not in the port.** The first 16 bytes of a freed block are written over by Blood's allocator, so what is left of a secret begins at its 17th byte: a search for its beginning, or for bytes that
start before the 17th, finds nothing.

**Limits.** One set of secrets for some programs, a few for others; what one operation left is found again after the next; registers are not looked at.
