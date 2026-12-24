# Vulti's helper programs in Blood

An experiment: four programs without a window, each run beside the original.
Nothing here is installed, registered or used by Vulti. Blood 0.0.22
(#609f4152), macOS on Apple silicon, 2026-12-24. The originals are those of
Vulti commit `0342b561` (branch harden-apps), unchanged.

## Answer

| Program | State | Mismatches | Recommendation |
|---|---|---:|---|
| `vulti-mcp`, the MCP relay | whole | 0 | ready to trial behind a switch, in own builds on Apple silicon |
| browser native-messaging host | whole | 0 | the same |
| SSH agent, a library and a test program | the protocol; keys, asking and the app's socket are not in it | 0 | keep as canary |
| `vulti-agent`, the remote agent | MCP, tools, asks, saves, grants; no network, joining or cryptography | 0 | keep as canary until the network (phase 8) is there |

**None can ship.** Blood builds no macOS x64 and no Windows program here, and
the Linux ones were linked but never run. By the rule that no device is
dropped, each original has to stay for those anyway.

**What Vulti gains now, without Blood:** the comparison found four defects in the
Swift `vulti-mcp` and secrets left in both Swift helpers' memory. See "Found in Vulti".

## Comparison

| | Blood | Original |
|---|---:|---:|
| **`vulti-mcp`**: size | 419,334 B | Swift 84,776 B; Rust `vulti-relay` 497,744 B |
| first answer | 1.63 ms | Swift 4.03 ms |
| memory: footprint, peak resident | 1.23, 3.98 MiB | Swift 1.77, 6.39 MiB |
| lines | 264, and 522 shared with the host | Swift 199; Rust 474 (both relays) |
| **native host**: size | 402,766 B | Swift 81,752 B |
| first answer | 1.40 ms | Swift 3.72 ms |
| memory | 1.22, 3.88 MiB | Swift 1.70, 6.33 MiB |
| lines | 113, and the 522 | Swift 137 |
| **SSH agent**: size, over an empty core | 185,176 B | no program of its own |
| first answer; peak resident | 4.52 ms; 1.84 MiB | not measured |
| lines | 587, of them 166 the seam | `ssh.rs` 613 and `SshAgent.swift` 388: both do more |
| **`vulti-agent`**: size, over an empty core | 634,296 B | 25.5 MiB Java runtime and 5.56 MB of library jars, then the app's jar and core |
| first answer | 1.5 ms | JVM 69 ms; 87 ms on the runtime that ships |
| footprint | 1.2 MiB | JVM 40.8 MiB; 36.8 MiB |
| lines | 2,236, and `sjson` 597 | Kotlin 1,311 for the four files ported |

- Start-up and memory: median of 9, from the start to the first answer. **Other
  work was running (load 11 to 24)**, so the times are only good for comparing.
  Three rounds of the relays gave Blood 1.4 to 2.0 ms and Swift 3.7 to 5.0 ms.
  The SSH agent's was one round, timed from Python under the heaviest load.
- The Blood agent has no core library or network in it; nor does the Kotlin one
  measured, which runs over stand-ins. Both would grow.
- The runtime was made with the `jlink` line of `desktop/build.gradle.kts`. The
  app's own jar was not built.
- Lines are whole files, with comments, without tests.

## Platforms

| Target | Result |
|---|---|
| macOS arm64 (14.0 and later) | built and run; everything below was tested here |
| Linux x64, arm64 (glibc 2.28) | built with `build-linux.sh`, **never run**: Blood's archive, linked by the zig that was already installed. 963,128 to 1,303,608 B; the SSH agent 675,000 and 728,696 B |
| macOS x64 | fails: Blood problem 2 |
| Windows x64 | the program does not link here, and archives are refused for Windows |
| Windows arm64 | archives are refused; a program was not tried |

## 1. `vulti-mcp`

Works: all of `apple/MCP/main.swift`: lines to frames, starting the app and
waiting for it, errors for open requests when the app goes, `list_changed`, and
starting itself anew after an update. Nothing is stubbed; the app is a fake.

Proof, `mcp` in `harness-helpers`. The Swift is compiled with `DEBUG`, which lets
the socket's path be set. Last run on the final build:

- 199,958 lines with odd ids and nesting, and 127 written by hand: 0.
- 129,276 lines of one character: 0.
- 600 random sessions, 16,231 lines, 2,590 connections: 0. Earlier 5,500
  sessions, 150,644 lines: 0. (One further file of 500 was cut off by its time limit.)
- 20 sessions with an update in them, 17 restarts: 0.
- It gives up on an app that does not come after 20.2 s.

Deliberate differences: an id over 4 KiB comes back as `null`; an id is echoed as
it was written, not rounded again; a number out of range is answered, where the
Swift is silent.

## 2. Browser native-messaging host

Works: all of `apple/NativeHost/main.swift`. `crates/vulti-host` is no relay but
a development host that answers by itself, so it served as the app behind the
Blood host, compared with speaking to it directly.

- Sizes around each limit, 40 replies past it: 0.
- 300 random sessions, 6,676 messages: 0. Earlier 1,000 sessions, 22,752: 0.
- 1,500 messages to `vulti-host`, 141 saves, 219 replies with logins: 0.

No browser was used, and no manifest written.

## 3. SSH agent

Works: listing keys, signing requests, the rules for what may be signed (sign-ins,
and `sshsig` with a namespace), key lines, frames, and one connection served to its
end. Not in it: hashing, signing and the curve check (Rust, through
`seam/helpers_ssh.h`), and from `SshAgent.swift` the list of keys, Secure Enclave
keys, asking the user, naming the program that asks, and the app's socket.

Against `vulti-core`'s `ssh.rs` at `fac1e20`:

- 1,190 texts by hand; every character in key names and lines (2,215,606 and
  1,112,064); 1,000,000 random texts for each of seeds 1, 2, 3 and 11: 0, no traps.
- `vectors/helpers_ssh.json`, 484 vectors: 0.
- The system's `ssh-add` and `ssh-keygen` list, sign and verify with both kinds of
  key, and are refused what they should be; 32 clients at once: 0 wrong.

Not tested: a real sign-in through `sshd`. It needs an SSH setup of its own.

## 4. `vulti-agent`

What the original does. It holds a member's sealed package, and opened in memory
the passwords that are always shared. Ask-first passwords come with a grant and
are kept sealed until it ends. It has 13 tools. **`vulti_get` does return
passwords the owner shared or allowed.** That no tool returns one is a rule of the
desktop app's rotation tools, not of this program.

Ported: MCP with its waits and cancelling, the 13 tools with their arguments and
texts, ask-first and 2FA-code asks, `saves.json` and `grants.json`.

Not ported, and called through one interface that the harness fakes: joining, the
network (iroh, phase 8), automatic sync, the vault and quick store, key files, and
all cryptography. Nor the commands of `AgentMain.kt` (`join`, `status`, `--version`).

Proof. `RemoteAgent.kt`, `AgentMcp.kt`, `AgentSaves.kt`, `SealedGrants.kt`, `Fs.kt`
and `Json.kt` are compiled unmodified with the installed `kotlinc`, over stand-ins
for the engine. Both agents get the same calls from the same fake core. Compared:
every reply, every call to the core, and both files after each step.

- Final build: 2,400 random sessions, 72,674 lines, 961,637 calls of the core: **0
  mismatches, 0 traps**. 4,852 secrets were in replies, none that may not be.
- Of 100 pieces of text the agent can say, 99 came up in these runs. The other, an
  ask that ran out unanswered, came up in one earlier run, also equal.
- As programs on stdin and stdout: a ping is answered while a call waits, a
  cancelled call gets no reply, and waits are answered after the input ends: equal.

The harness forgives one difference: the Kotlin cuts a long list after a number of
UTF-16 units, which can halve a character and put a `?` there. The Blood leaves the
half out.

Two corrections to the harness on the way: the fake core delivered events with
calls that only one side makes, and a random password once held the mark by which
secrets are found. After the second, a rule weakened on purpose was still caught
(16 replies).

Other deliberate differences:

- Text that is not UTF-8, and half a surrogate pair, are parse errors; the Kotlin
  replaces them or lets them through.
- A line is at most 4 MiB, and at most 64 calls wait at once.
- One loop, not a thread for each request: a slow call of the core holds up the rest.
- Ids are echoed as written. Numbers in text must have ASCII digits.

## Secrets in memory

A secret of 60 characters goes through; then the process's memory is searched for
any 8 characters of it in a row. One whole copy is 53 places.

| | Blood | Original |
|---|---:|---:|
| both relays, 7 cases | 0 in each | Swift: 0 to 477 |
| private key sent to the SSH agent by `ssh-add` | 0 | not searched |
| agent: an ask-first password given, and its notes | 0 | Kotlin 848; 1,166 |
| agent: a new password from `vulti_edit`; from `vulti_add` | 0 | Kotlin 712; 549 |
| agent: a password always shared | 53: the opened package, kept by design | Kotlin 901 |

The Kotlin has stand-ins for its engine here; the real one was not searched.

## Found in Vulti

Nothing was changed there.

1. `vulti-mcp` (Swift) crashes on `{"id":-1e999}`: exit 134.
2. It loses lines it has already read when it starts itself anew after an update.
3. It passes a pending line to its new self through the environment, which stays
   in the process's memory. Read in the source; whether another program can see
   it there was not tested.
4. It rounds numbers in the ids it echoes.
5. Both Swift helpers keep relayed secrets in memory (table above).
6. `ssh.rs`: `unbase64` accepts text whose length is 1 more than a multiple of 4.
   The Blood does the same, for parity.
7. Remote agent: `vulti_note` with `replace` and an `add` that is no text replaces
   the notes and says "Added the line". Ported as it is.

`vulti-relay` (Rust) already does both relays' work and is not tied to one
platform. It was only measured here, not compared.

## Blood problems

None of these was sent to anyone.

1. **A valid loop is refused** ("LenderKilled: lender was overwritten or dropped
   while a loan was live"). An index instead of `for v in` works.
   ```
   namespace play
   const NAMES: [str; 2] = ["one", "two"]
   fn pick(want: str) -> str {
       let found = NAMES[0]
       for v in NAMES { if v == want { found = v } }
       "$found!"
   }
   ```
2. **No macOS x64.** Any of these programs, `blood build --release --target macos-x64`:
   "unsupported relocation with subtraction expression, symbol '_.fn_…' can not be
   undefined in a subtraction expression". `--emit staticlib` is refused for it.
3. **No Linux link of its own**: "cannot open Scrt1.o", "crti.o", "crtbeginS.o".
   Nor for Windows x64.
4. **`std.sys.Fs.write_atomic` makes files 0644.** A file with secrets needs 0600,
   and there is no way to ask. The agent has its own writer.
5. **`std.text.trim` and `split_whitespace` know only ASCII spaces**, while
   `is_whitespace` knows Unicode's: `std.text.trim("\u{A0}x\u{A0}").len()` is 5.
   `std.text.lower("\u{130}")` is one byte, `i`; the full mapping has three.
6. `std.time.format_rfc3339` drops zeros at the end of a fraction (`.12Z`).
7. `std.Malformed.at` is the input's length when the input ends too soon.
8. One refused stage hides the errors of the next.
9. `std.json.Doc` leaves escaped strings in freed memory: already in
   `reports/upstream/json-doc-unwiped.md`; `sjson` is used instead.

## Checks

- `blood check`: ok. `blood test --release`: 19 passed, 0 failed.
- `blood lint`: 0 warnings, 5 pieces of advice (`large_copy_struct`, 72 to 136 bytes,
  in `agent`), left: those structs hold positions, not secrets.
- No `std.Unsafe`. No cryptographic code was written or changed.

## What would have to be true to ship

**All of them**
- Blood builds for macOS x64 and for Windows, or the originals stay there.
- The Linux builds are run on real machines of both kinds.
- Blood is no longer pre-alpha, or someone answers for its compiler and runtime.

**The two relays**
- They are built in Xcode's targets, signed by Vulti's team with the hardened
  runtime and the identifiers `org.vulti.mcp` and `org.vulti.native-host`. The app's
  `PeerCheck` tests the identifier, the team and that the file is the one in its
  bundle. The builds here are signed ad hoc and it would refuse them: right.
- `PeerCheck` is tried with such a build, and the host with each browser. Neither was done.

**The SSH agent**: a real sign-in, and the app's asking before each signature.

**`vulti-agent`**: the network and automatic sync, the real core behind the
interface, reading what installed agents have stored, a loop that a slow call
does not hold up, and a trial against a real owner's device.

## Running it again

```
harness-helpers/build.sh OUT          # everything, from the pinned commit
export VB_HELPERS_BIN=OUT VB_HELPERS_KT=OUT/kt VB_HELPERS_TMP=<short folder>
mcp directed | ids N SEED | blank | sessions N SEED | update N SEED
host sizes | sessions N SEED | dev-host N SEED | launch
ssh cases | chars | fuzz N SEED | vectors | e2e
agent steps N SEED | live | wipe | bench
relay_wipe
harness-helpers/build-linux.sh OUT mcp native_host ssh_agent agent
```

`Cargo.lock` changed: cargo added `vb-helpers`, `ed25519`, `ed25519-dalek` and
`vulti-core` at `fac1e20`. Nothing is committed.
