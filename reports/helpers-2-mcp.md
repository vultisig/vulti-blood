# `vulti-mcp` and the browser host in Blood, brought up to date

An experiment, second round; the first is `helpers.md`. Blood 0.0.22, macOS on
Apple silicon, 2026-12-25. The originals are those of Vulti commit `3f6bfc16`,
unchanged: Swift `vulti-mcp` and `vulti-native-host`, Rust `vulti-relay`.
Nothing here is installed or used by Vulti.

## Answer

**Both programs are whole again and match the new originals: 0 mismatches in
every comparison below.** The app they talk to was played by the harness. The
old Blood programs had mismatches in each of these tests that they were run on.

**Neither can ship.** Blood still builds no macOS x64 and no Windows program,
and its Linux ones have never been run. The real app has never been on the
other end.

**What Vulti gains now:** a hang in the Swift `vulti-mcp`, with a reproduction
("Found in Vulti", 1).

**Before going further with Blood here:** Vulti's own `vulti-relay` already does
both jobs in Rust, and has code for Windows and Linux. It starts as fast as the Blood and uses
less memory.

## What was compared

Output, frames sent to the app and exit status, byte for byte. "Old Blood" is the
first round's program in the same test, run first, on fewer cases.

| `vulti-mcp` | Cases | Mismatches | Old Blood |
|---|---:|---:|---|
| what is read out of a message: id, id of a cut one, method, type | 1,000,000 messages | 0 | no such test |
| lines with odd ids, damaged or not, no app | 200,000 lines | 0 | 5,606 in 20,000, against Swift and Rust |
| written by hand; sizes around 1 MiB | 189 lines; 64 cases | 0 | 83 |
| lines of one character or byte | 129,788 | 0 | 1 |
| sessions in which the app comes and goes | 800; 22,305 lines, 482 too large | 0 | 50 of 60 |
| the same against `vulti-relay` | 600; 16,523 lines | 0 | 26 of 40 |
| sessions with updates in bursts | 150; 11,091 lines, 2,202 connections | 0 | 38 of 40 |
| Swift and Blood by turns, each update handing over to the other | 60; 4,126 lines | 0 | not run |
| a line left by a helper of 0.1.12 or before | 43 environments | 0 | 36 |

| Browser host | Cases | Mismatches | Old Blood |
|---|---:|---:|---|
| message sizes up to 64 MiB and one more; replies around the limit | 10; 40 | 0 | 3 |
| sessions | 700; 15,674 messages, 309 refused as too large | 0 | not run |
| the same against `vulti-relay` | 600; 13,199 messages | 0 | not run |
| `vulti-host` as the app, against speaking to it directly | 1,500 messages, 133 saves | 0 | not run |

- **Vulti's own test of its helpers** (`apple/Harness/HelpersTest.swift`,
  unmodified) passes on the Blood programs, all 10 checks, as on the Swift ones.
- Starting the app, 10 cases with a script in place of `/usr/bin/open`: as
  expected (Blood only, not run on the Swift). `agent-` messages and `code-ask-status` do not start it. Both programs
  give up on an app that does not come after about 20.5 s.
- `vulti-relay` differs from the Swift by design for text that is not UTF-8,
  over 1 MiB, or nested over 512 deep, so its sessions leave those out.
- In the update sessions the harness sends a blank line when an answer does not
  come, because the Swift can hang there ("Found in Vulti", 1): 264 times for the Swift in
  the 150 sessions, never for the Blood, which was given 8 seconds first. So the
  outputs match, but not when they come.

## Differences left in on purpose

1. After two updates before one answer, the Swift can wait for the client's next
   line before it answers. The Blood answers.
2. A line a little over 1 MiB with its id at the end: the Swift finds the id or
   answers `null`, depending on how the line arrives. The Blood always answers `null`.
3. A type that starts with `agent-` and then a combining mark (19 of the
   1,000,000 messages): the Swift does not take it for an `agent-` message and would
   start the app. The Blood does not start it.

## Stubbed, and what is real

- **The app's socket** comes from a test variable only. The place where the real
  app listens is not in the code.
- **`/usr/bin/open`** is replaced by the program that `VULTI_HELPER_OPEN` names;
  without it nothing is started.
- **Real:** the restart after an update. The program replaces itself with the new
  file, and the unanswered lines go over in a socket, not in the environment.

## Secrets in memory

A secret goes through, then all memory the process can write is searched for any 8
characters of it in a row. **0 left in every case, Blood and Swift alike.** No
leak turned up that needed a fix.

- Both programs: request, reply, near 1 MiB, too long, no app, app closes, reply cut
  short, 300 messages in a burst.
- `vulti-mcp` also: text that is not UTF-8, a secret in the id, in the id of a line
  too long, lines handed over in an update, and a line left in the environment.
- The search works: it finds the secret (53 places or more) while the app holds
  the request, and in an environment variable the program does not know.

## Size, start and memory

| | Blood | Swift | Rust `vulti-relay` (both jobs) |
|---|---:|---:|---:|
| `vulti-mcp`: size | 487,366 B | 111,320 B | 518,048 B |
| first answer | 1.7 to 2.6 ms | 4.9 to 6.0 ms | 1.8 to 1.9 ms |
| footprint; peak resident | 1.16; 4.02 MiB | 1.72; 6.39 MiB | 1.05; 1.69 MiB |
| browser host: size | 453,902 B | 87,152 B | the same file |
| first answer | 1.9 to 2.1 ms | 5.1 to 5.6 ms | 1.8 to 1.9 ms |
| footprint; peak resident | 1.17 to 1.19; 3.89 MiB | 1.72; 6.36 MiB | 1.05; 1.66 MiB |

- Times: the medians of three rounds of 9. **Other work was running (load 7 to
  9)**, so they are only good for comparing.
- Sizes of the originals are without the test switch. Start and memory were
  measured on the builds with it.
- The Blood grew by 68,032 B and 51,136 B since the first round.
- Lines, comments included, tests not: Blood 452 for `vulti-mcp`, 108 for the host
  and 364 shared. Swift 273, 59 and 378. Rust 500 for both.

## Platforms

No toolchain was downloaded.

| Target | Result |
|---|---|
| macOS arm64 | built, run, everything above |
| Linux x64, arm64 | built with `build-linux.sh` through the zig already here, 1,015,736 to 1,085,752 B; **never run**. Blood's own link fails: no Linux system libraries here |
| macOS x64 | fails, even for a program that prints one word: Blood problem 1 |
| Windows x64, arm64 | the host compiles, but there is no linker here. `vulti-mcp` is refused earlier: it uses `fcntl` and `exec`, so it would need Windows code of its own |

## Found in Vulti

Nothing was changed there.

1. **The Swift `vulti-mcp` can hang after two updates in a row.** If its file is
   replaced twice before one request is answered, the request waits until the client
   sends another line; a client that waits for the answer first waits for ever.
   Cause: `Lines.handOver` calls `more()`, which goes on to a blocking read of stdin
   when the lines handed over by the first update are used up. Reproduce: `mcp twice`.
2. A line between 1 MiB and about 64 KiB more, with its id at the end, is refused
   with the id or with `null`, by timing: 15 to 5 in 20 tries. Reproduce: `mcp late`.
3. `hasPrefix("agent-")` compares whole characters, so `agent-` followed by a
   combining mark (`{"type":"agent-\u0301"}`) does not count and would start the app.
   Harmless as far as seen.

The defects 1 to 5 of the first report no longer show in these tests.

## Blood problems

None was sent to anyone.

1. **No macOS x64**, as before, now with the smallest program:
   ```
   namespace hello
   pub fn main() -> u8 {
       provide { std.os.Libc } { std.os.write_stderr("hi\n") }
       0
   }
   ```
   `blood build hello.main --release --target macos-x64`: "unsupported relocation
   with subtraction expression".
2. **A C function that returns NULL traps, although the pointer has `is_null`.**
   `Option<std.ffi.MutPtr<u8>>` as the return type works.
   ```
   pub extern service Own { fn getenv(name: std.ffi.CStr) -> std.ffi.MutPtr<u8> = "getenv" }
   let p = Own.getenv(c"NOT_SET")      // blood trap: assertion_failed
   if p.is_null() { 3 } else { 4 }     // never reached
   ```
3. **`blood check` passes what `blood build` refuses.** With `gettid` marked
   `@target(os: "linux")`, `if std.os.macos() { Own.getpid() } else { Own.gettid() }`
   checks, then: "foreign symbol 'gettid' is @target(os = "linux") and reachable on
   aarch64-apple-darwin". `if std.os.target() is .Linux` works.
4. An `extern` function of one's own may not take a `str`, though `std`'s do;
   `std.ffi.CStr` with `c"…"` works.

## Checks

- `blood check` ok; `blood test --release` 14 passed, 0 failed; `blood lint` 0
  findings, for the three packages. In a copy of the whole `blood/helpers`, with the
  other agents' packages: 42 passed, 0 failed.
- `harness-helpers/build.sh OUT relays test` ran to its end in this repo. Minutes
  later cargo refused the root workspace because `harness-p256`, another agent's
  folder, was a second workspace root.
- The harness crate has no `cargo test` tests; its programs are the tests.
- No `std.Unsafe`, no cryptographic code.

## What blocks shipping

- macOS x64 and Windows builds, or the originals stay for those.
- The Linux builds run on real machines.
- The real socket and `/usr/bin/open` put in, and a build signed by Vulti's team: the
  app's `PeerCheck` refuses any other, and was not tried.
- A trial with the real app, an MCP client and each browser. None was done.
- Blood is pre-alpha.

## Running it again

```
harness-helpers/build.sh OUT relays [test]
export VB_HELPERS_BIN=OUT VB_HELPERS_TMP=<a folder with a short path>
mcp probe N SEED | directed | ids N SEED | blank | sessions N SEED | rust N SEED
mcp update N SEED | swap N SEED | pending | twice | late
host sessions N SEED | rust N SEED | sizes | dev-host N SEED | launch
relay_wipe                         # relay_wipe ssh: the SSH agent, needs `agents`
OUT/helpers-test MCP HOST FOLDER   # Vulti's own test
harness-helpers/build-linux.sh OUT mcp native_host
```

The Kotlin agent stays at its old commit, now in `harness-helpers/AGENT_COMMIT`.
