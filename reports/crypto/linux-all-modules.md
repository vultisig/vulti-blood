# Every Blood module on Linux x86-64

Nothing here ships and nothing is production ready. 2026-12-25, a shared 4-core
cloud machine (glibc, x86-64), Blood 0.0.22 as installed. No port was changed:
only `package.blood` link lines, scripts and harnesses, each by platform.

"Mine" is this session's run on Linux. "Mac" is what the named report says of
Apple silicon; I did not rerun it and have no Mac.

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
- **Nothing was rerun on a Mac.** The list at the end is what must be.

## The table

Default counts and seeds of each harness. "Comparisons" are cases compared with
the reference, fixed vectors and random ones together.

| Module | Blood tests, mine | Blood tests, Mac | Comparisons, mine | Mismatches, mine | Comparisons, Mac | Mismatches, Mac | Mac's from |
|---|--:|--:|--:|--:|--:|--:|---|
| usage | 15 | 15 | 5,634 | 0 | 5,634 | 0 | verify.md |
| login_page | 20 | 20 | 7,379 | 0 | 7,379 | 0 | verify.md |
| genpass | 12 | 12 | 7,438 | 0 | 7,438 | 0 | verify.md |
| csv | 18 | 18 | 29,560 | 0 | 29,560 | 0 | verify.md |
| totp | 35 | 35 | 7,068 | 0 | 7,068 | 0 | verify.md |
| item | 19 | 19 | 2,232,673 | 0 | 2,232,673 | 0 | verify.md |
| idscan | 32 | 32 | 2,247,218 | 0 | 2,247,218 | 0 | verify.md |
| merge | 23 | 23 | 8,000 | 0 | 8,000 | 0 | verify.md |
| code_import | 22 | 22 | 9,110 | 0 | 9,110 | 0 | verify.md |
| health | 26 | 26 | 19,806 | 0 | 19,806 | 0 | verify.md |
| behind | 16 | 16 | 312,470 | 0 | 312,470 | 0 | verify.md |
| picture | 17 | 17 | 2,314 (1) | 0 | 2,314 | 0 | verify.md |
| picture_gallery | 18 | not in a report | 3,979 (1) | 0 | not in a report | | |
| picture_key | 17 | not in a report | 5,888 (1) | 0 | not in a report | | |
| password_import | 19 | 18 (2) | 53,491, with Kotlin alone | 0 | 5,705 (2) | 0 | verify.md |
| list_model | 30 | 29 (2) | 18,734 with the rule; 5,580 with Kotlin | 0; 13 as documented | 5,780 (2) with the rule | 0 | verify.md |
| sjson | 10 | not in a report | 4,971,109 | 0 | not in a report | | |
| cryp | 3 | not in a report | through the four below | | | | |
| blob | 3 | not in a report | 5,999 | 0 | 333 vectors, 5,000 random (3) | 0 | phase-6/seam.md |
| share | 4 | not in a report | 6,296 | 0 | 432 and 5,000 (3) | 0 | phase-6/seam.md |
| device | 5 | not in a report | 6,596 | 0 | 532 and 5,000 (3) | 0 | phase-6/seam.md |
| vaults | 4 | not in a report | 6,269, and 6,672,384 names | 0 | 423 and 5,000 (3), and 6,672,384 names | 0 | phase-6/seam.md |
| quick | 9 | none run | 11,659,183 (earlier today) | 0 | none run | | quick.md |
| pqid | 9 | see pqid.md | 748,298 | 0 | 748,298 | 0 | HANDOFF.md |
| xchacha | 12 | 12 | 1,000,000, one seed | 0 | 2,500,000, two seeds | 0 | xchacha.md |
| helpers/relay, mcp | 44 (4) | see helpers.md | 300 sessions, 7,934 lines, with the Rust | 0 | 600 sessions, 16,231 lines, with the Swift | 0 | helpers.md |
| helpers/native_host | 44 (4) | " | 300 sessions, 7,129 messages, with the Rust; 200 to `vulti-host` | 0 | 300 sessions, 6,676, with the Swift; 1,500 to `vulti-host` | 0 | helpers.md |
| helpers/ssh_agent | 44 (4) | " | 1,190 texts, 484 vectors, 2,215,606 and 1,112,064 characters, 1,000,000 random | 0 | the same, and three more seeds | 0 | helpers.md |
| helpers/agent, with Kotlin | 44 (4) | " | 200 sessions, 5,913 lines, 156,879 calls | 0 | 2,400 sessions, 72,674 lines, 961,637 calls | 0 | helpers.md |
| helpers/agent, the tools' rules with the Rust | 44 (4) | 22 | 4,842,909 calls in 300,000 sessions; 200,000 broken sessions | 0; 0 | 4,842,909; the same | 0; 0 | helpers-2-agent-tools.md |
| helpers/agent_net, with Kotlin | 44 (4) | " | 45 scenarios, 2,852 lines | 42 lines, the same ones | 45 scenarios, 2,850 lines | 42 lines | helpers-2-agent-program.md |
| ui_proto | 6 | 6 | no harness | | no harness | | phase-5/prototype.md |
| ui_scout/ui_probe, native_in_blood | 4, 2 | 4, not stated | no harness | | no harness | | phase-5/scout.md |
| sync | none written | none | no harness | | no harness | | sync.md |

`picture_key`'s Blood tests need a quiet machine: with other work on all four
cores, 3 of the 17 ran into Blood's limit of 30 s a test; alone, 17 pass. Its harness takes most of an hour on four cores, nearly all of it hiding.

1. After the allowances of "Where the reference itself is another", below.
2. An older state of the module; it and its harness have grown since.
3. The harness counts each vector three times (Rust direct, Rust through C,
   Blood), so 3 x 333 + 5,000 = 5,999: the same cases on both systems.
4. The helpers are one workspace: `blood test` in any of its folders runs all 44.

Wipe and escape checks (a secret looked for in the process's memory after the
call, each with a planted copy that must be found) pass on Linux in `blob`,
`share`, `device`, `vaults`, `sjson`, `csv`, `genpass`, `health`, `idscan`,
`item`, `merge`, `totp`, `code_import`, `picture_key`, the agent and the relays,
but for one case of `blood-mcp` ("For the owner"). `usage`, `login_page`, `behind`,
`picture_gallery`, `password_import` and `list_model` have none.
20 rules taken out of `helpers/agent` one at a time: 20 caught, as on the Mac.

Two things were run on the way and are not in the counts: the first `agent_net` run
had 18 scenarios more that differed, all from this container having no UTF-8 locale
(Java wrote "?" for "…"); `kotlin/run.sh` sets one now. The Rust and `vc_kit` tests
of the crypto seam pass, `release` among them, which was macOS only.

## The skip trap

`load_or_skip` gave "no library: skipped" unless `VB_REQUIRE_BLOOD=1`, and
looked for `libvb_<m>.so` where `scripts/build-blood.sh` wrote `.dylib`. So on
Linux whole runs passed with the Blood side never called.

- `harness-kit` and the `usage` harness now panic when the library is missing or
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
- `VB_ALLOW_SKIP=1` in `harness-picture_gallery` now only passes over the check of
  the reference's source against a clone of Vulti.

## Can the harnesses fail here? Broken copies

One line changed in a copy outside the repository, built, and compared on Linux.
The unbroken copies of the three picture modules pass. Of 26 broken ones, 25 are caught:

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
| list_model | `bytes < 1000` to `< 1001` | **not found** by the random cases, the one test I ran it on |
| blob, share, device, vaults | an id's length; the padding; retired entries; the slot's size | 9 of 333, 48 of 432, 60 of 532, 58 of 423 |
| picture | a neighbour too far; 1e-7 of a blur's width; a number where a NaN was | 30, 32 and 4 of 500 |
| picture_gallery | 128 to 128.4 in JPEG; a NaN made black | 70 and 6 of 300 |
| picture_key | the greatest gives the least; the least of 0 and -0 is -1 | 1 and 1 of 17 lists |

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
| `sync` | not a port yet: 20 copied files and no tests, `harness-sync` has no harness (`sync.md`). `blood check` passes |
| Swift originals: the `list_model` and `password_import` runners, `swift-mcp`, `swift-host`, `swift-rawjson`, `helpers-test` | Apple's Foundation is what they are compared for. So `mcp` probe, ids, directed, sessions and the rest, and `host` sessions and sizes, need a Mac |
| `ssh e2e` | needs `ssh-add` and `ssh-keygen`, which are not on this machine. Not a platform limit |
| Two of the Rust's own tests in `vb-picture_key` (`every_gallery_picture_holds_a_key`, `hide_returns_only_pictures_the_key_reads_from`) | started, and stopped unfinished: too slow on this machine. No Blood in them |
| Source checks of `picture` and `picture_key` (`tests/reference.rs`) | the pinned commits `bcfd1b8d` and `1b34077a` are not in the clone I have. **These two tests fail here**; the copies' hashes in Blood's README pass |
| `a_picture_made_to_be_slow_is_given_up_on` | a wall-clock limit of 8 s in the Rust's own test, 17.1 s here with nothing else running. No Blood in it |

## For the owner

1. **`blood-mcp` on Linux can keep a piece of a line that an old helper hands it
   in `VULTI_MCP_PENDING`.** In 5 of 10 runs of `relay_wipe`, 8 to 30 places
   on its main stack still held 8 bytes in a row of the 60-letter secret after the
   answer (15 to 37 letters of it). 0 in the 13 other `blood-mcp` cases and in the
   browser host. Seen from outside by reading `/proc/PID/mem`, a piece was there
   in 8 of 30 runs with the scanner loaded, and in 0 of 30 without it, so it
   needs the scanner's second thread. Lazy binding is not the cause. **I did not find the
   cause.** The port was not changed. The Mac's report has no such leftover.
2. **`build-linux.sh` of `harness-agent-net` makes a program without arguments.** Its
   C `main` does not set `__blood_argc` and `__blood_argv`, which Blood's own `main`
   does, so the program only prints its usage. I met the same in the native build
   and fixed it there (`build.sh`); the zig script I could not run, and left.
3. The picture differences between systems, above.


## Not in this piece

`actlog`, `passkey`, `seal`, `seal3`, `vault`, `vault3`, `unlock`, `cosign`,
`emergency`, `pairing`, `shares`, `sshroot`, `keys`, `mlkem`, `mldsa`, `frost`,
`p256`, `p384`: other sessions'. Their own reports have the Linux numbers;
`linux-and-acvp.md` has the primitives. `harness-sites`, `-rules`, `-import-rust`,
`-list-rust` and `-agent-tools` compare Rust with the apps and test no Blood module.

Not checked: speed on Linux, constant time of any code on Linux, glibc other than
this machine's, musl, arm64 Linux.

## Needs a Mac

Nothing below was compiled on macOS. The changes for the Mac are meant to be none
in what is computed or compared. The first line is the one that matters most.

```sh
# 0. libraries, then every harness of the workspace, as before
crypto-seam/build.sh
for m in behind blob code_import csv device genpass health idscan item list_model \
  login_page merge password_import picture picture_gallery picture_key share sjson \
  totp usage vaults; do scripts/build-blood.sh $m; done
harness-list_model/build-refs.sh
cargo test --offline --locked --release --workspace
```

| Changed | What to run on its own | What to look for |
|---|---|---|
| `vb_kit::memory` (the Mac's region loop moved into the kit) | `cargo test --release -p vb-item --test wiped`; `-p vb-idscan --test wipe`; `-p vb-picture_key --test wipe` | the control is found, then 0 |
| `vb_scan.h`, `escaped.c`, the `watch.c` files | `cargo test --release -p vb-genpass -p vb-csv -p vb-health -p vb-merge -p vb-code-import -p vb-totp -p vb-sjson` (`wipe`, `escaped`) | the same |
| `crypto-seam` | `cargo test --release -p vc-crypto -p vc-kit` | `release` still reads the names with `nm -gU` |
| Picture harnesses | `cargo test --release -p vb-picture -p vb-picture_gallery -p vb-picture_key` | "0 NaNs of other bits passed over"; the vector files' tests run, `the_cases_agree_here` is ignored |
| `list_model`, `password_import` | the tests of both | both apps compared; nothing `ignored` for want of Swift |
| `harness-helpers` | `harness-helpers/build.sh OUT relays test agents`, then the runs of `reports/helpers.md` | the Swift comparisons; `relay_wipe` with four programs |
| `harness-agent-blood`, `harness-agent-net` | their `build.sh`, `diff 300000 4 301`, `scripts/suite.sh` | the numbers in the table |

## How to rerun on Linux

`JAVA_HOME` a JDK 17, `kotlinc` on the path, `J` the jar of JNA 5.17.0, `V` a clone
of Vulti, which the manifests name as `file:///Users/dev/Dev/Vulti/vulti`
(`git config --global url."file://$V".insteadOf ...`).

```sh
crypto-seam/build.sh                       # and scripts/build-blood.sh for each module
VULTI_REPO=$V VB_JNA=$J harness-list_model/build-refs.sh
export VB_JAVA=$JAVA_HOME/bin/java VB_PI_JAVA=$JAVA_HOME/bin/java VB_JNA=$J VB_PI_JNA=$J VULTI_CLONE=$V VULTI_REPO=$V
CARGO_PROFILE_RELEASE_LTO=off cargo test --offline --locked --release --workspace
VULTI_CLONE=$V VB_JNA=$J harness-helpers/build.sh OUT relays agents
```

I built with link-time optimisation off, which the workspace has on: a build with it was
too slow on four cores and I stopped it. The Blood libraries are not affected.
