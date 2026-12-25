# Speed of the older modules against Rust

`BLOOD-SPEED.md` (decision 13) for the modules ported on the Mac that
`linux-all-modules.md` found over 1.00, but for those of the quick session.
Frozen since (decision 15): rows under about 20 ns that are over 1.00 are at the floor of what
a call costs, and are recorded, not worked on.
Nothing here ships and nothing is production ready. 2026-12-25, Linux x86-64
(a shared cloud machine, Xeon 2.30 GHz, 4 cores), nothing else of mine running
while timing. **Nothing was run on a Mac.**

## How it was measured

- Rust: `vulti-core` at each harness's pin, `opt-level` 3 and `lto = true`, as
  the repo's and Vulti's release profile has it. Blood: `--release`, in
  two builds. "clang" is `--emit cdylib`, which on Linux is always compiled by
  clang 18.1.3 with thin LTO. "Built-in" is Blood's own LLVM, which only
  `--emit staticlib` uses, linked into a shared library (`scripts/builtin-lib.sh`).
- `harness-<module>/src/bin/<module>-speed.rs` and
  `harness-<module>/bench/bench.blood`: each operation in a small loop of its
  own on both sides, on inputs read once, each side timing its own loop. The
  Blood loops are in a library of their own (`scripts/bench-lib.sh`), so the one
  that is checked does not have them.
- A run is the median of 31 rounds of each side in turns (9 where one takes over
  20 ms). "Now" is the middle one of three runs, and their range; "before"
  the middle one of three. The microseconds of two columns come from
  different minutes and the machine's speed moves: compare the ratios.
- The older benchmarks (`baseline`) also time each side's glue: reading JSON,
  framing answers. That is where some of the ratios in `linux-all-modules.md`
  come from (`password_bits` 1.55 there is 0.45 alone).

**Correction.** Up to `f3151ee` this report called the cdylib "Blood's own LLVM" and
had a second column "clang", built with `BLOOD_RELEASE_CC=clang`. That variable does
nothing for a cdylib: the two libraries were the same bytes, so the second column and
the "with clang one seed" runs were repeats, and the built-in back end had not been
measured or tested. Both are done now. The clang figures were right but for their name.
The built-in back end is slower in some calls of a few nanoseconds; each section says
where it is over 1.00.

The first 16 digits of the SHA-256 of each library that was checked (the timed ones have
the bench's loops beside them):

| Module | clang (cdylib) | built-in (from the archive) |
|---|---|---|
| health | `ac048f5661b6388c` | `a8eacd1dd0b3d9a3` |
| genpass | `389e16379bc25fcf` | `b818ac7dd7088959` |
| item | `e72528d4875aad68` | `e061b07735dd0240` |
| merge | `35e281d903ff1469` | `e5d0a1737e21b7b0` |
| totp | `3a0fd6ef9bb85ce5` | `2b0961647fdf80d9` |
| behind | `4c596ccc83ecf8f7` | `9dc6e7b520242768` |
| code_import | `9c9f9163e25e341a` | `2a2db8cfbe4484c6` |
| idscan | `47c4fcb5bda7b8a0` | `cd453ccf5ec8e68b` |
| picture | `f9b4c9b437083379` | `5b4bf2f6839cc1bd` |
| picture_key | `0759749c96128908` | `e0748b0b4ab70d7c` |
| picture_gallery | `17dafbfb2d99474f` | `6570beec626855e6` |

Broken copies: `scripts/broken.py` with `harness-<module>/broken.txt`, on the clang
build only.

```
scripts/bench-lib.sh health /tmp/b
VB_BENCH_LIB=/tmp/b/libhealth.so cargo run --release -p vb-health --bin health-speed
scripts/build-blood.sh health && cargo test --release -p vb-health
VB_DIFF_SEED=20261225 VB_DIFF_VAULTS=10000 VB_DIFF_CASES=200000 cargo test --release -p vb-health --test differential
scripts/builtin-lib.sh blood/health health /tmp/b/health.so    # then VB_BLOOD_LIB_HEALTH=/tmp/b/health.so
VB_BACK_END=builtin scripts/bench-lib.sh health /tmp/b-builtin
scripts/broken.py health /tmp/broken <the built test programs>
```

**Two commits of Vulti that `harness-agent-blood` and `harness-agent-tools` pin
(`7d46538e`, `c21eef67`) cannot be fetched from GitHub any more**, so cargo could
not resolve the workspace here. I built the harnesses in a workspace of links
without those two; the crates' versions are those of `Cargo.lock`.

## health

**Nothing is over 1.00, with either back end.** `estimate_bits` of 13 characters 4.6 to 0.16, `analyze` of
one login 15 to 0.46.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| breach_prefix, 13 characters | 0.100 | 0.065 | 0.051 | 0.57 | 0.51 (0.41 to 0.53) | - | 0.54 (0.54 to 0.55) |
| breach_prefix, 480 characters | 0.512 | 0.323 | 0.388 | 0.79 | 0.76 (0.76 to 0.76) | - | 0.77 (0.77 to 0.77) |
| breach_count, a reply of 900 lines | 32.936 | 19.481 | 5.798 | 1.35 | 0.18 (0.18 to 0.35) | - | 0.37 (0.37 to 0.37) |
| change_password_url, accounts.example.co.uk | 0.381 | 0.173 | 0.274 | 0.79 | 0.72 (0.71 to 0.76) | - | 0.82 (0.81 to 0.83) |
| change_password_url, 192.168.0.1:8443 | 0.457 | 0.338 | 0.319 | 0.71 | 0.70 (0.68 to 0.71) | - | 0.74 (0.74 to 0.75) |
| change_password_url, [2001:db8::1] | 0.283 | 0.097 | 0.101 | 0.35 | 0.36 (0.34 to 0.36) | - | 0.40 (0.39 to 0.40) |
| estimate_bits, 0 characters: | 0.126 | 36.128 | 0.055 | 264 | 0.44 (0.43 to 0.45) | - | 0.48 (0.47 to 0.48) |
| estimate_bits, 1 characters: a | 0.173 | 36.102 | 0.102 | 206 | 0.59 (0.51 to 0.59) | - | 0.58 (0.58 to 0.58) |
| estimate_bits, 13 characters: BridgeOrbit4. | 17.070 | 42.616 | 2.786 | 4.59 | 0.16 (0.16 to 0.16) | - | 0.14 (0.14 to 0.15) |
| estimate_bits, 13 characters: Tr0ub4dor&3xQ | 7.796 | 39.736 | 2.239 | 9.73 | 0.29 (0.29 to 0.29) | - | 0.28 (0.28 to 0.29) |
| estimate_bits, 20 characters: x7Kp9vQ2mTfe4#Lz81Wq | 17.959 | 43.391 | 4.334 | 4.71 | 0.24 (0.24 to 0.24) | - | 0.23 (0.23 to 0.24) |
| estimate_bits, 28 characters: correct horse batter | 10.641 | 45.748 | 2.682 | 3.94 | 0.25 (0.25 to 0.26) | - | 0.25 (0.24 to 0.25) |
| estimate_bits, 20006 characters: qwertyuiop-Zx9qwerty | 2,120 | 1,547 | 1,339 | 0.68 | 0.63 (0.63 to 0.88) | - | 0.63 (0.63 to 0.63) |
| breach_prefixes, 0 logins | 0.012 | 0.004 | 0.004 | 0.28 | 0.34 (0.33 to 0.35) | - | 0.33 (0.33 to 0.33) |
| analyze, 0 logins | 0.015 | 36.768 | 0.002 | 2,050 | 0.12 (0.12 to 0.16) | - | 0.10 (0.09 to 0.10) |
| analyze_with_usage, 0 logins | 0.013 | 36.167 | 0.004 | 2,458 | 0.35 (0.35 to 0.45) | - | 0.36 (0.33 to 0.36) |
| breach_prefixes, 1 logins | 0.140 | 0.074 | 0.062 | 0.48 | 0.44 (0.44 to 0.45) | - | 0.46 (0.44 to 0.46) |
| analyze, 1 logins | 3.582 | 39.487 | 1.636 | 14.64 | 0.46 (0.45 to 0.46) | - | 0.47 (0.47 to 0.48) |
| analyze_with_usage, 1 logins | 2.766 | 42.928 | 1.242 | 14.30 | 0.45 (0.44 to 0.46) | - | 0.47 (0.46 to 0.47) |
| breach_prefixes, 50 logins | 7.886 | 4.370 | 3.053 | 0.59 | 0.39 (0.38 to 0.39) | - | 0.44 (0.44 to 0.44) |
| analyze, 50 logins | 1,420 | 796.4 | 429.4 | 0.57 | 0.30 (0.29 to 0.30) | - | 0.32 (0.32 to 0.33) |
| analyze_with_usage, 50 logins | 1,385 | 842.2 | 429.8 | 0.58 | 0.31 (0.30 to 0.32) | - | 0.33 (0.33 to 0.34) |
| breach_prefixes, 5000 logins | 1,551 | 1,121 | 792.6 | 0.70 | 0.51 (0.50 to 0.52) | - | 0.56 (0.55 to 0.59) |
| analyze, 5000 logins | 156,866 | 86,662 | 67,509 | 0.58 | 0.43 (0.42 to 0.43) | - | 0.43 (0.43 to 0.43) |
| analyze_with_usage, 5000 logins | 164,921 | 89,360 | 73,370 | 0.59 | 0.44 (0.43 to 0.44) | - | 0.45 (0.44 to 0.45) |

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
mismatches; on the built-in back end one seed, 409,806, 0 mismatches; the vectors (802), the
other tests of the harness, the wipe checks; 20 of 20 broken copies caught; 28
Blood tests.

**Secrets.** The port was not constant time and is not now, like the Rust: words
of a password are looked up in tables by their value on both sides. The number a
word becomes (up to 13 letters of a password) is overwritten after use like the
bytes before it; the wipe checks look for the password as text and would not
find a copy of the number in a register or a spill.

## genpass

**Nothing is over 1.00 but `crack_times` of 10 words with clang** (1.16, single runs 0.93
to 1.32, at 4 ns; its other rows are under). It was not changed. `generate_password`
1.99 to 0.80. On the built-in back end `password_bits` was at 4.0 to 8.4 (24 ns): it
took the logarithms of constants each time, which clang works out beforehand. They are
constants of the module now, and it is at 0.44 to 0.59.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| password_bits, the default | 0.003 | 0.001 | 0.001 | 0.45 | 0.45 (0.45 to 0.47) | - | 0.44 (0.43 to 0.45) |
| crack_times, the default | 0.002 | 0.002 | 0.002 | 0.99 | 0.99 (0.96 to 1.22) | - | 0.78 (0.77 to 0.98) |
| strength_line, the default | 0.132 | 0.099 | 0.080 | 0.81 | 0.61 (0.55 to 0.61) | - | 0.64 (0.59 to 0.64) |
| generate_password, the default | 0.026 | 0.056 | 0.021 | 1.99 | 0.80 (0.79 to 0.83) | - | 0.87 (0.84 to 1.06) |
| generate_password, the default, the system's random | 1.035 | 0.390 | 0.341 | 0.38 | 0.33 (0.33 to 0.35) | - | 0.35 (0.34 to 0.35) |
| password_bits, 5 bare words | 0.002 | 0.001 | 0.001 | 0.59 | 0.58 (0.52 to 0.60) | - | 0.59 (0.57 to 0.60) |
| crack_times, 5 bare words | 0.003 | 0.003 | 0.003 | 0.83 | 0.86 (0.84 to 1.19) | - | 0.68 (0.67 to 0.92) |
| strength_line, 5 bare words | 0.164 | 0.132 | 0.081 | 0.90 | 0.50 (0.45 to 0.51) | - | 0.46 (0.46 to 0.53) |
| generate_password, 5 bare words | 0.035 | 0.071 | 0.023 | 2.02 | 0.66 (0.63 to 0.66) | - | 0.77 (0.68 to 0.92) |
| generate_password, 5 bare words, the system's random | 1.470 | 0.424 | 0.489 | 0.39 | 0.33 (0.32 to 0.33) | - | 0.34 (0.33 to 0.34) |
| password_bits, 10 words | 0.003 | 0.001 | 0.001 | 0.46 | 0.46 (0.46 to 0.49) | - | 0.45 (0.45 to 0.45) |
| crack_times, 10 words | 0.004 | 0.004 | 0.005 | 0.94 | 1.16 (0.93 to 1.32) | - | 0.75 (0.72 to 0.92) |
| strength_line, 10 words | 0.106 | 0.034 | 0.056 | 0.53 | 0.53 (0.50 to 0.53) | - | 0.57 (0.55 to 0.57) |
| generate_password, 10 words | 0.124 | 0.155 | 0.063 | 1.86 | 0.51 (0.50 to 0.54) | - | 0.60 (0.54 to 0.65) |
| generate_password, 10 words, the system's random | 3.405 | 0.562 | 0.501 | 0.20 | 0.15 (0.15 to 0.15) | - | 0.15 (0.15 to 0.16) |
| human_duration: under a second | 0.014 | 0.001 | 0.003 | 0.18 | 0.20 (0.16 to 0.20) | - | 0.17 (0.17 to 0.20) |
| human_duration: 45 seconds | 0.082 | 0.033 | 0.047 | 0.75 | 0.57 (0.55 to 0.77) | - | 0.76 (0.61 to 0.80) |
| human_duration: 10 hours | 0.080 | 0.038 | 0.052 | 0.84 | 0.66 (0.63 to 0.84) | - | 0.87 (0.67 to 0.90) |
| human_duration: 7 months | 0.085 | 0.039 | 0.053 | 0.78 | 0.62 (0.59 to 0.79) | - | 0.81 (0.62 to 0.82) |
| human_duration: 11,000 years | 0.143 | 0.108 | 0.062 | 1.32 | 0.44 (0.39 to 0.49) | - | 0.49 (0.41 to 0.50) |
| human_duration: 4.8 million years | 0.268 | 0.059 | 0.091 | 0.35 | 0.34 (0.32 to 0.37) | - | 0.38 (0.33 to 0.38) |
| human_duration: 23 billion years | 0.184 | 0.071 | 0.086 | 0.48 | 0.47 (0.44 to 0.50) | - | 0.52 (0.47 to 0.53) |
| human_duration: more than a trillion years | 0.025 | 0.017 | 0.017 | 0.72 | 0.68 (0.54 to 0.75) | - | 0.78 (0.76 to 0.83) |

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

**Rerun after the last change:** 3,000,000 comparisons over two seeds, 0
mismatches; on the built-in back end one seed, 500,000, 0 mismatches; the vectors (2,438), the
statistics, the wipe checks; 13 of 13 broken copies caught; 12 Blood tests.

**Secrets.** Which word is loaded depends on the draw, as before and as in the Rust.

## item

**SLOW in one case: reading an item of 70 KB whose 200 fields each hold escapes
and letters that are not ASCII**, 1.03 to 1.18 of Rust's time (to 1.24 on the built-in back end), and so what
reads one first (`with_photos` of it, 1.17). That time is the shared JSON reader's
(below). Of the rest nothing is over 1.00 with clang but by a
hundredth. **On the built-in back end `kind` is at 1.6 to 2.2** (1 to 3 ns, a call that
does next to nothing), and `id_name`, `wifi_qr` and `card_network` of the odd input at
1.06 to 1.12.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| read, a card | 0.765 | 0.687 | 0.637 | 0.78 | 0.83 (0.83 to 0.97) | 0.80 | 0.80 (0.77 to 0.85) |
| written, a card | 0.259 | 0.238 | 0.231 | 1.12 | 0.89 (0.87 to 0.95) | 1.18 | 0.87 (0.83 to 0.89) |
| read, with_photos, a card | 1.272 | 0.701 | 1.026 | 0.84 | 0.81 (0.79 to 0.82) | 0.86 | 0.80 (0.78 to 0.83) |
| field, a card | 0.015 | 0.006 | 0.009 | 0.77 | 0.59 (0.58 to 0.69) | 0.74 | 0.72 (0.57 to 0.73) |
| photos, a card | 0.029 | 0.016 | 0.018 | 0.87 | 0.59 (0.54 to 0.65) | 0.88 | 0.76 (0.56 to 0.86) |
| id_name, a card | 0.075 | 0.051 | 0.045 | 1.06 | 0.60 (0.57 to 0.64) | 1.07 | 0.68 (0.65 to 0.70) |
| photo_label, a card | 0.237 | 0.190 | 0.127 | 0.90 | 0.54 (0.53 to 0.58) | 0.92 | 0.51 (0.49 to 0.52) |
| display_title, a card | 0.203 | 0.165 | 0.121 | 0.95 | 0.60 (0.58 to 0.60) | 0.99 | 0.55 (0.55 to 0.56) |
| auto_title, a card | 0.238 | 0.163 | 0.151 | 0.94 | 0.64 (0.59 to 0.64) | 0.98 | 0.55 (0.55 to 0.56) |
| search_text, a card | 0.315 | 0.239 | 0.164 | 0.89 | 0.52 (0.49 to 0.55) | 0.95 | 0.53 (0.47 to 0.53) |
| wifi_qr, a card | 0.003 | 0.002 | 0.002 | 0.69 | 0.68 (0.64 to 0.69) | 0.69 | 0.70 (0.69 to 0.81) |
| read, an ID | 0.759 | 0.552 | 0.635 | 0.80 | 0.84 (0.83 to 0.85) | 0.81 | 0.80 (0.78 to 0.89) |
| written, an ID | 0.253 | 0.204 | 0.201 | 1.12 | 0.80 (0.77 to 0.89) | 1.16 | 0.72 (0.71 to 0.76) |
| read, with_photos, an ID | 1.126 | 0.724 | 0.951 | 0.86 | 0.84 (0.76 to 0.89) | 0.89 | 0.83 (0.80 to 0.90) |
| field, an ID | 0.007 | 0.013 | 0.004 | 1.97 | 0.54 (0.53 to 0.60) | 1.98 | 0.55 (0.51 to 0.56) |
| photos, an ID | 0.069 | 0.045 | 0.036 | 0.74 | 0.52 (0.50 to 0.52) | 0.74 | 0.50 (0.50 to 0.53) |
| id_name, an ID | 0.112 | 0.089 | 0.098 | 1.63 | 0.88 (0.87 to 0.89) | 1.74 | 0.87 (0.87 to 0.87) |
| photo_label, an ID | 0.234 | 0.110 | 0.120 | 1.05 | 0.51 (0.48 to 0.56) | 1.09 | 0.52 (0.50 to 0.53) |
| display_title, an ID | 0.113 | 0.105 | 0.104 | 1.55 | 0.92 (0.91 to 0.92) | 1.72 | 0.87 (0.86 to 0.88) |
| auto_title, an ID | 0.100 | 0.096 | 0.092 | 1.58 | 0.92 (0.91 to 0.94) | 1.71 | 0.87 (0.87 to 0.89) |
| search_text, an ID | 0.537 | 0.472 | 0.333 | 1.54 | 0.62 (0.60 to 0.63) | 1.71 | 0.64 (0.64 to 0.65) |
| read, Wi-Fi | 0.528 | 0.307 | 0.505 | 0.90 | 0.96 (0.89 to 0.99) | 0.84 | 0.82 (0.81 to 0.98) |
| written, Wi-Fi | 0.135 | 0.094 | 0.117 | 1.06 | 0.87 (0.82 to 0.88) | 1.16 | 0.76 (0.76 to 0.84) |
| read, with_photos, Wi-Fi | 0.645 | 0.459 | 0.634 | 1.07 | 0.98 (0.95 to 1.00) | 1.10 | 0.93 (0.93 to 1.06) |
| field, Wi-Fi | 0.008 | 0.009 | 0.005 | 2.50 | 0.64 (0.62 to 0.65) | 2.20 | 0.66 (0.66 to 0.67) |
| photos, Wi-Fi | 0.022 | 0.015 | 0.012 | 1.20 | 0.53 (0.52 to 0.56) | 1.17 | 0.62 (0.56 to 0.63) |
| id_name, Wi-Fi | 0.029 | 0.036 | 0.026 | 2.05 | 0.90 (0.89 to 0.95) | 2.06 | 1.07 (0.99 to 1.11) |
| photo_label, Wi-Fi | 0.063 | 0.014 | 0.013 | 0.35 | 0.20 (0.19 to 0.21) | 0.37 | 0.25 (0.20 to 0.25) |
| display_title, Wi-Fi | 0.019 | 0.009 | 0.004 | 0.73 | 0.22 (0.20 to 0.22) | 0.73 | 0.20 (0.20 to 0.23) |
| auto_title, Wi-Fi | 0.035 | 0.016 | 0.014 | 0.83 | 0.41 (0.41 to 0.41) | 1.05 | 0.66 (0.61 to 0.67) |
| search_text, Wi-Fi | 0.157 | 0.074 | 0.081 | 0.82 | 0.52 (0.51 to 0.56) | 0.89 | 0.68 (0.58 to 0.70) |
| wifi_qr, Wi-Fi | 0.116 | 0.122 | 0.098 | 1.90 | 0.84 (0.78 to 0.86) | 1.90 | 1.12 (0.96 to 1.14) |
| read, an SSH key | 0.491 | 0.228 | 0.390 | 0.69 | 0.79 (0.77 to 0.80) | 0.64 | 0.62 (0.62 to 0.81) |
| written, an SSH key | 0.112 | 0.089 | 0.088 | 1.14 | 0.79 (0.76 to 0.80) | 1.25 | 0.71 (0.68 to 0.82) |
| read, with_photos, an SSH key | 0.627 | 0.366 | 0.557 | 0.91 | 0.89 (0.83 to 0.91) | 0.95 | 0.79 (0.78 to 0.97) |
| field, an SSH key | 0.007 | 0.006 | 0.004 | 1.59 | 0.56 (0.53 to 0.56) | 1.37 | 0.59 (0.58 to 0.59) |
| photos, an SSH key | 0.021 | 0.010 | 0.013 | 1.09 | 0.61 (0.55 to 0.68) | 1.05 | 0.69 (0.61 to 0.70) |
| id_name, an SSH key | 0.019 | 0.027 | 0.013 | 1.50 | 0.66 (0.63 to 0.70) | 1.54 | 0.76 (0.75 to 0.77) |
| photo_label, an SSH key | 0.200 | 0.202 | 0.141 | 1.59 | 0.71 (0.69 to 0.72) | 1.68 | 0.62 (0.62 to 0.64) |
| display_title, an SSH key | 0.150 | 0.198 | 0.134 | 2.06 | 0.90 (0.90 to 0.92) | 2.17 | 0.80 (0.79 to 0.80) |
| auto_title, an SSH key | 0.095 | 0.193 | 0.093 | 2.08 | 0.98 (0.90 to 0.98) | 2.23 | 0.80 (0.79 to 0.81) |
| search_text, an SSH key | 0.136 | 0.063 | 0.081 | 0.79 | 0.59 (0.58 to 0.61) | 0.92 | 0.67 (0.66 to 0.70) |
| read, a secret key | 0.670 | 0.306 | 0.602 | 0.90 | 0.90 (0.88 to 0.97) | 0.84 | 0.83 (0.82 to 0.98) |
| written, a secret key | 0.127 | 0.106 | 0.115 | 1.15 | 0.90 (0.85 to 0.96) | 1.20 | 0.80 (0.78 to 0.90) |
| read, with_photos, a secret key | 0.643 | 0.462 | 0.649 | 1.09 | 1.01 (0.97 to 1.02) | 1.13 | 0.96 (0.95 to 1.10) |
| field, a secret key | 0.007 | 0.010 | 0.007 | 2.50 | 0.92 (0.77 to 1.02) | 2.23 | 0.98 (0.97 to 1.03) |
| photos, a secret key | 0.016 | 0.014 | 0.012 | 1.39 | 0.75 (0.73 to 0.82) | 1.39 | 0.85 (0.78 to 0.86) |
| id_name, a secret key | 0.030 | 0.036 | 0.026 | 2.04 | 0.88 (0.86 to 0.92) | 2.05 | 1.07 (0.97 to 1.12) |
| photo_label, a secret key | 0.063 | 0.020 | 0.011 | 0.31 | 0.17 (0.17 to 0.19) | 0.31 | 0.20 (0.17 to 0.20) |
| display_title, a secret key | 0.013 | 0.009 | 0.002 | 0.73 | 0.17 (0.16 to 0.20) | 0.73 | 0.17 (0.17 to 0.19) |
| auto_title, a secret key | 0.023 | 0.016 | 0.008 | 0.75 | 0.37 (0.34 to 0.39) | 0.79 | 0.45 (0.44 to 0.49) |
| search_text, a secret key | 0.148 | 0.096 | 0.093 | 0.91 | 0.63 (0.62 to 0.65) | 1.00 | 0.65 (0.65 to 0.68) |
| read, a large ID | 118.9 | 95.798 | 125.0 | 1.19 | 1.05 (1.03 to 1.18) | 1.23 | 1.24 (1.03 to 1.24) |
| written, a large ID | 78.885 | 91.095 | 60.172 | 1.36 | 0.76 (0.75 to 0.91) | 1.43 | 0.71 (0.69 to 0.79) |
| read, with_photos, a large ID | 92.256 | 95.786 | 107.8 | 1.21 | 1.17 (1.02 to 1.19) | 1.23 | 1.21 (1.03 to 1.23) |
| field, a large ID | 0.031 | 0.036 | 0.025 | 2.19 | 0.80 (0.78 to 0.84) | 2.24 | 0.87 (0.80 to 0.88) |
| photos, a large ID | 31.246 | 7.456 | 4.609 | 0.30 | 0.15 (0.14 to 0.16) | 0.30 | 0.15 (0.15 to 0.16) |
| id_name, a large ID | 0.150 | 0.156 | 0.137 | 1.80 | 0.91 (0.89 to 0.91) | 2.05 | 0.95 (0.90 to 0.95) |
| photo_label, a large ID | 0.157 | 0.163 | 0.101 | 1.33 | 0.64 (0.60 to 0.64) | 1.59 | 0.63 (0.61 to 0.64) |
| display_title, a large ID | 0.159 | 0.173 | 0.143 | 1.89 | 0.90 (0.90 to 0.93) | 2.11 | 0.93 (0.90 to 0.93) |
| auto_title, a large ID | 0.150 | 0.163 | 0.137 | 1.90 | 0.92 (0.89 to 0.93) | 2.08 | 0.92 (0.91 to 0.95) |
| search_text, a large ID | 2.849 | 7.537 | 0.852 | 3.13 | 0.30 (0.29 to 0.30) | 3.41 | 0.31 (0.29 to 0.31) |
| from_wifi_qr, a code | 0.568 | 0.418 | 0.200 | 0.77 | 0.35 (0.35 to 0.43) | 0.74 | 0.41 (0.41 to 0.47) |
| from_wifi_qr, a long one, escaped | 0.739 | 0.873 | 0.337 | 1.30 | 0.46 (0.45 to 0.53) | 1.34 | 0.49 (0.49 to 0.55) |
| from_wifi_qr, no code | 0.005 | 0.000 | 0.000 | 0.00 | 0.00 (0.00 to 0.00) | 0.00 | 0.00 (0.00 to 0.00) |
| card_network, 4000 0000 0000 0002 | 0.038 | 0.031 | 0.020 | 0.82 | 0.52 (0.52 to 0.71) | 0.83 | 0.54 (0.52 to 0.77) |
| card_network, 3095-0000-0000-00 | 0.051 | 0.049 | 0.032 | 0.98 | 0.63 (0.63 to 0.73) | 1.08 | 0.90 (0.88 to 1.07) |
| card_network, 9999 | 0.039 | 0.039 | 0.027 | 1.06 | 0.69 (0.68 to 0.72) | 1.21 | 1.06 (1.06 to 1.12) |
| kind, card | 0.001 | 0.001 | 0.001 | 0.87 | 0.86 (0.78 to 0.88) | 1.59 | 1.60 (1.56 to 1.72) |
| kind, ssh | 0.001 | 0.001 | 0.001 | 0.85 | 0.81 (0.80 to 0.92) | 2.03 | 2.03 (2.02 to 2.78) |
| kind, passport | 0.001 | 0.001 | 0.001 | 0.67 | 0.66 (0.66 to 0.67) | 2.19 | 2.21 (2.19 to 3.26) |

Items, and the texts that hold a secret, are wiped on both sides. "read,
with_photos" reads the item each time, since `with_photos` takes it.

**What was done**
- A field of up to 16 is looked for one after the other; among more, keys are first
  compared as numbers of eight bytes.
- `trim`, `next_word`, `before` give the text itself when there is nothing to cut;
  lower-casing goes eight bytes at a time up to a character that is not ASCII.
- JSON is written by the module's own few lines, eight bytes at a time; an item
  without a character to escape is copied as it is. The length is still counted
  first, so the buffer never grows.
- A Wi-Fi code is read byte by byte, the field names where they lie; the two texts
  are moved into the item, not copied and wiped.
- Of a card number only the first and last four digits are kept to name it, on the
  stack and wiped, where a copy of all of them was made before.

**The reader** (`blood/sjson`, the quick session's; callgrind, reading the large
item): `sound` 18 %, `unescape` with what it calls 32 %, and `validate_utf8_slow` 14 %: each text
with an escape has its UTF-8 checked a second time by `into_str` in `Val.own`.

**Rerun after the last change:** 18,452,546 comparisons over two seeds, 0
mismatches; on the built-in back end one seed, 3,729,044, 0 mismatches; every one of the 1,112,064
characters in both; the vectors; the two memory checks (196 calls, nothing left);
26 of 26 broken copies caught; 19 Blood tests. Two of the broken copies were missed at
first: no case had many keys alike. `blood_finds_a_key_among_many_like_it`
was written for that.

**Copies elsewhere:** `item.blood`, `json.blood` and `text.blood` are the source of copies
in `quick`, `vault` and `actlog` (`text`), which their owners must resync.

## merge

**SLOW in two rows, both in code that is not the module's:** reading a login
from its JSON (1.12 to 1.20) and `stamp` alone (1.3 to 1.7: 10 to 13 ns against 8).
On the built-in back end the same rows, at 1.21 and 1.24 to 1.56. `merge_versions` 1.87 to 0.89 at most, `combine` 1.83 to 0.38 and 1.37 to 0.95.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| merge_versions of 6, a plain login | 3.966 | 3.900 | 1.693 | 0.98 | 0.43 (0.40 to 0.44) | 0.95 | 0.44 (0.43 to 0.44) |
| normal, a plain login | 1.418 | 1.380 | 0.848 | 0.98 | 0.60 (0.53 to 0.61) | 1.18 | 0.70 (0.69 to 0.72) |
| read, a plain login | 1.200 | 1.543 | 1.340 | 1.27 | 1.12 (1.12 to 1.29) | 1.36 | 1.21 (1.20 to 1.21) |
| written, a plain login | 0.381 | 0.298 | 0.293 | 0.78 | 0.77 (0.75 to 0.81) | 0.90 | 0.88 (0.85 to 0.91) |
| stamp, a plain login | 0.008 | 0.014 | 0.014 | 1.72 | 1.70 (1.53 to 1.71) | 1.59 | 1.56 (1.56 to 1.56) |
| compact, a plain login | 0.446 | 0.620 | 0.184 | 1.41 | 0.41 (0.41 to 0.47) | 1.80 | 0.51 (0.51 to 0.51) |
| stamped, new, a plain login | 0.778 | 0.611 | 0.572 | 0.78 | 0.73 (0.66 to 0.73) | 0.92 | 0.91 (0.89 to 0.94) |
| stamped, an edit, a plain login | 1.127 | 0.826 | 0.717 | 0.74 | 0.64 (0.56 to 0.65) | 0.83 | 0.72 (0.72 to 0.75) |
| merge_versions of 6, a full login | 5.301 | 8.184 | 3.194 | 1.54 | 0.60 (0.52 to 0.60) | 1.55 | 0.61 (0.60 to 0.61) |
| normal, a full login | 1.941 | 2.546 | 1.397 | 1.31 | 0.72 (0.65 to 0.72) | 1.43 | 0.79 (0.77 to 0.79) |
| read, a full login | 3.394 | 4.125 | 4.074 | 1.22 | 1.20 (1.19 to 1.20) | 1.25 | 1.21 (1.09 to 1.22) |
| written, a full login | 1.697 | 0.958 | 0.965 | 0.56 | 0.57 (0.57 to 0.63) | 0.66 | 0.64 (0.62 to 0.64) |
| stamp, a full login | 0.008 | 0.011 | 0.011 | 1.32 | 1.32 (1.24 to 1.32) | 1.36 | 1.24 (1.24 to 1.26) |
| compact, a full login | 0.704 | 0.862 | 0.443 | 1.25 | 0.63 (0.61 to 0.63) | 1.40 | 0.73 (0.72 to 0.73) |
| stamped, new, a full login | 0.995 | 0.870 | 0.812 | 0.84 | 0.82 (0.82 to 0.83) | 0.90 | 0.97 (0.94 to 0.97) |
| stamped, an edit, a full login | 1.275 | 1.142 | 1.030 | 0.91 | 0.81 (0.81 to 0.81) | 0.94 | 0.91 (0.90 to 0.92) |
| merge_versions of 6, 20 KB of notes | 14.041 | 10.831 | 6.323 | 0.79 | 0.45 (0.42 to 0.45) | 0.86 | 0.45 (0.45 to 0.45) |
| normal, 20 KB of notes | 5.674 | 3.476 | 2.232 | 0.58 | 0.39 (0.39 to 0.40) | 0.63 | 0.42 (0.41 to 0.42) |
| read, 20 KB of notes | 12.243 | 12.272 | 12.251 | 1.00 | 1.00 (0.98 to 1.00) | 0.93 | 0.98 (0.98 to 0.99) |
| written, 20 KB of notes | 12.247 | 8.646 | 8.797 | 0.72 | 0.72 (0.71 to 0.72) | 0.62 | 0.69 (0.69 to 0.72) |
| stamp, 20 KB of notes | 0.008 | 0.010 | 0.011 | 1.30 | 1.32 (1.31 to 1.33) | 1.33 | 1.27 (1.27 to 1.29) |
| compact, 20 KB of notes | 3.988 | 1.523 | 1.077 | 0.38 | 0.27 (0.27 to 0.27) | 0.39 | 0.29 (0.29 to 0.30) |
| stamped, new, 20 KB of notes | 4.453 | 1.557 | 1.431 | 0.33 | 0.32 (0.32 to 0.33) | 0.34 | 0.36 (0.35 to 0.36) |
| stamped, an edit, 20 KB of notes | 5.448 | 2.221 | 2.145 | 0.40 | 0.39 (0.38 to 0.39) | 0.42 | 0.42 (0.41 to 0.42) |
| merge_versions of 6, all of one second | 2.989 | 5.915 | 2.660 | 1.87 | 0.89 (0.89 to 0.91) | 1.98 | 0.92 (0.88 to 0.92) |
| normal, all of one second | 1.735 | 1.790 | 0.731 | 1.03 | 0.42 (0.41 to 0.42) | 1.17 | 0.46 (0.46 to 0.46) |
| combine, two alike | 2.995 | 4.072 | 2.839 | 1.37 | 0.95 (0.93 to 0.96) | 1.46 | 1.01 (0.99 to 1.01) |
| combine, two alike, 20 KB of notes | 19.811 | 36.183 | 7.577 | 1.83 | 0.38 (0.38 to 0.38) | 1.91 | 0.39 (0.38 to 0.39) |

What is made is wiped on both sides.

**What was done**
- The fields are compared, taken and ordered by their places, not by their names,
  and each version's change times are read once into 14 numbers: a merge of six
  asked the map of stamps hundreds of times.
- Two values of one second are compared part by part until one differs; every part
  was compared before the first was looked at.
- Past passwords (up to 100 in all) are found among those found already, first where the last
  version had them; more than that are sorted as before, so that another's login
  with a long history costs no more than it did.
- Of two notes of one length the search of one in the other is a comparison;
  notes put together get their room first. (That one also left a copy of the
  notes behind when it grew.)
- The names of the 14 stamps are constants when an entry is read.

**What is still over 1.00.** Reading: callgrind gives `blood/sjson` 55 % (`read`
12, `as_u64` 11, `sound` 8, `text_node` 6, `fields` 5 and the rest) and
`std.BTreeMap`'s insertion 16 % (14 stamps a login). `stamp` is one lookup in a
`std.BTreeMap<str, u64>`; the merge itself does not call it any more.

**Rerun after the last change:** 5,631,898 comparisons over two seeds, 0 mismatches;
on the built-in back end one seed, 2,015,710, 0 mismatches; the vectors (1,000), the properties, the two
memory checks (280 calls, nothing left); 21 of 21 broken copies caught; 27
Blood tests. The harness could not see three things, and does now: `normal` was not
compared at all (it is in the seam now, `vb_merge_normal`), no login had over
100 past passwords, and no two versions tied in every part of a passkey but one.

**Copies elsewhere** to resync: `entry.blood` (`vault`, `passkey`, `actlog`, `device`),
`merge.blood` (`vault`), `quick.blood` (`device`, `passkey`).

## totp

**Nothing is over 1.00 with clang** but by the noise of a 20 ns row (`fixed_value`).
**On the built-in back end `fixed_value` is at 1.09** (single runs to 1.20) (3 ns more): it makes and wipes one
small block, and a part of the difference is the shared library this is measured in
(`__tls_get_addr` at each block, which a program that links the archive does not call).
`parse_otpauth` of what is no link was at 1.18 there. `join`'s 1.10 (`totp.md`) was not
`join`, which was at 0.84 to 1.03 and is at 0.72 to 0.87: it was reading the two codes'
JSON, 2.1 to 0.7.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| code_at, SHA-1, 20 bytes | 0.352 | 0.274 | 0.215 | 0.65 | 0.61 (0.60 to 0.66) | 0.61 | 0.68 (0.65 to 0.70) |
| piece_for, SHA-1, 20 bytes | 0.435 | 0.519 | 0.337 | 0.92 | 0.78 (0.76 to 0.79) | 0.84 | 0.82 (0.80 to 0.83) |
| join, SHA-1, 20 bytes | 0.398 | 0.543 | 0.299 | 1.03 | 0.75 (0.75 to 0.85) | 0.83 | 0.89 (0.84 to 0.94) |
| read, SHA-1, 20 bytes | 0.140 | 0.451 | 0.106 | 1.93 | 0.76 (0.70 to 0.78) | 1.93 | 0.63 (0.61 to 0.67) |
| written, SHA-1, 20 bytes | 0.213 | 0.085 | 0.091 | 0.40 | 0.43 (0.38 to 0.43) | 0.44 | 0.47 (0.43 to 0.49) |
| is_owner_marker | 0.001 | 0.000 | 0.000 | 0.63 | 0.43 (0.43 to 0.73) | 0.74 | 0.56 (0.44 to 0.71) |
| code_at, SHA-256, 10 bytes | 0.393 | 0.258 | 0.258 | 0.65 | 0.66 (0.64 to 0.67) | 0.69 | 0.67 (0.65 to 0.68) |
| piece_for, SHA-256, 10 bytes | 0.492 | 0.443 | 0.414 | 0.93 | 0.84 (0.83 to 0.86) | 0.89 | 0.86 (0.85 to 0.87) |
| join, SHA-256, 10 bytes | 0.443 | 0.385 | 0.377 | 0.94 | 0.85 (0.81 to 0.89) | 0.84 | 0.86 (0.79 to 0.86) |
| read, SHA-256, 10 bytes | 0.213 | 0.352 | 0.152 | 2.10 | 0.72 (0.67 to 0.74) | 1.91 | 0.59 (0.59 to 0.62) |
| written, SHA-256, 10 bytes | 0.157 | 0.053 | 0.088 | 0.50 | 0.56 (0.50 to 0.57) | 0.60 | 0.63 (0.59 to 0.63) |
| code_at, SHA-512, 40 bytes | 1.831 | 0.858 | 1.267 | 0.74 | 0.69 (0.63 to 0.78) | 0.79 | 0.67 (0.65 to 0.70) |
| piece_for, SHA-512, 40 bytes | 0.885 | 0.797 | 0.672 | 0.88 | 0.76 (0.75 to 0.77) | 0.87 | 0.79 (0.77 to 0.81) |
| join, SHA-512, 40 bytes | 0.961 | 0.492 | 0.696 | 0.78 | 0.72 (0.63 to 0.79) | 0.76 | 0.75 (0.73 to 0.83) |
| read, SHA-512, 40 bytes | 0.264 | 0.299 | 0.179 | 2.06 | 0.68 (0.66 to 0.73) | 1.89 | 0.62 (0.62 to 0.68) |
| written, SHA-512, 40 bytes | 0.251 | 0.056 | 0.096 | 0.34 | 0.38 (0.34 to 0.40) | 0.42 | 0.45 (0.43 to 0.46) |
| parse_otpauth, a link | 1.189 | 0.624 | 0.838 | 0.86 | 0.71 (0.71 to 0.76) | 0.86 | 0.76 (0.76 to 0.79) |
| parse_otpauth, the least there is | 0.727 | 0.311 | 0.414 | 0.67 | 0.57 (0.51 to 0.60) | 0.67 | 0.63 (0.60 to 0.65) |
| parse_otpauth, 32 KB | 119.5 | 36.946 | 49.029 | 0.55 | 0.41 (0.40 to 0.42) | 0.57 | 0.45 (0.43 to 0.50) |
| parse_otpauth, no link | 0.005 | 0.004 | 0.001 | 1.05 | 0.17 (0.16 to 0.21) | 1.13 | 0.13 (0.13 to 0.14) |
| from_secret, as stored | 0.198 | 0.146 | 0.086 | 0.67 | 0.44 (0.42 to 0.50) | 0.62 | 0.52 (0.49 to 0.54) |
| from_secret, typed | 0.206 | 0.378 | 0.122 | 1.26 | 0.59 (0.58 to 0.65) | 0.98 | 0.71 (0.67 to 0.72) |
| fixed_value, a CVV | 0.035 | 0.028 | 0.035 | 1.38 | 0.99 (0.97 to 0.99) | 1.51 | 1.09 (1.09 to 1.20) |

What is made is wiped on both sides. "Before" is `f8d2c1e`, the vault session's work.

**What was done**
- A code in the very form it is written in, ASCII and without an escape, is read
  straight from its bytes; anything else goes to the reader of all JSON as before.
  The shared reader notes where every value lies first, which is much for 120 bytes.
- Base32 is written five bytes at a time and without a table: which letter comes is
  arithmetic, where it was an index made of the secret's bits (it still is in Rust).
- A typed secret is decoded by bytes; the first try as plain letters makes nothing
  when the first or the middle letter says no.

- The start of a link is compared as two words of eight bytes, not letter by letter, and
  before the function that reads one is entered.

A first version of the short way took a `piece` of 256 for 0. A Blood test found
it, the harness could not have; `blood_reads_written_and_damaged_codes` can.

**Rerun after the last change:** 24,012,532 comparisons over two seeds, 0
mismatches; on the built-in back end one seed, 12,006,266, 0 mismatches; the vectors (2,068, in
each run); the two memory checks; 23 of 23 broken copies caught (the 8 of
`harness-totp/broken.py` are among them); 39 Blood tests. One test is new: every character of a
link's start changed to every other of ASCII, in both cases, and links cut short.

**Copies elsewhere** to resync: `totp.blood`, `totp_json.blood`, `text.blood` in `vault`.

## behind

**Nothing is over 1.00 with clang.** On the built-in back end `of_devices` with
logins is at 1.12 to 1.14, and was at 0.87 to 0.89: the loop without a branch gains from
clang's vector code (0.93 to 0.59) and loses without it. The Rust is Vulti's own code as `harness-behind/src/reference`
has it. `written_over` 1.20 to 1.44 is 0.51 to 0.81, a vault with nothing but its
devices' records 1.52 is 0.57.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| of_entries, 0 logins, 8 devices | 1.377 | 1.897 | 0.784 | 1.52 | 0.57 (0.54 to 0.62) | 1.81 | 0.74 (0.74 to 0.77) |
| of_devices, 0 logins, 8 devices | 0.149 | 0.047 | 0.039 | 0.40 | 0.26 (0.26 to 0.27) | 0.64 | 0.62 (0.59 to 0.63) |
| of_entries, 100 logins, 8 devices | 8.002 | 3.737 | 3.086 | 0.66 | 0.39 (0.37 to 0.41) | 0.76 | 0.48 (0.47 to 0.48) |
| of_devices, 100 logins, 8 devices | 0.728 | 0.686 | 0.434 | 0.78 | 0.60 (0.52 to 0.64) | 0.87 | 1.12 (1.07 to 1.15) |
| of_entries, 10000 logins, 8 devices | 552.6 | 349.7 | 197.2 | 0.40 | 0.36 (0.36 to 0.37) | 0.42 | 0.43 (0.42 to 0.45) |
| of_devices, 10000 logins, 8 devices | 52.555 | 83.638 | 31.131 | 0.93 | 0.59 (0.59 to 0.60) | 0.89 | 1.14 (1.14 to 1.33) |
| unseen_devices, 8 devices | 0.111 | 0.089 | 0.064 | 0.56 | 0.58 (0.58 to 0.65) | 0.76 | 0.76 (0.66 to 0.77) |
| unrecorded_devices, all recorded | 0.120 | 0.020 | 0.015 | 0.12 | 0.12 (0.11 to 0.13) | 0.09 | 0.09 (0.08 to 0.10) |
| unrecorded_devices, none recorded | 0.024 | 0.012 | 0.011 | 0.47 | 0.46 (0.45 to 0.47) | 0.48 | 0.51 (0.51 to 0.64) |
| written_over, notes "" | 0.063 | 0.080 | 0.051 | 1.29 | 0.81 (0.80 to 0.81) | 1.30 | 0.87 (0.86 to 0.88) |
| written_over, notes "{\"w\":1700000000}" | 0.089 | 0.130 | 0.054 | 1.44 | 0.61 (0.61 to 0.64) | 1.65 | 0.83 (0.82 to 0.84) |
| written_over, notes "{\"w\":1700000000,\"s\":1700000500}" | 0.123 | 0.244 | 0.062 | 1.20 | 0.51 (0.51 to 0.52) | 1.36 | 0.67 (0.67 to 0.67) |

Where the Rust takes a list, each time has one of its own, made before the clock.

**What was done**
- The notes of a sync record in the form every version writes
  (`{"w":..}`, `{"w":..,"s":..}`) are read straight from their bytes; any others by the
  reader of all JSON, as before. A record's notes are read once, not twice.
- The changes a device is missing are counted, and the oldest found, in one pass
  without a list of them.

**Rerun after the last change:** 2,604,940 comparisons over two seeds, 0 mismatches,
with all 8^n combinations of watermarks of one to six devices in each; on the
built-in back end one seed, 502,470, 0 mismatches; 60 sealed vaults; 14 of 14 broken copies caught; 16 Blood
tests. No secrets here.

## code_import

**Nothing is over 1.00 with clang.** `plan` of 200 codes against 1,000 logins 1.34 to
0.52. On the built-in back end `plan` of one code against 3 logins is at 1.07 (1 us). That
row is the price of the big one: 0.81 to 0.94 with clang, 0.84 to 1.07 built-in.

| Operation | Rust µs | clang: before µs | now µs | before | now (three runs) | built-in: before | now (three runs) |
|---|--:|--:|--:|--:|--:|--:|--:|
| migration: 1,000 codes in one link | 829.3 | 744.6 | 726.0 | 0.86 | 0.88 (0.87 to 0.88) | 0.86 | 0.85 (0.85 to 0.85) |
| export: Aegis, 1,000 codes | 1,057 | 929.1 | 778.4 | 0.89 | 0.74 (0.74 to 0.76) | 0.87 | 0.75 (0.75 to 0.77) |
| export: 2FAS, 1,000 codes | 1,138 | 951.0 | 821.7 | 0.84 | 0.72 (0.71 to 0.73) | 0.81 | 0.74 (0.73 to 0.78) |
| export: 1,000 otpauth lines | 656.6 | 560.1 | 514.3 | 0.82 | 0.78 (0.78 to 0.79) | 0.85 | 0.80 (0.79 to 0.81) |
| plan: 200 codes, 1,000 logins | 1,266 | 1,709 | 663.4 | 1.34 | 0.52 (0.51 to 0.52) | 1.33 | 0.52 (0.52 to 0.54) |
| migration: one code | 0.571 | 0.414 | 0.435 | 0.74 | 0.76 (0.75 to 0.78) | 0.83 | 0.82 (0.79 to 0.83) |
| export: 2FAS, one code | 0.775 | 0.888 | 0.751 | 1.13 | 0.97 (0.96 to 0.97) | 1.09 | 1.00 (0.99 to 1.05) |
| export: one otpauth line | 0.511 | 0.421 | 0.412 | 0.82 | 0.81 (0.80 to 0.82) | 0.91 | 0.87 (0.86 to 0.90) |
| plan: one code, 3 logins | 1.018 | 0.814 | 0.957 | 0.81 | 0.94 (0.94 to 0.97) | 0.84 | 1.07 (1.06 to 1.08) |

What is made is wiped on both sides. The Rust's `plan` takes hosts as they are typed
and normalizes them; Blood's caller does that, so its time is added to Blood's.

**What was done**
- `plan`: the codes are sorted by site and by name once, and each login is looked up in
  them, where each code went through all logins.
- The members of an object are found in one walk for all names wanted.
- `trim` gives the text itself when there is nothing to cut; lower-casing goes eight
  bytes at a time.

**A difference from the Rust, found and mended.** With 1,500,000 random cases `export`
had 12 mismatches, in the code from before this work too; the 5,000 cases a plain
test run does had not shown it. The Rust writes the escapes of plain characters out
(`plain_json`) before it reads the JSON, so an escape cut short is completed by the next
one: `"\u00f\u0064"` becomes `"\u00fd"` and is read. Blood refused such a file. It now
does the same writing out when a file does not parse, and tries once more; a file that is
JSON costs nothing extra. 18 vectors, a case in the generator and three broken copies
were added.

**For the owner:** that the Rust takes such files at all is probably not meant. No
app writes them, and all that comes of it is a damaged file read where it could be refused,
with a name or a secret that has another character in it. Nothing was changed in the Rust.

**Rerun after the last change:** 4,500,000 random cases over three seeds, 0 mismatches, and
each time every character lower-cased as Rust does (695,040 cases); on the built-in back end
one seed, 1,500,000 and the same 695,040, 0 mismatches; the vectors (1,392, written
again by the reference); the checks for secrets and wipes; 19 of 19 broken copies caught;
22 Blood tests. One broken copy (`Z` not lower-cased) was missed at first: two plans
with longer names were added.

## idscan, picture, picture_key, picture_gallery: as they are

Nothing was changed in these four (decision 15: the freeze). This is main's code, run and
timed on both back ends; until now only clang's build had been tested. What would bring
most of the rows under 1.00 is measured and kept as patches: `after-freeze.md`.

The timing is each module's own benchmark (`baseline`), through the C seam on both sides,
the two sides in turns; the seam's reading and writing of a 16 MB picture is in it.

### idscan

**Over 1.00 in every row, by a little:** 1.00 to 1.04 with clang, 1.10 to 1.15 built-in.

| Operation | Rust | Blood, clang | clang / Rust | built-in / Rust |
|---|--:|--:|--:|--:|
| mrz: a passport page, 31 lines | 7.04 µs | 7.26 µs | 1.04 (1.03 to 1.04) | 1.10 (1.09 to 1.11) |
| aamva: a US licence barcode, 24 elements | 2.67 µs | 2.75 µs | 1.00 (0.97 to 1.04) | 1.15 (1.09 to 1.17) |
| printed: a licence's two sides, 23 lines | 10.72 µs | 11.04 µs | 1.04 (1.03 to 1.06) | 1.11 (1.10 to 1.11) |

Each back end: 1,000,000 random cases, 0 mismatches; every character and the 720
vectors, 0; the tests of hostile input, the seam and the wipes pass.

### picture

**Over 1.00:** the FFT 1.15 to 1.26, `resize` 1.04 to 1.12, `whiten` 1.04 to 1.07, `xcorr`
1.09 to 1.10, a blur of 2 pixels 1.10 with clang alone, and the decoder on its six tail
steps 1.8 (0.6 µs).

| Operation | Rust | Blood, clang | clang / Rust | built-in / Rust |
|---|--:|--:|--:|--:|
| blur 2048x2048, sigma 2 | 21.2 ms | 23.3 ms | 1.10 (1.09 to 1.13) | 0.89 (0.89 to 0.90) |
| blur 2048x2048, sigma 12 | 43.0 ms | 39.9 ms | 0.93 (0.92 to 0.98) | 0.81 (0.80 to 0.85) |
| blur 255x255, sigma 12 (1 thread) | 2.5 ms | 2.4 ms | 0.93 (0.89 to 0.95) | 0.74 (0.68 to 0.75) |
| resize 2048x2048 to 1000x1000 | 22.9 ms | 25.5 ms | 1.12 (1.12 to 1.16) | 1.04 (1.01 to 1.04) |
| resize 255x255 to 1024x1024 (1 thread) | 7.9 ms | 8.5 ms | 1.08 (1.08 to 1.15) | 0.97 (0.97 to 0.98) |
| whiten 2048x2048, 3 and 0.7 | 169.0 ms | 181.3 ms | 1.07 (1.07 to 1.08) | 1.04 (1.03 to 1.04) |
| fft2 1024x1024 | 18.7 ms | 21.6 ms | 1.15 (1.15 to 1.19) | 1.16 (1.15 to 1.16) |
| fft2 16384x1 (1 thread) | 706.00 µs | 818.00 µs | 1.16 (1.15 to 1.18) | 1.26 (1.11 to 1.30) |
| xcorr 512x512 | 11.4 ms | 12.5 ms | 1.10 (1.06 to 1.14) | 1.09 (1.08 to 1.11) |
| noise 1024x1024 (1 thread) | 9.7 ms | 8.9 ms | 0.92 (0.91 to 0.94) | 0.89 (0.89 to 0.90) |
| fbm 1024x1024, 5 octaves (1 thread) | 47.5 ms | 46.9 ms | 0.99 (0.97 to 0.99) | 0.97 (0.95 to 0.99) |
| from_rgba 2048x2048 (1 thread) | 17.3 ms | 12.2 ms | 0.70 (0.68 to 0.77) | 0.66 (0.66 to 0.68) |
| to_rgba 2048x2048 (1 thread) | 23.1 ms | 20.1 ms | 0.87 (0.86 to 0.97) | 0.81 (0.75 to 0.84) |
| conv_encode 160 bits (1 thread) | 0.46 µs | 0.43 µs | 0.93 (0.87 to 0.96) | 0.83 (0.82 to 0.83) |
| conv_decode 0 bits: the call alone | 0.82 µs | 1.46 µs | 1.78 (1.69 to 1.81) | 1.75 (1.68 to 1.81) |
| conv_decode 160 bits (1 thread) | 65.90 µs | 34.93 µs | 0.53 (0.40 to 0.54) | 0.56 (0.44 to 0.64) |
| conv_decode 16,000 bits (1 thread) | 7.4 ms | 2.6 ms | 0.36 (0.32 to 0.40) | 0.44 (0.36 to 0.45) |

Each back end: 5,060 random cases and the 1,754 vectors, 0 mismatches; seam and wipe tests
pass.

### picture_key

**SLOW: looking for a key in a picture that has none, 1.29 with clang and 1.33 built-in:
14.7 s against 11.4 s** at 2048x1536. Finding and reading a key that is there 1.08 to 1.13;
hiding one 0.95 to 1.06. Where the time of the slow row goes was not looked into.

| Operation | Rust | Blood, clang | clang / Rust | built-in / Rust |
|---|--:|--:|--:|--:|
| embed 2048x1536, step 3 | 406.0 ms | 416.2 ms | 1.03 (1.01 to 1.04) | 1.06 (0.91 to 1.07) |
| embed 2048x1536, step 6 (textured) | 423.6 ms | 442.1 ms | 1.04 (1.02 to 1.05) | 0.95 (0.94 to 1.06) |
| find, the saved picture 2048x1536 | 679.8 ms | 731.8 ms | 1.08 (0.99 to 1.15) | 1.13 (1.11 to 1.14) |
| read, inkjet print photographed 2700x2160 | 936.0 ms | 1,010.4 ms | 1.08 (1.08 to 1.14) | 1.08 (1.01 to 1.09) |
| find, a picture with no key 2048x1536 | 11,360.3 ms | 14,664.2 ms | 1.29 (1.23 to 1.31) | 1.33 (1.28 to 1.33) |

Each back end: 4,868 comparisons over 40 random pictures, 0 mismatches; seam, wipe and
`before` tests pass. Its 1,062 vectors (33 minutes) were not run again on this code; the
status of them is `linux-all-modules.md`'s.

### picture_gallery

**SLOW: the JPEG damage 1.54 and 1.46**, noise 1.15 and 1.10, a print photographed 1.05 to
1.16. These are the damages a hidden key is tried against when a picture is made. Of the
pictures most are under 1.00.

The 48 pictures it draws, Blood / Rust, one run of five rounds: with clang 0.77 to 1.12, the middle one 0.96, 8 over 1.00, 1 over 1.10;
built-in 0.76 to 1.24, the middle one 0.96, 10 over 1.00, 1 over 1.10. The attacks, and any picture over 1.10:

| Operation | Rust | Blood, clang | clang / Rust | built-in / Rust |
|---|--:|--:|--:|--:|
| gallery 8 Farmland 0 | 113.926 ms | 127.182 ms | 1.12 | 1.24 |
| attack jpeg 60 | 8.171 ms | 12.575 ms | 1.54 | 1.46 |
| attack noise 0.02 | 11.727 ms | 13.518 ms | 1.15 | 1.10 |
| attack quantize | 1.983 ms | 1.276 ms | 0.64 | 0.58 |
| attack shrink to 800 | 4.809 ms | 4.963 ms | 1.03 | 0.92 |
| attack screenshot | 18.305 ms | 16.714 ms | 0.91 | 0.77 |
| attack print_photo inkjet, 1100 px | 249.784 ms | 276.445 ms | 1.11 | 1.05 |
| attack print_photo laser, 1100 px | 231.852 ms | 265.126 ms | 1.14 | 1.16 |

Each back end: 1,020 random comparisons, the 2,859 vectors and 800 of the arithmetic, 0
mismatches; the seam, the hardening tests and the comparison with Vulti's own pass.
