# The Apple Watch's core on 0.0.27

2026-12-30, Linux x86-64, 4 cores. Compiler `vulti/all-0.0.27` f26e8fb6, built here from upstream's 0.0.27 (`cf8ed842…`, as in its `SHA256SUMS`): the
same bytes as the fork session's, `ac131dc7…af4`. No source line was changed. **No pin moved.** Nothing ships; no cryptographer has reviewed the core.

| What | On 0.0.27 | On 0.0.22 |
| --- | --- | --- |
| Library cases (cosign, pairing, key, log; 2 seeds), own and clang back ends | 502,857 each, 0 wrong, 0 traps | the same |
| A phone and a watch over the C interface (`talk`) | 3,360 checks each, 0 wrong | the same |
| The phone's engine with 26.9's watch Swift, on Rust and on Blood (`checks/watch/phone.sh`) | 1,098 checks each, 0 wrong | the same |
| Time against the released code: unlock, code, session | 0.52 to 0.57, 0.93 to 0.95, 0.68 to 0.83 | 0.56 to 0.57, 0.71 to 0.73, 0.76 to 0.91 |
| Secrets in freed blocks, and on the stack after a call | 0 and 0 | 0 and 0 |
| The Mac library with the test's 3 functions, bytes | 15,009,864 | 18,428,088 |

The times on 0.0.27 were taken with other work running and are to be taken again on a quiet machine: the code's went up against 0.0.22's.

Not done: the broken copies, `watch/speed.sh`, constant-time reading, anything for a watch (the targets on 0.0.27 are not there yet), anything on a Mac.
