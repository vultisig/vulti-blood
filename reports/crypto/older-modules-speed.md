# Speed of the older modules against Rust

`BLOOD-SPEED.md` (decision 13) for the modules ported on the Mac that
`linux-all-modules.md` found over 1.00, but for those of the quick session.
Nothing here ships and nothing is production ready. 2026-12-25, Linux x86-64
(a shared cloud machine, Xeon 2.30 GHz, 4 cores), nothing else of mine running
while timing. **Nothing was run on a Mac.**

## How it was measured

- Rust: `vulti-core` at each harness's pin, `opt-level` 3 and `lto = true`, as
  the repo's and Vulti's release profile has it. Blood: `--release` by its own
  LLVM, what a release build uses; "clang" is the same source with
  `BLOOD_RELEASE_CC=clang` (18.1.3).
- `harness-<module>/src/bin/<module>-speed.rs` and
  `harness-<module>/bench/bench.blood`: each operation in a small loop of its
  own on both sides, on inputs read once, each side timing its own loop. The
  Blood loops are in a library of their own (`scripts/bench-lib.sh`), so the one
  that is checked does not have them.
- A run is the median of 31 rounds of each side in turns (9 where one takes over
  20 ms). "Now" is the middle one of three runs, and their range; "Before" and
  "clang" the middle one of three. The microseconds of two columns come from
  different minutes and the machine's speed moves: compare the ratios.
- The older benchmarks (`baseline`) also time each side's glue: reading JSON,
  framing answers. That is where some of the ratios in `linux-all-modules.md`
  come from (`password_bits` 1.55 there is 0.45 alone).

Broken copies: `scripts/broken.py` with `harness-<module>/broken.txt`.

```
scripts/bench-lib.sh health /tmp/b
VB_BENCH_LIB=/tmp/b/libhealth.so cargo run --release -p vb-health --bin health-speed
scripts/build-blood.sh health && cargo test --release -p vb-health
VB_DIFF_SEED=20261225 VB_DIFF_VAULTS=10000 VB_DIFF_CASES=200000 cargo test --release -p vb-health --test differential
scripts/broken.py health /tmp/broken <the built test programs>
```

**Two commits of Vulti that `harness-agent-blood` and `harness-agent-tools` pin
(`7d46538e`, `c21eef67`) cannot be fetched from GitHub any more**, so cargo could
not resolve the workspace here. I built the harnesses in a workspace of links
without those two; the crates' versions are those of `Cargo.lock`.

## health

**Nothing is over 1.00.** `estimate_bits` of 13 characters 4.6 to 0.16, `analyze` of
one login 15 to 0.46.

| Operation | Rust µs | Blood before µs | Blood now µs | Before | Now (three runs) | Now, clang |
|---|--:|--:|--:|--:|--:|--:|
| breach_prefix, 13 characters | 0.100 | 0.065 | 0.051 | 0.57 | 0.51 (0.41 to 0.53) | 0.51 |
| breach_prefix, 480 characters | 0.512 | 0.323 | 0.388 | 0.79 | 0.76 (0.76 to 0.76) | 0.75 |
| breach_count, a reply of 900 lines | 32.936 | 19.481 | 5.798 | 1.35 | 0.18 (0.18 to 0.35) | 0.35 |
| change_password_url, accounts.example.co.uk | 0.381 | 0.173 | 0.274 | 0.79 | 0.72 (0.71 to 0.76) | 0.77 |
| change_password_url, 192.168.0.1:8443 | 0.457 | 0.338 | 0.319 | 0.71 | 0.70 (0.68 to 0.71) | 0.71 |
| change_password_url, [2001:db8::1] | 0.283 | 0.097 | 0.101 | 0.35 | 0.36 (0.34 to 0.36) | 0.36 |
| estimate_bits, 0 characters: | 0.126 | 36.128 | 0.055 | 264 | 0.44 (0.43 to 0.45) | 0.45 |
| estimate_bits, 1 characters: a | 0.173 | 36.102 | 0.102 | 206 | 0.59 (0.51 to 0.59) | 0.59 |
| estimate_bits, 13 characters: BridgeOrbit4. | 17.070 | 42.616 | 2.786 | 4.59 | 0.16 (0.16 to 0.16) | 0.16 |
| estimate_bits, 13 characters: Tr0ub4dor&3xQ | 7.796 | 39.736 | 2.239 | 9.73 | 0.29 (0.29 to 0.29) | 0.30 |
| estimate_bits, 20 characters: x7Kp9vQ2mTfe4#Lz81Wq | 17.959 | 43.391 | 4.334 | 4.71 | 0.24 (0.24 to 0.24) | 0.24 |
| estimate_bits, 28 characters: correct horse batter | 10.641 | 45.748 | 2.682 | 3.94 | 0.25 (0.25 to 0.26) | 0.25 |
| estimate_bits, 20006 characters: qwertyuiop-Zx9qwerty | 2,120 | 1,547 | 1,339 | 0.68 | 0.63 (0.63 to 0.88) | 0.63 |
| breach_prefixes, 0 logins | 0.012 | 0.004 | 0.004 | 0.28 | 0.34 (0.33 to 0.35) | 0.33 |
| analyze, 0 logins | 0.015 | 36.768 | 0.002 | 2,050 | 0.12 (0.12 to 0.16) | 0.12 |
| analyze_with_usage, 0 logins | 0.013 | 36.167 | 0.004 | 2,458 | 0.35 (0.35 to 0.45) | 0.37 |
| breach_prefixes, 1 logins | 0.140 | 0.074 | 0.062 | 0.48 | 0.44 (0.44 to 0.45) | 0.44 |
| analyze, 1 logins | 3.582 | 39.487 | 1.636 | 14.64 | 0.46 (0.45 to 0.46) | 0.44 |
| analyze_with_usage, 1 logins | 2.766 | 42.928 | 1.242 | 14.30 | 0.45 (0.44 to 0.46) | 0.46 |
| breach_prefixes, 50 logins | 7.886 | 4.370 | 3.053 | 0.59 | 0.39 (0.38 to 0.39) | 0.43 |
| analyze, 50 logins | 1,420 | 796.4 | 429.4 | 0.57 | 0.30 (0.29 to 0.30) | 0.29 |
| analyze_with_usage, 50 logins | 1,385 | 842.2 | 429.8 | 0.58 | 0.31 (0.30 to 0.32) | 0.30 |
| breach_prefixes, 5000 logins | 1,551 | 1,121 | 792.6 | 0.70 | 0.51 (0.50 to 0.52) | 0.51 |
| analyze, 5000 logins | 156,866 | 86,662 | 67,509 | 0.58 | 0.43 (0.42 to 0.43) | 0.41 |
| analyze_with_usage, 5000 logins | 164,921 | 89,360 | 73,370 | 0.59 | 0.44 (0.43 to 0.44) | 0.44 |

**What was done**
- The two word lists were made into sets at every call (36 µs; the Rust does it
  once a process). They are a constant table now (`table.blood`, written by
  `tools/data.rs`): a word is a number (its letters the digits of base 27), its
  place comes of one multiplication and one shift per bucket, and no two words
  share one. Forwards and backwards are counted along letter by letter, with no
  texts made. Two tests check the table against the lists.
- Where an ASCII character is on the three keyboards is a constant table.
- Only five characters of a SHA-1 are written in hex, not forty; the prefixes
  are sorted as numbers; the lines of a reply are found by `find_byte`.
- An empty vault is answered at once.

**Rerun after the last change:** 860,008 comparisons over two seeds, 0
mismatches; with clang one seed, 430,004, 0 mismatches; the vectors (802), the
other tests of the harness, the wipe checks; 20 of 20 broken copies caught; 28
Blood tests.

**Secrets.** The port was not constant time and is not now, like the Rust: words
of a password are looked up in tables by their value on both sides. The number a
word becomes (up to 13 letters of a password) is overwritten after use like the
bytes before it; the wipe checks look for the password as text and would not
find a copy of the number in a register or a spill.

## genpass

**Nothing is over 1.00.** `generate_password` 1.99 to 0.81. `crack_times` is within
a few hundredths of 1.00 (single runs 0.83 to 1.29, at 2 to 4 ns); it was not changed.

| Operation | Rust µs | Blood before µs | Blood now µs | Before | Now (three runs) | Now, clang |
|---|--:|--:|--:|--:|--:|--:|
| password_bits, the default | 0.003 | 0.001 | 0.001 | 0.45 | 0.46 (0.46 to 0.46) | 0.45 |
| crack_times, the default | 0.002 | 0.002 | 0.002 | 0.99 | 0.96 (0.96 to 1.04) | 0.97 |
| strength_line, the default | 0.122 | 0.099 | 0.075 | 0.81 | 0.62 (0.56 to 0.62) | 0.61 |
| generate_password, the default | 0.025 | 0.056 | 0.021 | 1.99 | 0.81 (0.81 to 0.82) | 0.81 |
| generate_password, the default, the system's random | 1.011 | 0.390 | 0.340 | 0.38 | 0.34 (0.33 to 0.36) | 0.34 |
| password_bits, 5 bare words | 0.002 | 0.001 | 0.001 | 0.59 | 0.59 (0.56 to 0.59) | 0.59 |
| crack_times, 5 bare words | 0.003 | 0.003 | 0.002 | 0.83 | 0.84 (0.83 to 1.06) | 0.84 |
| strength_line, 5 bare words | 0.145 | 0.132 | 0.075 | 0.90 | 0.51 (0.47 to 0.51) | 0.51 |
| generate_password, 5 bare words | 0.032 | 0.071 | 0.020 | 2.02 | 0.63 (0.63 to 0.66) | 0.64 |
| generate_password, 5 bare words, the system's random | 1.054 | 0.424 | 0.347 | 0.39 | 0.33 (0.32 to 0.34) | 0.33 |
| password_bits, 10 words | 0.003 | 0.001 | 0.001 | 0.46 | 0.46 (0.46 to 0.53) | 0.45 |
| crack_times, 10 words | 0.004 | 0.004 | 0.003 | 0.94 | 0.93 (0.93 to 1.29) | 0.91 |
| strength_line, 10 words | 0.056 | 0.034 | 0.030 | 0.53 | 0.54 (0.52 to 0.54) | 0.53 |
| generate_password, 10 words | 0.064 | 0.155 | 0.034 | 1.86 | 0.52 (0.52 to 0.54) | 0.55 |
| generate_password, 10 words, the system's random | 2.481 | 0.562 | 0.349 | 0.20 | 0.14 (0.14 to 0.15) | 0.15 |
| human_duration: under a second | 0.015 | 0.001 | 0.003 | 0.18 | 0.17 (0.16 to 0.17) | 0.17 |
| human_duration: 45 seconds | 0.043 | 0.033 | 0.033 | 0.75 | 0.78 (0.60 to 0.80) | 0.78 |
| human_duration: 10 hours | 0.044 | 0.038 | 0.037 | 0.84 | 0.84 (0.65 to 0.86) | 0.81 |
| human_duration: 7 months | 0.044 | 0.039 | 0.035 | 0.78 | 0.80 (0.53 to 0.81) | 0.77 |
| human_duration: 11,000 years | 0.079 | 0.108 | 0.039 | 1.32 | 0.49 (0.44 to 0.50) | 0.50 |
| human_duration: 4.8 million years | 0.143 | 0.059 | 0.053 | 0.35 | 0.37 (0.32 to 0.37) | 0.37 |
| human_duration: 23 billion years | 0.107 | 0.071 | 0.054 | 0.48 | 0.50 (0.50 to 0.57) | 0.50 |
| human_duration: more than a trillion years | 0.015 | 0.017 | 0.008 | 0.72 | 0.55 (0.55 to 0.58) | 0.54 |

The Rust leaves wiping the password to its caller; the benchmark wipes on both
sides. "The system's random": Blood asks the system once a password, the Rust once
a draw.

**What was done**
- Each word is one constant of eight bytes, its capital already set: one load and
  one store instead of a checked piece of a text, copied.
- `generate_password` gives a linear `Password` instead of a
  `std.crypto.Secret<Bytes>`: the same rules (no printing, no copying, no leaving it
  unwiped), one block of memory instead of two. The test that counts blocks says
  1 now.
- The digits are written without dividing by a variable; "11,000 years" is put
  together in place.

Same bytes for the same draws, and the same draws taken: the harness compares how
many random bytes were used.

**Rerun after the last change:** 6,000,000 comparisons over two seeds, 0
mismatches; with clang one seed, 3,000,000, 0 mismatches; the vectors (2,438), the
statistics, the wipe checks; 13 of 13 broken copies caught; 12 Blood tests.

**Secrets.** Which word is loaded depends on the draw, as before and as in the Rust.
