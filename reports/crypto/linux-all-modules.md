# Every Blood module on Linux x86-64

Nothing here ships and nothing is production ready. 2026-12-25, a shared 4-core
cloud machine (glibc, x86-64), Blood 0.0.22 as installed. No port was changed:
only `package.blood` link lines, scripts and harnesses, each by platform.

"Mine" is this session's run on Linux. "Mac" is what the named report says of
Apple silicon; I did not rerun it and have no Mac.

## Needs a Mac: run this first

Nothing in this piece was compiled on macOS, and it changed code that every
harness shares. From the root of the repository, with the tools the harnesses
always needed there. Shared code comes first: if a line of part 1 fails, what
follows says nothing.

```sh
# 1. Shared code: the kit (load_or_skip, memory, with_nans_of), vb_scan.h, build-blood.sh,
#    the crypto seam. "release" must still read the library's names with `nm -gU`.
crypto-seam/build.sh
for m in behind blob code_import csv device genpass health idscan item list_model \
  login_page merge password_import picture picture_gallery picture_key share sjson \
  totp usage vaults; do scripts/build-blood.sh $m; done
cargo test --offline --locked --release -p vb-kit -p vc-crypto -p vc-kit

# 2. Every search of memory. Each finds its planted copy first, then 0.
cargo test --offline --locked --release -p vb-item --test wiped
cargo test --offline --locked --release -p vb-idscan -p vb-picture_key --test wipe
cargo test --offline --locked --release -p vb-genpass -p vb-csv -p vb-health -p vb-merge \
  -p vb-code-import -p vb-totp -p vb-sjson

# 3. The picture harnesses. They must say "0 NaNs of other bits passed over", run the
#    tests of the vector files, and ignore `the_cases_agree_here`.
cargo test --offline --locked --release -p vb-picture -p vb-picture_gallery -p vb-picture_key -- --nocapture

# 4. Both apps compared; nothing ignored for want of Swift.
harness/list_model/build-refs.sh
cargo test --offline --locked --release -p vb-list-model -p vb-password-import -- --nocapture

# 5. The rest of the workspace.
cargo test --offline --locked --release --workspace

# 6. The helpers with the Swift originals (then the runs of reports/archive/early/helpers.md),
#    the agent's tools, the networked agent. OUT, OUT2: empty folders.
harness/helpers/build.sh OUT relays test agents
export VB_HELPERS_BIN=$PWD/OUT VB_HELPERS_KT=$PWD/OUT/kt VB_HELPERS_TMP=/tmp/vh; mkdir -p /tmp/vh
target/m-helpers/release/mcp directed && target/m-helpers/release/mcp sessions 300 1
target/m-helpers/release/host sessions 300 1 && target/m-helpers/release/host sizes
target/m-helpers/release/relay_wipe && target/m-helpers/release/ssh e2e
harness/agent-blood/build.sh OUT2 && target/m-agentblood/release/diff 300000 4 301 && OUT2/wipe
# harness/agent-net: steps 1 to 4 of "Rebuild and rerun" in reports/archive/early/helpers-2-agent-program.md
#    expected: 45 scenarios, 42 lines differ

# 7. Since then, for speed: blood/sjson and its copies, blood/quick.
harness/quick/build-blood.sh && (cd harness/quick && cargo test --offline --locked -- --nocapture)
harness/quick/bench-hosts.sh OUT3 && cargo run --offline --locked --release -p vb-sjson --bin bench
```

## State

- **Every module with a port builds, and its Blood tests and its harness run, on
  Linux. No harness found a difference between Blood and its original that the
  Mac's report does not have**, but for the two things Rust leaves open on x86-64
  (NaN bits, and which of 0 and -0 is the least), which the harness now allows there.
- **The skip trap is closed.** A harness run without the Blood library fails, on
  every platform (below).
- In 17 of the modules the harness makes the same number of comparisons on both
  systems, from the same seeds.
- Not comparable here: the apps' Swift, which needs a Mac; the drawn UI, which
  is AppKit.
- **Nothing was rerun on a Mac.** The list above is what must be.

## The table

Default counts and seeds of each harness. "Comparisons" are cases compared with
the reference, fixed vectors and random ones together.

| Module | Blood tests, mine | Blood tests, Mac | Comparisons, mine | Mismatches, mine | Comparisons, Mac | Mismatches, Mac | Mac's from | Speed: Blood / Rust, mine (5) |
|---|--:|--:|--:|--:|--:|--:|---|---|
| usage | 15 | 15 | 5,634 | 0 | 5,634 | 0 | verify.md | **0.38 to 0.52** |
| login_page | 20 | 20 | 7,379 | 0 | 7,379 | 0 | verify.md | 0.81 to 1.00 |
| genpass | 12 | 12 | 7,438 | 0 | 7,438 | 0 | verify.md | SLOW 1.19 to 1.55 |
| csv | 18 | 18 | 29,560 | 0 | 29,560 | 0 | verify.md | 0.74 |
| totp | 35 | 35 | 7,068 | 0 | 7,068 | 0 | verify.md | SLOW 0.57 to 1.10 |
| item | 19 | 19 | 2,232,673 | 0 | 2,232,673 | 0 | verify.md | SLOW 0.87 to 1.64 |
| idscan | 32 | 32 | 2,247,218 | 0 | 2,247,218 | 0 | verify.md | SLOW 1.00 to 1.04 |
| merge | 23 | 23 | 8,000 | 0 | 8,000 | 0 | verify.md | SLOW 0.78 to 1.37 |
| code_import | 22 | 22 | 9,110 | 0 | 9,110 | 0 | verify.md | SLOW 0.84 to 1.11 |
| health | 26 | 26 | 19,806 | 0 | 19,806 | 0 | verify.md | SLOW 0.53 to 4.3, and one below |
| behind | 16 | 16 | 312,470 | 0 | 312,470 | 0 | verify.md | SLOW 0.41 to 1.03 |
| picture | 17 | 17 | 2,314 (1) | 0 | 2,314 | 0 | verify.md | SLOW 0.34 to 1.11, and 2.0 |
| picture_gallery | 18 | not in a report | 3,979 (1) | 0 | not in a report | | | SLOW 0.73 to 1.06 (6) |
| picture_key | 17 | not in a report | 5,888 (1) | 0 | not in a report | | | SLOW 1.00 to 1.10 (6) |
| password_import | 19 | 18 (2) | 53,491, with Kotlin alone | 0 | 5,705 (2) | 0 | verify.md | 0.77, built-in 0.79 (helpers-speed.md) |
| list_model | 30 | 29 (2) | 18,734 with the rule; 5,580 with Kotlin | 0; 13 as documented | 5,780 (2) with the rule | 0 | verify.md | against Kotlin 0.30 to 2.5 (7) |
| sjson | 10 | not in a report | 4,971,109 | 0 | not in a report | | | SLOW 0.14 to 0.94; only checked up to 1.20 (sjson.md) |
| cryp | 3 | not in a report | through the four below | | | | |  |
| blob | 3 | not in a report | 5,999 | 0 | 333 vectors, 5,000 random (3) | 0 | phase-6/seam.md | 0.52 to 0.98 (seam-modules.md) |
| share | 4 | not in a report | 6,296 | 0 | 432 and 5,000 (3) | 0 | phase-6/seam.md | 0.80 to 1.01 (seam-modules.md) |
| device | 5 | not in a report | 6,596 | 0 | 532 and 5,000 (3) | 0 | phase-6/seam.md | 0.91 to 0.95 |
| vaults | 4 | not in a report | 6,269, and 6,672,384 names | 0 | 423 and 5,000 (3), and 6,672,384 names | 0 | phase-6/seam.md | SLOW 0.15 to 1.01 (seam-modules.md) |
| quick | 9 | none run | 11,659,183 (earlier today) | 0 | none run | | quick.md | 0.15 to 0.98; two of 10 and 19 ns over (quick.md) |
| sites (new) | 3 | none | 53,567,082 of each seed | 0 | not run | | sites.md | 0.46 to 1.22 (sites.md) |
| pqid | 9 | see pqid.md | 748,298 | 0 | 748,298 | 0 | HANDOFF.md | 0.68 to 0.95 (pqid.md) |
| xchacha | 12 | 12 | 1,000,000, one seed | 0 | 2,500,000, two seeds | 0 | xchacha.md | 0.16 to 0.71; HChaCha20 alone 1.24 |
| helpers/relay, mcp | 44 (4) | see helpers.md | 300 sessions, 7,934 lines, with the Rust | 0 | 600 sessions, 16,231 lines, with the Swift | 0 | helpers.md | 0.54 to 0.98 (helpers-speed.md) |
| helpers/native_host | 44 (4) | " | 300 sessions, 7,129 messages, with the Rust; 200 to `vulti-host` | 0 | 300 sessions, 6,676, with the Swift; 1,500 to `vulti-host` | 0 | helpers.md | 0.76 to 0.97 (helpers-speed.md) |
| helpers/ssh_agent | 44 (4) | " | 1,190 texts, 484 vectors, 2,215,606 and 1,112,064 characters, 1,000,000 random | 0 | the same, and three more seeds | 0 | helpers.md | SLOW 0.17 to 1.84 (helpers-speed.md) |
| helpers/agent, with Kotlin | 44 (4) | " | 200 sessions, 5,913 lines, 156,879 calls | 0 | 2,400 sessions, 72,674 lines, 961,637 calls | 0 | helpers.md | start 0.01 of the JVM's (helpers-speed.md) |
| helpers/agent, the tools' rules with the Rust | 44 (4) | 22 | 4,842,909 calls in 300,000 sessions; 200,000 broken sessions | 0; 0 | 4,842,909; the same | 0; 0 | helpers-2-agent-tools.md | 0.09 to 1.08 (helpers-speed.md) |
| helpers/agent_net, with Kotlin | 44 (4) | " | 45 scenarios, 2,852 lines | 42 lines, the same ones | 45 scenarios, 2,850 lines | 42 lines | helpers-2-agent-program.md | not measured (7) |
| ui_proto | 6 | 6 | no harness | | no harness | | phase-5/prototype.md |  |
| ui_scout/ui_probe, native_in_blood | 4, 2 | 4, not stated | no harness | | no harness | | phase-5/scout.md |  |
| sync | none written | none | no harness | | no harness | | sync.md |  |

`picture_key`'s Blood tests need a quiet machine: with other work on all four
cores, 3 of the 17 ran into Blood's limit of 30 s a test; alone, 17 pass. Its harness takes most of an hour on four cores, nearly all of it hiding.

1. After the allowances of "Where the reference itself is another", below.
2. An older state of the module; it and its harness have grown since.
3. The harness counts each vector three times (Rust direct, Rust through C,
   Blood), so 3 x 333 + 5,000 = 5,999: the same cases on both systems.
4. The helpers are one workspace: `blood test` in any of its folders runs all 44.
5. Measured at `64951c1`, one benchmark at a time, Rust with link-time optimisation as Vulti
   ships it, Blood as a `cdylib`, which on Linux clang always compiles (this note first said "by its own
   back end"; the helpers and `quick`, `pqid`, `sites` are static archives by the built-in one): the ratio of the fastest runs, over the
   operations the module's own benchmark has. SLOW: one of them is over 1.00 (decision 13).
   Most of these benchmarks time one side after the other, and this machine changes speed by up
   to 2 for seconds at a time: a ratio within about 0.1 of 1.00 says little. `quick`'s and `sjson`'s take
   turns and give medians.
6. The benchmark was cut off by my time limit: 12 gallery pictures of its list, 4 operations of
   `picture_key`.
7. These benchmarks need the Swift original, and stop without it; `list_model`'s does its
   Kotlin half. `agent_net` has none for its network side.

Wipe and escape checks (a secret looked for in the process's memory after the
call, each with a planted copy that must be found) pass on Linux in `blob`,
`share`, `device`, `vaults`, `sjson`, `csv`, `genpass`, `health`, `idscan`,
`item`, `merge`, `totp`, `code_import`, `picture_key`, the agent and the relays,
but for one case of `blood-mcp` ("For the owner"). `usage`, `login_page`, `behind`,
`picture_gallery`, `password_import` and `list_model` have none.
20 rules taken out of `helpers/agent` one at a time: 20 caught, as on the Mac.

**What is over 1.00**, by module (the ratio of the fastest runs):

| Module | Operations |
|---|---|
| vaults | `derive`, `derive_decoy` 1.01: the seam's calls. (13.5 and 6.0 were the benchmark's own calls, on Blood's side only: seam-modules.md) |
| health | `estimate_bits` of 13 characters 4.3 (0.09 ms against 0.02), `breach_prefixes` 1.07 to 1.13; `analyze` of no logins 0.07 ms where the Rust takes well under a microsecond |
| picture | `conv_decode` of 0 bits, the call alone, 2.0 (0.7 us more); fft 1.09 to 1.11, xcorr, blur by 2, resize and whiten 1.04 to 1.09 |
| helpers/ssh_agent | blob and signature of an Ed25519 key 1.59 and 1.84 (7 and 10 ns), blob of a P-256 key 1.10 (helpers-speed.md) |
| item | `from_wifi_qr` 1.64, `kinds` 1.26, `json` of a large ID 1.25, `search_text` of it 1.05, `json` of a card 1.06 |
| genpass | `password_bits` 1.55, `generate_password` 1.28, `strength_line` and `human_duration` 1.19 (all under 0.1 us apart) |
| merge | 20 KB of notes 1.05 to 1.37, one login 1.24, edits apart 1.12 to 1.98, `combine` 1.10 to 1.15 |
| code_import, totp, behind, idscan, picture_gallery, picture_key | `plan` 1.11; `join` 1.10 and three at 1.01 to 1.04; `of_devices` 1.03; 1.00 to 1.04; five pictures 1.02 to 1.06; `embed` 1.06 to 1.10 |

The new JSON reader is not the cause: `merge`, `item`, `code_import`, `csv`, `health` and
`totp` with the old one time alike. None of these but `sjson` and `quick` was given to me to speed up.

Two things were run on the way and are not in the counts: the first `agent_net` run
had 18 scenarios more that differed, all from this container having no UTF-8 locale
(Java wrote "?" for "…"); `kotlin/run.sh` sets one now. The Rust and `vc_kit` tests
of the crypto seam pass, `release` among them, which was macOS only.

## The skip trap

`load_or_skip` gave "no library: skipped" unless `VB_REQUIRE_BLOOD=1`, and
looked for `libvb_<m>.so` where `scripts/build-blood.sh` wrote `.dylib`. So on
Linux whole runs passed with the Blood side never called.

- `harness/kit` and the `usage` harness now panic when the library is missing or
  does not load, on every platform and with no variable to turn it off. The
  script writes `.so` off macOS.
- The apps' runners of `list_model` and `password_import` are the same: missing
  is a failure. Off macOS the Swift runner is not asked for, and the tests that
  need it are `ignored` with that reason, or print that Swift was not compared.
- **Shown:** each module's test programs were run with the library's path set to
  a file that is not there. Every program that calls Blood failed, with
  "Blood library for ... not built". Those that passed call only the Rust
  (`usage` compat and seam, `sjson` copies, `picture` wipe, `picture_key` before),
  but for `picture_key` findings, whose one Blood test is `ignored` unless asked for.
- `VB_ALLOW_SKIP=1` in `harness/picture_gallery` now only passes over the check of
  the reference's source against a clone of Vulti.

## Can the harnesses fail here? Broken copies

One line changed in a copy outside the repository, built, and compared on Linux.
The unbroken copies of the three picture modules pass. All 28 broken ones are caught:

| Module | Change | Found |
|---|---|---|
| usage | `back >= 0` to `> 0` | 62 of 1,684 |
| login_page | `len() > 32` to `>= 32` | 5 of 5,000 |
| genpass | `> MAX_WORDS` to `>=` | 265 of 5,000 |
| csv | period 30 to 31 | 31 of 5,000 |
| totp | `held >= 8` to `> 8` | 484 of 2,068 |
| item | `== IDENTITY` to `!=` | 47 of 5,000 |
| idscan | `letters < 2` to `< 3` | 11 of 5,000 |
| merge | `created_at ==` to `!=` | 494 of 5,000 |
| code_import | `digits > 8` to `> 7` | 34 of 1,370 |
| health | `len >= 3` to `> 3` | 526 of 19,004 |
| behind | `updated_at > held` to `>=` | 123 of 2,878 |
| password_import | a comma inside quotes splits | 121 of 710 |
| list_model | `long < 4` to `< 5`; `same.len() < 2` to `< 3` | 2 and 97 of 5,000 |
| list_model | `bytes < 1000` to `< 1001`; `bytes < 999500` to `< 999501`; `>= 50000` to `> 50000` | 2, 2 and 8 of 7,588 |
| blob, share, device, vaults | an id's length; the padding; retired entries; the slot's size | 9 of 333, 48 of 432, 60 of 532, 58 of 423 |
| picture | a neighbour too far; 1e-7 of a blur's width; a number where a NaN was | 30, 32 and 4 of 500 |
| picture_gallery | 128 to 128.4 in JPEG; a NaN made black | 70 and 6 of 300 |
| picture_key | the greatest gives the least; the least of 0 and -0 is -1 | 1 and 1 of 17 lists |

The first of the three in `list_model`'s file sizes was missed at first: random sizes
seldom fall on a boundary. `sizes_about_every_boundary` was written for it (every
size to 2,099 and 60 to either side of 14 more), and Blood's own tests got the sizes
1,000, 1,499 and 1,500. It runs on a Mac too.

So the allowances for NaNs and zeros hide neither a NaN that became a number nor a
last place. No broken copies were made here of the relays, the SSH agent, `agent_net`,
`sjson`, `pqid` or `xchacha`; those of `quick` (9) and of the agent's rules (20) were.

## What had to change for Linux

| What | Why | Change |
|---|---|---|
| `blob`, `cryp`, `device`, `share`, `vaults` | `package.blood` linked a macOS `.tbd` | a `linux: Link`, and `crypto-seam/build.sh` builds and copies `libvulti_crypto.so` (ignored by git) |
| `picture_key` | calls Apple's `__sincosf_stret` and `__sincos_stret` | `linux/sincos.c`, those two names over glibc's `sincosf` and `sincos`; linked on Linux only |
| Wipe and escape checks | used `mach_vm_region` | a Linux side in `vb_scan.h`, the `watch.c` files and `vb_kit::memory` (`/proc/self/maps`, `process_vm_readv`) |
| `helpers` | `proc_pid_rusage`, `DYLD_INSERT_LIBRARIES`, `rsync`, `swiftc` | `smaps_rollup`, `LD_PRELOAD`, a copy into an empty folder, no Swift |
| `helpers/agent_net` | Blood's own link keeps two functions of a core this program never calls, and refuses `--gc-sections` in `package.blood` | `build.sh` links Blood's archive with `cc -Wl,--gc-sections`, as `build-linux.sh` already did with zig |
| `picture`, `picture_gallery`, `picture_key` | see the next section | harness only |

## Where the reference itself is another on x86-64

Three things, all in the picture modules, none of them the port. On a Mac each
comparison is as strict as it was.

1. **NaN bits.** Rust promises neither sign nor payload of a NaN that arithmetic
   makes. On x86-64 the machine's own NaN is negative, and of two NaNs the first
   operand's is kept, so two builds of one expression differ. The harness takes
   two NaNs in the same place as equal **on x86-64 only** and prints how many:
   3,041 in
   `picture`'s random cases, 13,112 in `picture_gallery`'s (1,074 and 2,410 in their
   vectors' cases). Every value that is not a NaN is still compared bit for bit.
2. **The least and the greatest of 0 and -0.** Rust says either may come back.
   Blood gives what arm64 gives; the Rust on x86-64 gave the other in 2 of
   the `picture_key` arithmetic cases. That pair alone is let by, on x86-64 only, in `math` 10 and 11.
3. **The stored vectors are the Mac's libm's.** glibc rounds some answers another
   way, so the Rust reference does not reproduce the files on Linux either
   (11 of `picture`'s 1,754 answers, NaNs aside, and 108 of `picture_gallery`'s 2,859, NaN bits counted, and 176
   of `picture_key`'s 1,062, whose inputs partly come from libm too, are others). Off macOS the tests of the files are `ignored`, and
   `the_cases_agree_here` runs the same cases against the live reference.

So `picture_gallery` draws, and `picture_key` marks, with a few
last-place differences between Linux and a Mac, in the Rust as in Blood. A key
hidden on one system and read on the other was not tested here.

## What does not run on Linux

| What | Why |
|---|---|
| `ui_proto`, `ui_scout/ui_probe`, `ui_scout/native_in_blood` as programs | their windows are AppKit in Objective-C (`mac/*.m`) and their drive scripts are Swift. `blood check` and their Blood tests pass here after `blood pkg fetch`; `ui_proto` compiles and stops at the link, at the missing `up_*` functions. A Linux shell would be a new port |
| `ui_scout/native_shell`, `rust_core` | Swift; and a `.dylib` made with `install_name_tool`. No tests in either |
| `sync` | not a port yet: 20 copied files and no tests, `harness/sync` has no harness (`sync.md`). `blood check` passes |
| Swift originals: the `list_model` and `password_import` runners, `swift-mcp`, `swift-host`, `swift-rawjson`, `helpers-test` | Apple's Foundation is what they are compared for. So `mcp` probe, ids, directed, sessions and the rest, and `host` sessions and sizes, need a Mac |
| `ssh e2e` | needs `ssh-add` and `ssh-keygen`, which are not on this machine. Not a platform limit |
| Two of the Rust's own tests in `vb-picture_key` (`every_gallery_picture_holds_a_key`, `hide_returns_only_pictures_the_key_reads_from`) | started, and stopped unfinished: too slow on this machine. No Blood in them |
| Source checks of `picture` and `picture_key` (`tests/reference.rs`) | the pinned commits `bcfd1b8d` and `1b34077a` are not in the clone I have. **These two tests fail here**; the copies' hashes in Blood's README pass |
| `a_picture_made_to_be_slow_is_given_up_on` | a wall-clock limit of 8 s in the Rust's own test, 17.1 s here with nothing else running. No Blood in it |

## For the owner

1. **`blood-mcp` on Linux kept a piece of a line handed over in `VULTI_MCP_PENDING`,
   while the harness's scanner ran in it.**
   - *What the line holds:* one message of the AI program to Vulti, not answered
     yet when the helper was updated. **It can hold a secret:** `vulti_add_secret`
     takes a private key or a seed phrase in it, `vulti_note` a login's notes.
   - *Where:* the main thread's stack, below its live frames, among pieces of other
     environment variables and addresses inside the C library and its loader. So it looks like
     registers saved while the program started. Not on the heap or another stack.
   - *When:* only with the scanner loaded, which starts a second thread in the
     helper. `relay_wipe`: 5 of 10 runs, 15 to 37 of 60 letters. From outside,
     `/proc/PID/mem`: 43 of 60 runs with the scanner, 8 letters in one place;
     **0 of 60 without it** (0 of 60 in an earlier set too). A C program that only
     wipes the variable, under the same scanner: 0 of 60. So it takes the scanner's
     thread and something this program does; **what exactly I did not find.**
   - *The others:* the Swift helper reads the variable too; the Mac's scan found
     nothing of it in the Blood one, and I cannot run Swift. The Rust `vulti-relay` does
     not read it at all: it has no such case.
   - *How likely:* the variable is written only by the Swift helper of 0.1.12 and
     before, which exists on a Mac alone. On Linux nothing sets it.
   - *To see it:* `harness/helpers/build.sh OUT relays`, then
     `harness/helpers/wipe/pending.py OUT`. The port was not changed.
2. **`build-linux.sh` of `harness/agent-net` makes a program without arguments.** Its
   C `main` does not set `__blood_argc` and `__blood_argv`, which Blood's own `main`
   does, so the program only prints its usage. I met the same in the native build
   and fixed it there (`build.sh`); the zig script I could not run, and left.
3. The picture differences between systems, above.


## Where `sites` lives in Blood

The Rust module `sites` (`crates/vulti-core/src/sites.rs`, 357 lines) has **no Blood
package of its own and is ported in part**, in `blood/quick/sites.blood`; `blood/actlog`,
`blood/vault`, `blood/passkey` (cut out of it) and `blood/sync` have copies.

| Function of sites.rs | In Blood | Compared with the Rust |
|---|---|---|
| `normalize_host`, `released_site`, `SHARED_HOSTING` | yes | yes: `harness/quick`, test `hosts`, 500,000 hosts a seed, two seeds, 0 mismatches |
| `site_of_login`, `site_name`, `ends_in_number`, `ipv4` | yes | through what calls them (`find`, `rebuild`, `name_key`): not one by one |
| `is_space`, `trim`, `lower`, `fold`, `clean`, `typed_host`, `lookup`, `without_www`, `to_store`, `key`, `labels`, `query`, `from_text` | **no**, not in this file | no |

`blood/login_page` and `blood/list_model` have address and label rules of their own,
ports of other Rust or of the apps, compared by their own harnesses. `harness/sites`
compares the Rust with the apps and runs no Blood.

## Not in this piece

`actlog`, `passkey`, `seal`, `seal3`, `vault`, `vault3`, `unlock`, `cosign`,
`emergency`, `pairing`, `shares`, `sshroot`, `keys`, `mlkem`, `mldsa`, `frost`,
`p256`, `p384`: other sessions'. Their own reports have the Linux numbers;
`linux-and-acvp.md` has the primitives. `harness/sites`, `-rules`, `-import-rust`,
`-list-rust` and `-agent-tools` compare Rust with the apps and test no Blood module.

Not checked: constant time of any code on Linux, glibc other than
this machine's, musl, arm64 Linux.

## How to rerun on Linux

`JAVA_HOME` a JDK 17, `kotlinc` on the path, `J` the jar of JNA 5.17.0, `V` a clone
of Vulti, which the manifests name as `file:///Users/dev/Dev/Vulti/vulti`
(`git config --global url."file://$V".insteadOf ...`).

```sh
crypto-seam/build.sh                       # and scripts/build-blood.sh for each module
VULTI_REPO=$V VB_JNA=$J harness/list_model/build-refs.sh
export VB_JAVA=$JAVA_HOME/bin/java VB_PI_JAVA=$JAVA_HOME/bin/java VB_JNA=$J VB_PI_JNA=$J VULTI_CLONE=$V VULTI_REPO=$V
CARGO_PROFILE_RELEASE_LTO=off cargo test --offline --locked --release --workspace
VULTI_CLONE=$V VB_JNA=$J harness/helpers/build.sh OUT relays agents
```

I built with link-time optimisation off, which the workspace has on: a build with it was
too slow on four cores and I stopped it. The Blood libraries are not affected.
