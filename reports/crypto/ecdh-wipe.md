# P-256's ECDH leaves nothing on the stack (decision 14)

2026-12-26, Linux x86-64, 4 cores, clang 18, built-in LLVM 20. An experiment; no cryptographer has reviewed it.

**What was wrong.** `p256.ecdh` left the shared x-coordinate whole on the dead stack, in the field's own (Montgomery) form, in all four builds. In `quick` built with clang up to 23 bytes of it then stood on the heap after `find_with_files` and `upsert`, on 0.0.22 and 0.0.23. That is
older than the short texts' mend. Nobody had seen it, because `quick` had never been run whole with clang.

**The mend.** As signing has it: all of it runs in `ecdh_frame`, never in a caller's frame, and `clear_ecdh` then writes over 5 KiB of stack. No value, output or primitive changes.

**The cause.** That the bytes on the heap came from this stack is shown: with the stack written over they are gone. That clang took them along in the unused bytes of short texts is likely, not proven.

| Check | 0.0.22 | 0.0.23 |
|---|---|---|
| `harness/ct/residue.sh p256 ecdh` (new), 4 builds, 6 sets of inputs | nothing on the stack; before: left in every one of the 24 | nothing |
| the same for `sign` | nothing | nothing |
| `check.sh p256`: branches on secrets | 72 places, all accepted; `ecdh`'s three are the same three under the new name `ecdh_frame` | the same |
| `quick`'s memory test, built-in and clang | passes; no longer excuses the x-coordinate on the stack | passes |

8 bytes of the coordinate stay in a register at return, in the builds for the default processor.

| Differential, 0 mismatches | Comparisons | Library, 0.0.22: built-in, clang | 0.0.23 |
|---|---:|---|---|
| p256 | 3,978,311 | `4b38d91685c3e81e`, `2f0e267cd582712f` | `976d73e7f17ac059`, `18d0f4e1e665a6ef` |
| quick | 11,659,183 | `0cdf30140cae90ce`, `adb14599e288ce55` | `2776a7ab8b78ff07`, `077b627fc6c31fd7` |

**Broken copies, 0.0.22.** The wipe taken out of `quick`'s copy: caught by its memory test (all 20 of `quick`'s caught). `p256` with a wipe that the compiler drops: `residue.sh` finds the coordinate in all 24 searches. The error inside the frame forgotten: caught, 304 mismatches.

**Other ports.** Only `quick` calls it. Twelve more hold a copy of the file (cosign, emergency, pairing, passkey, seal, seal3, shares, sshroot, sync, unlock, vault, vault3): their libraries are byte for byte the same with and without this change (0.0.22, built-in).

**Speed**, 0.0.22, of the Rust's time, two runs, before and after: `p256.ecdh` 0.49 to 0.50 in all four builds, both times. In `quick` an ECDH took 0.77 to 0.78 and takes 0.45 to 0.52, with it a rebuild of 100 logins 0.74 to 0.79 and 0.57 to 0.58; probably because the
multiplication is no longer compiled into `quick`'s own function, which was not looked into. Over 1.00 as before: `shared_item` 1.32 to 1.38 and the software key's `generate` and `from_bytes`, under 0.1 us each.

**Also here.** `vault`'s and `emergency`'s test entries wipe what they copy (heap-search.md). Their harnesses were not run whole again when this was written; the ports themselves are unchanged.
