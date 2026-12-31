# What our fork carries on 0.0.27

2026-12-30. Branch `vulti/all-0.0.27` of `vultisig/blood`: upstream's tag `v0.0.27` (635fdfc3) merged with `vulti/aes-block-0.0.25` (4b2da821f, which is `vulti/all-0.0.25` and the AES block).
The first merge differs from upstream's tag in 101 files, 4,324 lines more and 321 fewer; `std.mem.wiping` came after it. The tests are in `move-0.0.27/compiler.md`.

## The list

| What | Our commit | On 0.0.27 | Why |
|---|---|---|---|
| `@constant_time`: refuses branches and indexes on secrets | 105ff8162 | **kept** | Upstream has nothing like it. An operation it does not know, upstream's new ones too, is refused where a secret reaches it |
| `--emit KIND,ir` and the `--opt` listings | 137034d12 | **kept** | Upstream lacks it. The line that prints the count moved, because upstream deleted the function that held it (a2fbb958) |
| The wipe at a trap: every `Secret`, and arrays registered for it | b4bf3d45d | **changed** | Upstream lacks it. Our two words of the thread's block are now 48 and 49: upstream took 46 (f99aca86) and 47 (9833b93b) |
| `@scrub`: frame and registers cleared on return | 250942c65 | **changed** | Upstream lacks it. The rule about continuations is gone, since upstream deleted them (41a54ca9). Wire version 34 (upstream: 33) |
| Static libraries for Windows and Android, no `llvm-ar` needed | 71329e768 | **changed** | Upstream still refuses both. Our archive writer uses `Vec<u8>` now, since upstream deleted `ByteSink` (95ddd887). Upstream's new LTO archives for Apple are taken as they are |
| The call of a helper that only wipes is kept | a262978ec | **dropped**, its test kept | Upstream has the same barrier: a8f4aa62 |
| Masks and carries do not become branches in Release | 61e40d02d | **kept, with evidence** | Upstream does not pass those two options to LLVM. The Apple Watch session took `black_box` out of copies of two ports and watched them on x86-64: plain 0.0.27 branches on a secret in `p256.minv` (2 places, all four builds) and `frost.edwards.times_16` (6 places, two of four builds), ours in none. `move-0.0.27/watch.md`, on `vulti-wip/watch-phone` |
| A chain of inline copies is followed to its end | da5933fc6 | **kept** | Upstream still stops at a fixed depth in both places |
| A warning when `@scrub` code calls an unmarked function | c40d7392f | **kept** | It belongs to `@scrub` |
| arm64: 32- and 64-lane masks from bytes | 5f5b3f091 | **kept** | Upstream lacks it |
| `AesBlockKey`, one AES block with a public name | 4b2da821f | **kept** | Upstream lacks it |
| std: `reserve_wiping`, `wipe_spare`, `trap_wipe_begin`, `trap_wipe_end` | cab85ffb9 | **kept, and moved here** | They were in the toolkit branches only, so a compiler branch could not build what needs them |
| `std.mem.wiping`: every heap block freed while a closure runs is zeroed | 9862eec8, c4eab259 (merged in f26e8fb6) | **new, kept** | Upstream has only a debugging fill for the whole process. For codecs, whose own buffers a caller cannot reach. To offer upstream later as a feature issue |
| Registers cleared when a call leaves a library | 249d5dfa | **new, kept** | Upstream has nothing like it. A secret left in a register reaches the stack through the next C function |
| `@scrub` on Windows x64 keeps the caller's `xmm6` to `xmm15` | 249d5dfa | **mended** | A fault of our own `@scrub`, on every branch of ours that has it |
| Waits of a library's thread sleep: channels, flags, poll queues | 84a96f9c | **new, kept** | A fault of upstream's, on its plain 0.0.27 too: 50 wakings a second per waiting thread. Draft 20 |
| `android-arm64` for API 31 | abfcd1d6 | **new, kept** | Upstream: 28, where each thread-local is a call |
| Our expectations in upstream's tests | 3b7956420, f81cf33ec | **changed** | Wire version, two golden hashes, sizes, 94 diagnostic codes |

**The compiler to be pinned is `vulti/targets-0.0.27` at 565f42c7:** the list above and the targets (`android-x64`, the CPU as a constant, a directory read on Apple app systems by a public call). What each of those became: `move-0.0.27/targets.md`.

### For the next pin, not in this one

| What | Our commit | Whose |
|---|---|---|
| Every Apple processor name has AES and SHA-2. The compiler takes them as a default of `apple-m*` alone, so code for `apple-s4` hashed in software; clang 18 has both for every `apple-` name | cfbef15b, on `vulti/targets-watch` | Upstream's rule: may be offered. No target of the pin names such a processor by default, so nothing of ours is slower for it today |
| `@scrub` on `arm64_32`. It was refused for want of a "64-bit native stack", a rule written for wasm; the stack's words and the registers there are arm64's. Compiled, never run | 81d797d6, same branch | Ours alone: `@scrub` is our own. Upstream has no such target |
| A process clock on Windows, so that an idle pool sleeps (below) | `vulti/pool-clock-0.0.27` 362a7ff1 | Upstream's |


No cryptographic primitive, format, nonce, parameter or random generation of ours was changed by the merge.

## Faults of upstream's 0.0.27 that we meet

- **`std.os.write_all` in a layer is refused for Windows** unless `Stdio` and `Tty` are held; 0.0.23 and our 0.0.25 accept it. Upstream's: its own compiler refuses the same program, and we change nothing in the parts that decide it. Not mended in the fork. In our code: `std.sys.Fs.write_all`, which needs `Fs` alone. Draft: `upstream-issues-0.0.23/19-windows-write-all-reach.md`.

- **`let .Some((lease, q)) = take()` copies `q` whole when `lease` is a `linear` value.** Not new: 0.0.22, 0.0.27 and upstream's development branch of 31 December do it alike. It is so for `let … else`, `match` and `if … is`, wherever a tuple or a struct inside the variant holds a linear value; 4 MB cost 0.3 ms at each look. `let .Some(got) = take()` and then `let (lease, q) = move got` moves. Found by the iroh session. **Where we have it,** by a compiler made to refuse each such copy, with every program built through it (the core; the app for Linux, macOS, Windows, iOS, Android and wasm; the helpers but `relay`; 43 modules alone): iroh's queues and registries, all mended by 645e514f2 on `vulti-wip/climb-iroh`, after which nothing is left there; and one in the Linux reminder (`remind_linux.once`), a few short texts once a run, left as it is. `blood check` alone does not show them all. Not built through it: the watch apps' own screens, tests and checks. Draft: `upstream-issues-0.0.23/22-copy-beside-linear.md`.
- **An idle program on Windows is woken about 6 times a second by the pool's own monitor thread** while something that holds a place in the pool sits in a C call the runtime is not told of (a window's message wait). The monitor's sleep grows from 0.46 to 5 s when the process uses no CPU time, and `std.rt.proc_cpu_ns` is 0 on Windows, so it never grows. The Windows session counted 28 to 36 in 5 s on real x64 and arm64. On Linux, one job in `usleep`: 2 in 5 s, and 32 with that clock made to answer 0. Upstream's development branch of 30 December (5bf70f89) has the same line. **Mended on `vulti/pool-clock-0.0.27` (362a7ff1, one commit on 565f42c7, for the next pin):** the clock asks `GetProcessTimes`. The same program for `windows-x64` under Wine 9.0, one job in `Sleep`: 32 wakings in 5 s before, 4 after, the same in each of 4 runs; the 780 tests of `std/rt` and of the telemetry pass on Linux. **The Windows session counted the app on real Windows,** a release build at rest, no vault, from 25 s after the start, wakings in 5 s: the pool's thread 29 to 35 before and 1 after; the whole program 44 and 14 on x64, 43 and 13 on arm64 (the middle of five starts). Processor time 0 to 16 ms either way. The compiler's whole suite was not run on this commit; the library's bytes change a little on every target. Draft: `upstream-issues-0.0.23/21-windows-process-clock.md`.

## No wipe is lost

Lines with each word in `compiler`, `std` and `pkg`, tests and pages left out:

| Word | v0.0.25 | ours on 0.0.25 | v0.0.27 | ours on 0.0.27 |
|---|---|---|---|---|
| `volatile_zero` | 463 | 468 | 495 | 504 |
| `trap_wipe` | 0 | 99 | 0 | 109 |
| `wipe_on_trap` | 0 | 6 | 0 | 6 |
| the wipe of everything at a trap (`TRAP_WIPE_ALL_IR`) | 0 | 3 | 0 | 3 |
| `@scrub` | 0 | 26 | 0 | 25 |
| `@constant_time` | 0 | 33 | 0 | 33 |
| `reserve_wiping`, `wipe_spare`, `trap_wipe_begin`, `trap_wipe_end` | 0 | 0 | 0 | 1, 1, 2, 2 |

The one `@scrub` less is the error text about continuations. Of the 4,271 lines our 0.0.25 commits added, each one that is not in the merge word for word was looked at: all were replaced for a reason in the list above. The table is of the merge itself; `std.mem.wiping` adds to it and takes nothing away. The toolkit's wipes, with the clearing of the colour glyph texture, are the toolkit branch's to count.
