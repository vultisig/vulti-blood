# totp.rs in Blood: its speed (experiment, 2026-12-25)

EXPERIMENT. Nothing here ships, and no cryptographer has read it. The port and
what was hardened in it: `blood/totp/HARDENING.md`. This is the speed work of
`reports/decisions.md`, 13, on Linux x86-64, Blood 0.0.22. The reference is the
harness's: `vultisig/vulti` `5c9db35`.

## State

**Later the same day** `join`'s row was settled and nothing is over 1.00 any more:
`older-modules-speed.md`, "totp". What follows is the state before that.

**2026-12-25, which back end this was.** `harness/totp` loads a cdylib, which
0.0.22 always compiles with clang (`BLOOD-SPEED.md`): every number here is the
clang build's, whatever its label says. The older-modules session has since run
Blood's own back end from a static archive: 12,002,068 comparisons, 0 mismatches;
`parse_otpauth` of no link is at 0.13 since `5aa7ac8`, `fixed_value` at 1.09 (some
20 ns, the call floor of decision 15), the rest under 1.00
(`older-modules-speed.md`). `blood/vault` has that totp. A short run of that kind here
(static archive `e56a415a9f40c105…`, wrapped with `cc -shared`): 20,000 random
cases, 40,000 of written and damaged codes and the 2,068 vectors, 0 mismatches,
and `wipe/check.c` found no copy of a secret. Inside `blood/vault`, which is
linked statically, both back ends were run (`vault.md`).

Every row at or about the Rust's time but `join`, 1.10 to 1.12 through the
seam. **SLOW** by the letter, for that one row; see below.

| Check, after the last change | Result |
|---|---|
| Random cases, two seeds, 5,000,000 each | **0 mismatches in 10,000,000** (`results/two-seeds.txt`) |
| `vectors/totp.txt` | 2,068 cases, 0 mismatches |
| `blood test`, dev and `--release` | 37 of 37, two of them new |
| Memory scans, heap and stack (`wipe.rs`, `escaped.rs`) | 0 copies of a secret, every planted one found |
| Broken copies (`broken.py`) | 8 of 8 caught |

(After those runs one comment was changed, no code.)

## What was done

- `piece_for` and `join` multiply in GF(2^8) eight bytes at a time, in the
  bytes' own place, where they went byte by byte into new lists.
- A stored secret that is only upper-case base32, as every new one is, decodes
  by bytes; any other text goes the old way, character by character.
- Two small heap blocks (the HMAC's counter, `code_at`'s step) are arrays.

Same bytes, refusals and derivations.

## Speed against Rust

`harness/totp`'s `baseline`, both sides through the C seam, so with a code's
JSON read and written on both. Medians, two runs after. The machine was running
other tests: compare ratios, not times.

| Operation | Before | After |
|---|---|---|
| code_at, SHA-1 | 1.18 | 0.98, 1.11 |
| code_at, SHA-256 | 1.10 | 0.99, 1.00 |
| code_at, SHA-512 | 0.86 | 0.83, 1.00 |
| parse_otpauth | 0.91 | 0.85, 0.79 |
| parse_otpauth, 32 KB | 0.44 | 0.64, 0.54 |
| piece_for | 1.20 | 0.98, 1.03 |
| join | 1.61 | 1.10, 1.12 |

Without the seam, inside `blood/vault` (`vault.md`): the pieces of 100 logins
went from 1.12 to 0.88, a co-signer's from 1.26 to 0.81.

`join` reads two codes' JSON a call. Its profile is flat, and I did not
separate the reader's share from the join's: that is what is open.

## Constant time

`gf_mul_all`'s jumps, in the x86-64 code, are on the length and on bits of `x`,
a device's number or made from two of them: public. None is on a byte of a
secret, a piece or a coefficient. As before, and as in the Rust: decoding
branches on the letters of the secret, encoding looks letters up by its bits,
`coefficients` branches on a zero byte of its hash.

## Run it again

On the Mac the harness's `Cargo.toml` names: `scripts/build-blood.sh totp`,
then `cargo test --release -p vb-totp`, with `VB_DIFF_SEED` and
`VB_DIFF_CASES`; `broken.py` as it says. Elsewhere the repo's workspace does
not resolve (a sibling harness is pinned to a commit that is not on GitHub):
these runs used a workspace of `harness/kit` and `harness/totp` alone, with the
repo's `Cargo.lock`, and git's `url.<clone>.insteadOf` for the Mac's path.
