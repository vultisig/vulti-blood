# The helpers and the password importer: speed against the originals

EXPERIMENT, 2026-12-25, Linux x86-64. Nothing here ships. These were the rows "not
measured" of linux-all-modules.md: their benchmarks stopped without the apps'
Swift, which needs a Mac. They are held against the Rust now, or the Kotlin.

**State: SLOW** in `ssh_agent` for two functions of 12 ns (1.6 and 1.9) and the
P-256 key blob (1.10), and at most 1.08 for the agent's `note`, where the excess
is in the harness. All else is at or under 1.00. `agent_net` is **not measured**.

4-core Xeon 2.10 GHz, a shared cloud machine whose speed changes by up to half for
seconds; load the benchmark's own, but where said. Release, the Rust with LTO, both
sides in turn, medians, the ratio of the fastest runs in brackets.

Rows under about 20 ns, the two of `ssh_agent` among them, are taken as at the call floor and
left (decision 15).

## The password importer

5,000 logins (547 KB) into a vault of 500, by `vulti_core::password_import`
(3f6bfc1) and by Blood with the same core behind it through the C seam; the ids,
which only the core's makes, from a source that costs nothing. 61 runs.

| | Rust | Blood before | clang | ratio | built-in | ratio |
|---|---|---|---|---|---|---|
| the whole import | 17.1 ms | 1.27 (1.25), clang | 13.0 ms | 0.76 (0.77) | 13.5 ms | 0.79 (0.79) |
| Blood's `read`; `ask` | | 2.6; 4.4 ms | 2.3; 1.4 ms | | 2.4; 1.5 ms | |

clang is `--emit cdylib` (`c6970181d255`), built-in `--emit staticlib` linked by
`scripts/builtin-lib.sh` (`f99462a78603`). The table first had the clang build twice.

The Kotlin takes 40 ms, 21 of them for 5,000 random ids. `lower` went character by
character where nearly all text is ASCII, a clean host was cleaned again, and each
row was asked about three times.

- Against the Kotlin: 50,000 random files on the harness's five seeds and 2,781 of
  every character, 0 mismatches; the Swift was not compared. `blood test` 19 of 19.
- The library before and after, by a fingerprint of all answers (`importspeed check
  50000 1` and `20261225`): the same on 301,420 files. The built-in back end: the same on
  the 150,710 of seed 1. The rest of this list is the clang build.
- For the record: a quarter of those made-up files get another answer from the core's importer than
  from the port, before and after alike. The port follows the apps as they were
  before the core had one, with other site rules (reports/alignment/import.md).
- Broken copies, `harness-password_import/broken.py`: 8 of 8 caught, the control
  passes.
- Not done: this package wipes nothing and has no residue check; that was so before.

## The relays, beside the Rust `vulti-relay`

The same fake app for both (`bench relays`); microseconds; 201 starts, 61 runs.

| | mcp: Rust | Blood | ratio | native_host: Rust | Blood | ratio |
|---|---|---|---|---|---|---|
| start to first answer | 1625 | 1465 | 0.90 (0.84) | 1685 | 1485 | 0.88 (0.87) |
| 100 bytes there and back | 62.1 | 61.4 | 0.99 (0.98) | 62.3 | 61.7 | 0.99 (0.95) |
| 10 KB | 92.0 | 83.3 | 0.91 (0.88) | 99.2 | 91.6 | 0.92 (0.97) |
| 900 KB | 4928 | 2600 | 0.53 (0.54) | 3780 | 2915 | 0.77 (0.76) |

Nothing in them was changed.

## The SSH agent's library, beside vulti-core's ssh.rs

Loops inside a library of its own (`harness-helpers/bench-ssh.sh`); nanoseconds; static
archives by the built-in back end. With clang, before the last change to the blobs and to
`key_line_blob`, the ratios were within 0.05 but for the blob and the signature of an Ed25519 key, 2.0.

| | Rust | Blood before | after | ratio |
|---|---|---|---|---|
| body_length | 1 | 1.50 | 1 | 1.09 (1.04), up to 1.5: a nanosecond at most |
| request to sign | 26 | 0.15 | 4 | 0.17 (0.18) |
| signable: a login; bound to its host; a file | 64; 92; 47 | 0.72; 0.78; 0.73 | 44; 69; 37 | 0.69; 0.75; 0.79 |
| key_line: Ed25519; P-256; a comment to clean | 201; 486; 212 | 1.19; 1.01; 1.37 | 57; 237; 131 | 0.28; 0.49; 0.62 |
| key_line_blob: Ed25519; P-256 | 205; 575 | 0.87; 0.74 | 169; 475 | 0.83; 0.83 |
| fingerprint | 137 | 0.82 | 110 | 0.80 (0.80) |
| blob, Ed25519 | 12 | 2.00 | 19 | **1.59** (1.59) |
| blob, P-256 | 192 | 1.13 | 212 | **1.10** (1.10) |
| signature, Ed25519 | 12 | 2.31 | 22 | **1.87** (1.84) |
| signature, P-256 (Rust by way of DER) | 247 | 0.16 | 40 | 0.16 (0.17) |
| reply: the keys | 254 | 7.0 | 415 | **1.64** (1.67), the harness's |
| reply: signs a login | 16,243 | 1.07 | 16,326 | 1.01 (1.00) |

What is left: the two Ed25519 rows are 7 and 10 ns more, once for a key made or a
signature given. A heap block alone costs both languages the same (9 and 10 ns), and
building the bytes on the stack first was no faster; what else it is was not
traced. The P-256 blob asks the core through C whether the point is on the curve. `reply: the keys` reads the harness's own list of
keys out of bytes, which an app would not; most of the 7.0 was a 64 KB buffer there.

- `ssh cases`, `vectors`, `chars` (2,215,606 and 1,112,064), `fuzz` 1,000,000 with seeds
  1 and 20261225: 0 mismatches, 0 traps. `ssh e2e` did not run: it needs OpenSSH's
  `ssh-add`, which is not here.
- 13 broken copies (`harness-helpers/ssh-broken.py`). Two were **not** caught at
  first: a comment that ends in a plain space, and white space of more than one byte
  on a line. 3,744 cases with such are in `ssh cases` now, and all 13 are caught.

## The agent's tools, beside the core's own (harness-agent-blood)

Microseconds a call, 21 runs of each side in turn; the machine's speed changed during them.

| | Rust | Blood | ratio | before |
|---|---|---|---|---|
| initialize | 15.1 | 8.8 | 0.58 (0.46) | 0.35 (0.39) |
| tools/list | 193 | 24.0 | 0.12 (0.10) | 0.08 (0.09) |
| list of 1 login | 21.3 | 16.0 | 0.75 (0.90) | 1.01 (0.90) |
| list of 300 logins | 4698 | 4291 | 0.91 (1.00) | 1.09 (1.11) |
| note, 300 logins | 249 | 239 | 0.96 (**1.08**) | 1.17 (1.07) |

The logins allowed are kept by id and were looked for one after the other; now by
halves. The harness's stand-in for the core also checked every id's UTF-8 again for each
login. In `note` 72% of the instructions on Blood's side are the harness's: the vault as bytes for
each call, and the whole state reported after each step. What is Blood's own is
100 million instructions of a run in which Rust's whole side takes 146.

- 300,000 sessions of seed 1 (4,847,086 tool calls), 100,000 of seed 20261225
  (1,615,122) and 100,000 with broken messages (869,716): 0 mismatches. 20 rules taken out one
  at a time: 20 caught. The memory scan: 0 wrong. `blood test` 44 of 44.
- Against the Kotlin, 200 sessions each of seeds 1 and 20261225 (`agent steps`): 0
  mismatches, 0 traps; Kotlin 28.8 and 20.4 s, Blood 4.5 and 3.4. To the first answer
  Blood takes 1.5 ms and the JVM 124.

## Reproduce

```
cargo run --release -p vb-import-rust --bin importspeed      # or: check 50000 1
harness-helpers/bench-ssh.sh <folder>
VB_HELPERS_BIN=.. VB_HELPERS_TMP=.. bench relays             # harness-helpers/build.sh first
harness-agent-blood/build.sh <new folder>; target/m-agentblood/release/bench
python3 -I harness-helpers/ssh-broken.py <folder>
python3 -I harness-password_import/broken.py <folder>        # VB_PI_JAVA, VB_PI_JNA
```
