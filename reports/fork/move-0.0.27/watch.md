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

## Broken copies

- The library's, for the watch's calls (`STEP=broken checks/watch/run.sh`): **36 of 36 caught**, with the same counts as on 0.0.22.
- The phone's engine (`checks/watch/phone/broken.py`), the watch on Rust: **37 of 37 caught**.

## Constant time, x86-64 (`harness-ct/check.sh`: valgrind follows the secrets; four builds of each port)

| Port | Result |
| --- | --- |
| P-256, P-384, FROST, ML-KEM, keys | every place reported is accepted already, in the same number |
| ML-DSA | **the check fails, and nothing leaks.** The places are the accepted ones under other names, since 0.0.27 leaves two functions on their own that 0.0.22 put into their callers |

ML-DSA, read by one reader: `pack_hint` has 24, 12, 24 and 12 of `sign_mu`'s 26, 14, 26 and 14, and `sign_mu` keeps 2. It packs the hint of a signature that is already
accepted and about to be given out. `sample_uniform4` has the 8 addresses and the 2, 5, 5 and 5 branches of `next_entries`: the public matrix from a public seed.
`accepted/mldsa.txt` was **not** changed: it holds for one compiler at a time and belongs to the move of the pin.

Does it still see a leak? Eight copies with one put in (`tools/leaky.py`): 6 reported. The other two, `p256-inverse-sign` and `frost-carry`, leak only where the optimiser
makes a branch of a mask, which the fork forbids (61e40d02d). Built with upstream's own 0.0.27 both are reported (`p256.minv`, 2 places in each build;
`edwards.times_16`, 6 in the two default ones). So the fork's option is needed on 0.0.27 as well, or the `black_box` in those places is.

arm64, which a watch has: the Wear session's look at the same calls (`checks/wear/ct`, on fork commit 907a2307) says nothing unexplained. Not repeated here.

## With the registers emptied (abfcd1d6, compiler `a74e7938…85f6`, the same bytes as the fork session's)

The probe of `checks/watch/phone/freed.c` found 8 bytes or more of a seed in ymm8 or ymm3 after 456 of 12,032 calls on f26e8fb6. On abfcd1d6: **0 of 7,597, and 0 of 7,589 in a second run**, the
general registers included; nothing on the stack, nothing in freed blocks. The phone's engine with the watch on Rust: 1,098 checks, 0 wrong. Three runs: an unlock 0.56 to 0.57 of the
released code's time, a code 0.70 to 0.72, a session 0.81 to 0.89: no slower than before beyond what runs differ by. The library is 11,208 bytes larger (15,021,072).
The broken copies, the library's cases and constant time were not run again on this commit.

## Tools fetched

The 163 packages of `harness-ct/Cargo.lock` that were not here, from crates.io, each checked by cargo against the hash in that file. Upstream's
`blood-0.0.27-linux-x86_64.tar.gz` from its release page. Both for tests alone.

Not done: `watch/speed.sh`, anything for a watch (the targets on 0.0.27 are not there yet), anything on a Mac.
