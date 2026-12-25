# The whole core against what is in Blood

Coordinator's count, 2026-12-25 09:35 UTC. Rust lines are `wc -l` of
`vultisig/vulti` at `align-core` `3f6bfc16` (tests inside the files
included). "Matches" figures are the sessions' own from their reports, not
rerun by the coordinator. Nothing here ships; no cryptographer has reviewed
any of it. Speed bar: decision 13 (no operation slower than the Rust).

## `vulti-core`: 31,013 lines in 50 files

### A. Ported and compared on Linux x86-64 in this cloud run (8,658 lines, 28%)

| Rust module (lines) | Blood | Matches | Speed | Open |
|---|---|---|---|---|
| `pq_identity` (121) | `pqid` | yes | not remeasured here | |
| `seal`, `pq_share` (277) | `seal` | yes | SLOW by a little (to 1.10; interpolate 1.8) | wipes |
| `seal3` (270) | `seal3` | yes | SLOW 1.23 to 2.89 (p384) | |
| `vault3` (209) | `vault3` | yes | SLOW 1.26 to 2.69 (p384) | one key copy below the 96 KiB wipe |
| `vault` (1,186) | `vault` | yes | not reported yet | report being finished |
| `passkey` (648) | `passkey` | yes | SLOW, being worked (was 1.8 to 3.5) | wipes |
| `quick` (1,335) | `quick` | yes | not reported | |
| `ssh`, `frost` (990) | `sshroot` | yes | not reported | wipes |
| `activity`, `backup` (1,224) | `actlog` | yes | some operations over 1.00 | `restore_backup` has no Blood part; calls into sync stay in Rust |
| `group`, `rng`, `sharing` (739) | `shares` | yes | P-384 0.8, P-256 1.0, Ed25519 SLOW 2.5 to 2.7 | wipes |
| `pairing` (837) | `pairing` | yes | SLOW on three of five (to 1.70) | wipes |
| `emergency` (822) | `emergency` | yes | SLOW: hidden-key seal 2.08 | its three one-line calls into picture are the caller's |

Under these, not files of the core but its dependencies, written in Blood and
compared with the Rust crates: `p256`, `p384`, `mlkem`, `mldsa`, `frost`,
`keys`, `xchacha`, `sjson` (ACVP 167/167 and 235/235; x86-64 constant-time
read done; speed work in progress on p256 and p384).

### B. Being finished now (442 lines, 1%)

`unlock` (149), `cosign` (293): first seed clean, second running.

### C. Ported earlier on the Mac, state on Linux being established (18,221 lines, 59%)

Each has a Blood folder and a harness and, by `HANDOFF.md`, matched the Rust
on the Mac. On Linux the coordinator's first try built and passed 20 of 28
Blood modules; a session is now making every one build and RUN here
(`reports/crypto/linux-all-modules.md`, to come). None has had broken copies,
a speed table against decision 13, or (where secrets pass through) a
constant-time read on x86-64 in this run.

| Rust module (lines) | Blood |
|---|---|
| `health` (1,488), `item` (1,154), `merge` (412), `csv` (657), `totp` (1,000), `code_import` (1,268), `password_import` (576), `genpass` (514), `usage` (684) | same names |
| `list_model` (1,279), `login_page` (985), `vaults` (231), `idscan` (1,914) | same names |
| `blob` (148), `device` (162), `share` (183) | same names; did not link on Linux as they stood (macOS stubs) |
| `picture/` (5,566 without its tests) | `picture`, `picture_key`, `picture_gallery`; `picture_key` did not link on Linux as it stood |

### D. Not ported (2,987 lines, 10%)

| Rust module (lines) | State |
|---|---|
| `sync` (2,475) | `blood/sync` is a skeleton and copies; no line ported, no harness (`reports/crypto/sync.md`). Needs `vault`'s internal parts, which now exist in Blood |
| `sites` (357) | No Blood package of its own found (a copy `sites.blood` lies in `blood/sync`; `harness-sites` compares Rust with the apps). To be confirmed |
| `error` (79), `lib` (76) | glue; each port has its own errors |

(`picture/hidden/tests.rs`, 705 lines, is tests only.)

### E. Not in `align-core` yet

`agent_tools` (2,277 lines on `vulti-wip/align-agent`, and changing under the
review fixes): a Blood port of the agent exists under `blood/helpers/agent`
with `harness-agent-blood`, made against an older commit; it has not been
compared with the fixed Rust.

## The other crates

| Crate (lines) | What it is | Blood |
|---|---|---|
| `vulti-ffi` (13,676; about 270 UniFFI items) | Everything the Swift and Kotlin apps call: sessions, the vault session, cosigner, list model, import, health, sites | **Nothing.** A Blood core needs its own interface to Swift and Kotlin and a comparison against this one. The largest missing piece |
| `vulti-relay` (500), `vulti-host` (255) | MCP relay, browser native host | `blood/helpers/{mcp,native_host,relay,ssh_agent,agent_net}` exist; the Mac compared Blood `vulti-mcp` with Swift (0 mismatches in 210 sessions). `harness-helpers` does not compile on Linux |
| `vulti-net` (577) | iroh networking, Android glue | Nothing; rests on a large Rust dependency |

## What is left, in order of size

1. The interface the apps call (`vulti-ffi`, 13.7k lines of Rust today).
2. `sync` (2.5k).
3. Section C to this run's standard: broken copies, speed, Linux, constant
   time where secrets pass (18k lines of Rust already ported).
4. `agent_tools` against the fixed Rust (2.3k).
5. Speed (decision 13) and wipes (decision 11, `vulti/scrub`) across A.
6. `vulti-net`; then targets (arm64, Apple, Android, Windows), each with its
   own constant-time read; then a cryptographer.
