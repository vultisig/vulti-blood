# The Apple Watch's core on 0.0.27

2026-12-30, Linux x86-64, 4 cores. Compiler `vulti/all-0.0.27` f26e8fb6, built here from upstream's 0.0.27 (`cf8ed842…`, as in its `SHA256SUMS`): the
same bytes as the fork session's, `ac131dc7…af4`. No source line was changed. **No pin moved.** Nothing ships; no cryptographer has reviewed the core.

| What | On 0.0.27 | On 0.0.22 |
| --- | --- | --- |
| Library cases (cosign, pairing, key, log; 2 seeds), own and clang back ends | 502,857 each, 0 wrong, 0 traps | the same |
| A phone and a watch over the C interface (`talk`) | 3,360 checks each, 0 wrong | the same |
| The phone's engine with 26.9's watch Swift, on Rust and on Blood (`checks/watch/phone.sh`) | 1,098 checks each, 0 wrong | the same |
| Time against the released code: unlock, code, session | 0.55 to 0.56, 0.70 to 0.72, 0.81 to 0.86 | 0.56 to 0.57, 0.71 to 0.72, 0.82 to 0.83 |
| Secrets in freed blocks, and on the stack after a call | 0 and 0 | 0 and 0 |
| The Mac library with the test's 3 functions, bytes | 15,009,864 | 18,428,088 |

Times: three runs of each in turn with nothing else running, medians of 100 (sessions 20).

**Seen in the app, not in the watch:** with this compiler, the toolkit f29d7ce1 and one line of it changed (`View.col_rev` needs `Msg: std.Storable`), the app's
fast tests pass 771 of 772. `wipe_copies_tests`, "a network's join code …", finds 194 to 197 copies where at most 139 are allowed. It fails on main 713ef220
 without the watch's change too. Whether the compiler, the toolkit or the pair of them does it was not looked into; on 0.0.25 it was not run here.

Not done: the broken copies, `watch/speed.sh`, constant-time reading, anything for a watch (the targets on 0.0.27 are not there yet), anything on a Mac.
