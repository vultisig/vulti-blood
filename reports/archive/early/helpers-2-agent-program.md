# The whole `vulti-agent` program in Blood

An experiment, second round. Blood 0.0.22, macOS on Apple silicon, 2026-12-25.
The original is `vulti-agent` of Vulti commit `3f6bfc16` (pushed branch
`align-core`). Nothing here is installed or used by Vulti.

## Answer

**There is a Blood `vulti-agent` that runs from start to exit, but it is not yet
whole: it cannot find or reach a real device.** It joins, keeps its files, syncs
with the owner's devices, serves MCP and stops as the original does, over TCP on
one computer. Three parts of the network are missing:

| Missing | Now |
|---|---|
| finding devices on the local network (mDNS) | a stand-in: a file that lists addresses (`VB_AGENTNET_PEERS`) |
| reaching devices through tailcat | addresses are kept, never dialed |
| reaching devices through iroh | nothing |

**Against the original: 45 scenarios, 2,850 lines compared, 42 lines differ, in 3
scenarios.** 40 are damaged files, where the original crashes. The other 2 are one
exit time, which did not differ in three repeats. Some differences are masked and
not in that count; see "What the comparison leaves out".

**What crosses the seam to Rust:** all cryptography, keys, random bytes, the
formats of vault, packages and grants, and the rules for site names. Sockets,
framing, files, JSON, timers and all decisions are Blood's.

**It cannot ship** (see "What blocks shipping").

## The original, part by part

Lines are those of the ranges ported, with comments. "Engine" is
`android/vault/src/main/java/com/vulti/engine`, "desktop" is
`desktop/src/main/kotlin/com/vulti/desktop`. The exact ranges are in
`harness-agent-net/scripts/loc.py`.

| Part | Original | Lines | In Blood today |
|---|---|---:|---|
| command line, join with three tries, "Still waiting" | desktop `agent/AgentMain.kt` | 123 | yes, `main.blood` |
| MCP loop on stdin and stdout | desktop `agent/AgentMcp.kt` 44–94 | 51 | yes, `main.blood` |
| putting it together | desktop `agent/RemoteAgent.kt` 39–47, 94–168 | 84 | yes, `core.blood` |
| the 13 tools | the rest of `AgentMcp.kt`, `RemoteAgent.kt`; `AgentSaves.kt`, `SealedGrants.kt` | | yes, the package `agent`, not part of this work |
| joining | Engine `Engine.kt` | 419 | yes, `join.blood`; the share code is read in Rust |
| frames, messages, sockets | Engine `Wire.kt` | 401 | yes, `wire.blood`; sealing in Rust |
| files sent in pieces | Engine `BlobPipe.kt` | 107 | yes, `wire.blood` |
| automatic sync as a member | Engine `AutoSync.kt` | 718 | yes, `hub.blood` |
| asks for codes and logins, grants | Engine `AutoSync.kt` | 378 | yes, `asks.blood`; grants opened in Rust |
| the shared quick store | Engine `Quick.kt` | 284 | control flow only; the store is Rust's |
| membership, saves, waiting packages | Engine `Store.kt` | 283 | yes, `store.blood`; sealing in Rust |
| tailcat addresses kept | Engine `Tailcat.kt` 155–235 | 81 | yes, `store.blood` |
| files on disk | desktop `core/DesktopStore.kt`, `core/Fs.kt` | 309 | yes, `store.blood` |
| finding devices | desktop `core/Mdns.kt` | 257 | **stand-in** |
| tailcat, iroh transports | the rest of `Tailcat.kt`; `libvulti_net` | | **not done**; needs the existing Go and Rust libraries behind the seam |
| an agent's own vault | `Store.kt` | | **not done**; the Blood one always says it holds none |
| logging | `[vulti] …` lines on stderr | | **not done** |
| shutdown | end of stdin, then up to `MCP_WAIT_MAX_S` + 10 s for open calls | | yes |
| update | none in the program; only `--version` | | yes; the version is the test build's `9.8.7` |

## The seam

`seam/helpers_agentnet_core.h` has two C functions, `vh_agentnet_call` and
`vh_agentnet_take`, and documents every call that goes through them:

- **Keys and random:** `keys.load`, `key.authorize`, `slots.decoys`, `random`, `sha256`
- **Sessions:** `scan`, `session.respond`, `.finish`, `.seal`, `.open`
- **Packages:** `package.open`, `.logins`, `.sites`, `.find`, `.build`; `quick.find`, `quick.upsert`; `vault.check`
- **Saves:** `entry.seal`, `note.seal`, `blob.id`, `blob.most`
- **Grants:** `grant.open`, `.refresh`, `.only`, `.seal`, `.login`
- **Rules and words:** `site.*`, `label.*`, `labels`, `methods`, `note.line`, `words`, `host.name`, `drop`

Secret keys never cross; Blood holds handles. **Passwords and notes do cross**,
where a tool answers with one. No cryptography was written: the Rust side calls
`vulti-ffi` and `vulti-core` of `3f6bfc16`. The Blood code has no `std.Unsafe`.

## The comparison

`harness-agent-net/src/bin/compare.rs` plays the owner's devices with the real
core, runs each program in a folder of its own and compares the messages it
sends, what it prints, its exit status and its files. The original is built from
the commit with one file replaced, `Mdns.kt`, by the same stand-in, and with the
part of the development platform that it uses cut out (`kotlin/build.sh`).

| Scenarios | Number | Lines | Differ |
|---|---:|---:|---:|
| command line, first start, joining: accepted, refused, wrong code, older host, slow wire, large package, files, again | 14 | 588 | 2 |
| joining: nobody there, nothing listens, silent host, slow owner | 4 | 56 | 0 |
| bad packages, malformed and oversized frames, damaged and half-written files | 5 | 1,120 | 40 |
| MCP and sync: saves, asks, grants, codes, the peer going mid-request, retries, removal, bad messages, restart, killed; each program on the other's files | 22 | 1,086 | 0 |
| **All** | **45** | **2,850** | **42** |

Each scenario's result is in `harness-agent-net/notes/last-run.txt`. Where they
differ:

1. **Damaged key files (18 lines).** The original ends with an exception. Blood
   says `reason=identity.key is damaged`. Both exit 1 and leave the files alone.
2. **A `name.txt` that is not UTF-8 (22 lines).** The original crashes, Blood
   carries on. The later lines follow from that.
3. **One exit time (2 lines).** "Hosts that refuse or go" ended in the 80 s
   step for the original and the 60 s step for Blood. The same in three repeats.

### What the comparison leaves out

- **Older tool replies:** 7 replies of `vulti_edit` and `vulti_cancel` have the
  words of Vulti `336499a`, which the package `agent` follows. The harness counts
  them apart. The request is in `harness-agent-net/notes/REQUESTS.md`.
- **Goodbyes:** 2 times the original closed before its `bye` was out. It did
  that against itself too.
- **Not compared:** `[vulti] …` lines and Java stack traces; random ids, marks and
  times; exit times, except in steps of 20 s; response lengths, except in steps of 100.
- **Known to differ, by reading:** after JSON it cannot read, the original adds
  where it ended ("bad JSON: unexpected end at 16"), Blood says "bad JSON", also to
  the peer. While it builds the quick store, Blood tells the owner how far it is
  every 250 ms, the original at most every 120 ms.
- **Not tried:** the real app at the other end, a real network, more than 15
  connections at once (Blood polls no more than 15), long runs.

A late grant was lost if the program was killed soon after it came. The
comparison now has that case, and it is fixed.

## Numbers

Apple M5 Max, 18 cores, **under heavy load from other work (load average 137 to
169)**: wall times are rough. Median of 11. The original ran with `-Xmx256m` on
OpenJDK 17, not in its shipped package.

| | Original | Blood |
|---|---:|---:|
| `--version`, wall | 86 ms | 11 ms |
| `status`, wall | 1,036 ms | 13 ms |
| first MCP answer, wall | 979 ms | 4 ms |
| memory, idle in `mcp` with nothing shared (resident) | 73 MB | 7 MB |
| program | 19.3 MB, and a Java runtime (306 MB as installed here) | 3.9 MB |
| code for the same parts, without comments and blank lines | 2,227 lines of Kotlin | 2,397 of Blood, and 570 of Rust at the seam |

The gain is from leaving the Java runtime. A program in Rust would have it too;
that was not measured.

## Platforms

| | |
|---|---|
| macOS arm64 | builds and runs; everything above |
| Linux x64, arm64 | link (4.8 and 4.1 MB, `harness-agent-net/build-linux.sh`, with zig); **never run** |
| macOS x64, Windows | refused by Blood 0.0.22 |

## Blood problems met

1. **`blood check` accepts what `blood build` refuses.** In this package a list
   that mixes a borrowed field and a new string passed the check, and the build
   ended with `[lower] unsupported ownership: BIR ownership rule BorrowedWrite`.
   Alone, as in `harness-agent-net/notes/repro`, both refuse it. Two separate
   calls work.

       for r in rows { for s in [r.id, "${r.n}"] { give(mut out, s) } }

2. **Libraries outside the package are refused** (`lib_dirs`), so `build.sh`
   copies the 82 MB Rust library into `agent_net/native/`, which git ignores.
3. **No static archive for macOS** when a package links a library: "cannot embed
   a package's -l/-L/-framework flags".
4. **Builds change tracked files** under `blood/helpers/.blood/`.

## Found in Vulti

**A damaged `name.txt` stops `vulti-agent` for good.** `AgentMain.kt` reads it
with `Files.readString`, which throws on bytes that are not UTF-8, before any
command runs. An agent's MCP server then never answers.

    mkdir d && printf '\360\237\000\001' > d/name.txt
    vulti-agent --dir d status
    Exception in thread "main" java.nio.charset.MalformedInputException: Input length = 4

By reading, `--name` does not help, since the file is read first. Damaged key
files end in a stack trace as well, but there the program has to stop.

## What blocks shipping

1. The three missing network parts.
2. Blood has no macOS x64 or Windows target, and the Linux programs have never run.
3. The tools follow an older Vulti.
4. No test with the real app, and none on a real network.
5. Blood is a pre-alpha language, and this program holds passwords in memory. Its
   own messages are wiped after use; what Blood's runtime copies was not examined.

## State at hand-off

Stopped 2026-12-25 at 10:20. Nothing was running.

**Done and verified**

- The Blood package `blood/helpers/agent_net`: `blood check` says ok for it and for
  `agent`; the release build is the one compared above.
- The Rust side and the harness in `harness-agent-net/`, and the full run above,
  against the sources as they are here.
- `scripts/cargo.sh` and the crate's build; two scenarios after the hand-off files
  were added.

**Done, not verified**

- The two Linux programs link and were never started. A Linux machine can do that first.
- `scripts/suite.sh` and `scripts/measure.py` are the scripts that were used, with
  their paths made arguments. They were not run again since.

**Not started**

- mDNS, tailcat, iroh, an agent's own vault, the `[vulti]` log lines.
- The tool replies of `3f6bfc16` (`harness-agent-net/notes/REQUESTS.md`; the
  package's public functions are in `notes/API.md`).

**Rebuild and rerun** (macOS arm64; from the root of this repository; `W` is any
scratch folder with a full path, `V` a clone of Vulti)

    export W=/full/path/scratch V=/full/path/vulti
    H=$PWD/harness-agent-net
    # 1. The Rust side and the harness
    $H/scripts/cargo.sh $W build --release --locked -p vb-agent-net
    # 2. The Blood program
    $H/build.sh $W/vulti-agent $W/target/release/libvb_agent_net.a
    # 3. The original: its core, then the program (needs kotlinc, JDK 17, JNA 5.17.0 in Gradle's cache)
    git -C $V worktree add --detach $W/ref 3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8
    (cd $W/ref && CARGO_TARGET_DIR=$W/ref-target cargo build --locked -p vulti-ffi --features cli --release)
    VULTI_CLONE=$V $H/kotlin/build.sh $W/kt $W/ref-target/release
    # 4. Compare: one scenario, then all (about 13 minutes)
    export VB_AGENTNET_KT=$W/kt
    $W/target/release/agentnet-compare -v $H/kotlin/run.sh $W/vulti-agent "command line"
    $H/scripts/suite.sh $W/target/release/agentnet-compare $H/kotlin/run.sh $W/vulti-agent $W/results
    # 5. Numbers and lines
    python3 $H/scripts/measure.py $H/kotlin/run.sh $W/vulti-agent $W
    python3 $H/scripts/loc.py $W/ref
    # Only the check, without any Rust
    (cd blood/helpers && blood check agent_net)

Linux programs, after `$H/scripts/cargo.sh $W zigbuild --release -p vb-agent-net --lib
--target x86_64-unknown-linux-gnu.2.28` and the same for `aarch64`:
`$H/build-linux.sh $W/linux $W/target`. It looks for `llvm-ar` in this Mac's
Android NDK; elsewhere set `BLOOD_LLVM_BIN`.

**Known traps**

- `Cargo.toml` names Vulti as `file:///Users/dev/Dev/Vulti/vulti`. Elsewhere put a
  clone there, or point git at one:
  `git config --global url."<clone>".insteadOf file:///Users/dev/Dev/Vulti/vulti`
  with `CARGO_NET_GIT_FETCH_WITH_CLI=true`. Not tried.
- The root Cargo workspace did not load at hand-off, because of other unfinished
  harness crates; hence `scripts/cargo.sh`. The root `Cargo.lock` already has this
  crate's entries.
- The tested harness was the debug build; step 1 builds the release one.
- On Linux the package has no library to link (`package.blood` names one for macOS
  only): use `build-linux.sh`.
- Run `blood build` as well as `blood check` (Blood problem 1).
- Do not commit `blood/helpers/.blood` changes by accident.
- Under heavy load an exit time can fall into the next step of 20 s: repeat that
  scenario alone before believing it.
- "Two owner devices" can differ by one `bye`; the harness counts it apart.
