# `vulti-mcp` and the browser host in Blood, brought up to date

An experiment, second round; the first is `helpers.md`. Blood 0.0.22, macOS on
Apple silicon, 2026-12-25. The originals are those of Vulti commit `22917303`
(branch `harden-mcp-hang`), unchanged: Swift `vulti-mcp` and `vulti-native-host`, Rust `vulti-relay`.
Nothing here is installed or used by Vulti.

## Answer

**Both programs are whole again and match the new originals: 0 mismatches in
every comparison below.** The app they talk to was played by the harness. The
old Blood programs failed most of the same tests.

**Neither can ship.** Blood still builds no macOS x64 and no Windows program,
and its Linux ones have never been run. The real app has never been on the
other end.

**What Vulti gained:** a hang in the Swift `vulti-mcp` and an id that was lost by
timing. Both are fixed on `harden-mcp-hang` (`hardening/mcp-hang.md`), and the
Blood now follows the fixed Swift. The Blood of `e380269` fails Vulti's new test.

**Before going further with Blood here:** Vulti's own `vulti-relay` already does
both jobs in Rust, and has code for Windows and Linux. It starts as fast as the Blood and uses
less memory.

## What was compared

Output, frames sent to the app and exit status, byte for byte. "Before" is the
Blood that preceded this change, on fewer cases: of `e380269` against the fixed
Swift, or, marked *, of the first round against `3f6bfc16`.

| `vulti-mcp` | Cases | Mismatches | Before |
|---|---:|---:|---|
| what is read out of a message: id, id of one that goes by in pieces, method, type | 1,000,000 messages | 0, and 22 on purpose | no such test |
| lines with odd ids, damaged or not, no app | 200,000 lines | 0 | 5,606 in 20,000 * |
| written by hand; sizes around 1 MiB, the id first or last | 189 lines; 88 cases | 0 | 28 |
| lines over 1 MiB, the id anywhere, a third of them damaged | 2,000 lines | 0 | 65 in 100, Swift and Rust counted |
| lines of one character or byte | 129,788 | 0 | 1 * |
| sessions in which the app comes and goes | 800; 21,835 lines, 477 too large | 0 | 5 of 60 |
| the same against `vulti-relay` | 600; 16,701 lines, 380 too large | 0 | 3 of 40 |
| sessions with updates in bursts | 12; 1,051 lines, 74 updates in a burst | 0 | 38 of 40 * |
| Swift and Blood by turns, each update handing over to the other | 6; 524 lines, 30 updates in a burst | 0 | not run |
| a line left by a helper of 0.1.12 or before | 43 environments | 0 | 36 * |
| id at the end of a line a little too long (`late`) | 40 | 0; found every time | never found |

| Browser host | Cases | Mismatches | Before |
|---|---:|---:|---|
| message sizes up to 64 MiB and one more; replies around the limit | 10; 40 | 0 | 3 * |
| sessions | 700; 15,292 messages, 315 refused as too large | 0 | not run |
| the same against `vulti-relay` | 600; 13,373 messages | 0 | not run |
| `vulti-host` as the app, against speaking to it directly | 1,500 messages, 182 saves | 0 | not run |

- **The update sessions are few.** The machine was very busy, and runs of 150 and 60
  sessions were stopped unfinished for the hand-off; they had printed no mismatch. Against
  `3f6bfc16`, 150 and 60 sessions gave 0, but that was the Blood before this change.
- No session needed the blank line that once woke a hanging helper. The harness now
  counts one as a mismatch.
- **Vulti's own test of its helpers** (`apple/Harness/HelpersTest.swift` of
  `22917303`, unmodified) passes on the Blood programs, all 14 checks, as on the
  Swift ones. The Blood of `e380269` stops at the third.
- Starting the app, 10 cases with a script in place of `/usr/bin/open`: as expected
  (Blood only, not run on the Swift). `agent-` messages and `code-ask-status` do not
  start it. Both programs give up on an app that does not come after about 20.5 s.
- `vulti-relay` differs from the Swift by design for text that is not UTF-8 or is
  nested over 512 deep, and for a line both too long and broken: it answers `null`
  where the Swift and the Blood give an id that was whole before the break (172 of
  the 2,000 long lines).

## Differences left in on purpose

The two of the last round, the hang and the timed id, are gone. Left, both about
which messages start the app:

1. A type that starts with `agent-` and then a combining mark (21 of the
   1,000,000 messages): the Swift does not take it for an `agent-` message and would
   start the app. The Blood does not start it. Vulti decided to leave the Swift so.
2. A type that starts with `agent-` and has the byte A9 where it is no UTF-8 (1 of
   the 1,000,000): the Swift takes it for text, the Blood does not and would start the
   app. This is Apple's `JSONSerialization` (macOS 26.6): of the bytes 80 to FF alone
   in a string, it turns A9 into U+FFFD and refuses all others. No Vulti client sends
   either.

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
  too long at its start or its end, lines handed over in an update, and a line left in the environment.
- The search works: it finds the secret (53 places or more) while the app holds
  the request, and in an environment variable the program does not know.

## Size, start and memory

| | Blood | Swift | Rust `vulti-relay` (both jobs) |
|---|---:|---:|---:|
| `vulti-mcp`: size | 487,366 B | 116,056 B | 518,320 B |
| first answer | 1.7 to 2.6 ms | 4.9 to 6.0 ms | 1.8 to 1.9 ms |
| footprint; peak resident | 1.16; 4.02 MiB | 1.72; 6.39 MiB | 1.05; 1.69 MiB |
| browser host: size | 453,902 B | 86,896 B | the same file |
| first answer | 1.9 to 2.1 ms | 5.1 to 5.6 ms | 1.8 to 1.9 ms |
| footprint; peak resident | 1.17 to 1.19; 3.89 MiB | 1.72; 6.36 MiB | 1.05; 1.66 MiB |

- Times: the medians of three rounds of 9. **Other work was running (load 7 to
  9)**, so they are only good for comparing.
- Sizes of the originals are without the test switch. Start and memory were
  measured on the builds with it.
- Start and memory in the table are of `3f6bfc16` and the Blood that matched it. After this
  change the peaks were within 0.05 MiB of it, one round at load 70, where times say nothing.
- After refusing one line a little over 1 MiB, the peaks are 5.03 (Blood), 7.33 (Swift) and
  2.73 MiB (Rust).
- The Blood grew by 68,032 B and 51,136 B since the first round.
- Lines, comments included, tests not: Blood 560 for `vulti-mcp`, 108 for the host
  and 362 shared. Swift 365, 59 and 376. Rust 567 for both.

## Platforms

No toolchain was downloaded.

| Target | Result |
|---|---|
| macOS arm64 | built, run, everything above |
| Linux x64, arm64 | built with `build-linux.sh` through the zig already here, 1,015,736 to 1,087,992 B; **never run**. Blood's own link fails: no Linux system libraries here |
| macOS x64 | fails, even for a program that prints one word: Blood problem 1 |
| Windows x64, arm64 | the host compiles, but there is no linker here. `vulti-mcp` is refused earlier: it uses `fcntl` and `exec`, so it would need Windows code of its own |

## Found in Vulti

Items 1 and 2 are fixed at `22917303`; the text is of `3f6bfc16`.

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

- `blood check` ok; `blood test --release` 15 passed, 0 failed; `blood lint` 0
  findings, for the three packages. The whole
  `blood/helpers` workspace was not checked again after this change.
- `harness-helpers/build.sh OUT relays test` builds all programs; its last step, cargo
  in the root workspace, failed because `harness-passkey`, another agent's folder,
  had no `Cargo.toml` yet. The harness crate was built in a copy instead.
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
mcp update N SEED | swap N SEED | pending | long N SEED | twice | late
host sessions N SEED | rust N SEED | sizes | dev-host N SEED | launch
relay_wipe                         # relay_wipe ssh: the SSH agent, needs `agents`
OUT/helpers-test MCP HOST FOLDER   # Vulti's own test
harness-helpers/build-linux.sh OUT mcp native_host
```

The Kotlin agent stays at its old commit, now in `harness-helpers/AGENT_COMMIT`.

## State at hand-off

**Done and verified:** the Blood sources match `22917303`, the commit in
`harness-helpers/APPS_COMMIT`. Nothing is left to do to follow `harden-mcp-hang` up to there.

**Done, less verified:** updates in bursts, at the small volume above. `relay_wipe ssh`
and the `agents` part of `build.sh` were not run after the changes.

**Not started:** commits after `22917303` on that branch. They were announced as for the
Rust relay only, perhaps with a change for a line both too long and broken. Then:
repin `APPS_COMMIT`, and run `mcp long`, `mcp rust` and `helpers-test`.

**Rebuild and rerun**, on a Mac with Blood 0.0.22, Xcode's tools and a Vulti clone that has
the pinned commit (`VULTI_CLONE` names it; that commit was not pushed when this was written):

```
VULTI_CLONE=<clone> harness-helpers/build.sh OUT relays test
export VB_HELPERS_BIN=OUT VB_HELPERS_TMP=<a folder with a short path>
OUT/helpers-test OUT/blood-mcp OUT/blood-native_host <folder>
target/m-helpers/release/mcp update 150 82
target/m-helpers/release/mcp swap 60 92
```

**Traps**
- The comparisons need macOS: the originals are Swift for it, and `relay_wipe` uses its memory calls.
- If cargo refuses the root workspace, some `harness-*` folder is half made. `build.sh`
  has built the programs by then; build `harness-helpers` and `harness-kit` in a workspace of their own.
- `update` and `swap` are slow on a busy machine: macOS looks at every new helper file. At
  load 60 to 100, 150 sessions were not done in 12 minutes.
- `relay_wipe` once ended in a crash of the scanner, which looked at a program still
  starting. It now waits for a first answer; the two runs since were clean.

## Again after the socket's place was changed (2026-12-26, Linux x64)

The helpers now find their socket through `relay/place.blood`. Blood 0.0.23; built by `build.sh OUT relays test`. **No Swift runs on Linux.** So where the
harness wants a Swift program, it was given the Blood one from before the change (`7164f455`), which shows only that nothing changed.

| Against | What | Mismatches |
|---|---|---:|
| Rust `vulti-relay` | `mcp rust 300 1`: 7,934 lines; `host rust 300 1`: 7,129 messages | 0 |
| `vulti-host` directly | 200 messages, 19 saves | 0 |
| known answers | `host launch` | 0 |
| the Blood before | `mcp probe` 200,000; `ids` 20,000 (17,702 also to the Rust); `directed` 88 sizes; `long`; `blank` 129,788; `sessions 150 2`: 4,307 lines; `update 6`; `swap 4`; `twice`; `late` 40 | 0 |
| the Blood before | `host sessions 200 2`: 4,374 messages; `host sizes` | 0 |

- **Not run:** the Swift itself, and `mcp pending`, which stops at Linux's limit on the length of one variable.
- `relay_wipe`: 0 left in 21 of 22 cases. The one, `pending`, is the Linux finding of `reports/crypto/linux-all-modules.md`: the helpers from before the change have it too (2 of 3 runs; the new ones 4 of 4). It comes and goes, so these few runs do not compare the two.
