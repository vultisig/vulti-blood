# The desktop's agent tools in Blood

An experiment; nothing here is used by Vulti. Blood 0.0.22 (#609f4152), macOS on
Apple silicon, 2026-12-25. The original is `vulti-core`'s `agent_tools` at
`7d46538e` (branch align-agent). The branch has moved since, to `70dac8e8`: one
commit, a Kotlin test, nothing under `crates/`.

## Answer

**All 20 tools and all six security rules are in Blood, with 0 mismatches
against the Rust core in 500,000 random sessions (6.58 million tool calls
answered).** It cannot ship: see "What blocks shipping".

**The first Blood port was of something else.** `vulti-agent`, the remote agent,
has 13 tools of its own, and its `vulti_get` gives a password the owner shared
with it, by design. The core's module is the 20 tools of the Mac and desktop
apps, which never give one. So the 20 are a new layer beside it, namespace
`agent.desk`. The 13 are unchanged and still match the Kotlin (300 sessions, 0
mismatches).

**Found in Vulti:** a change can be lost when two agents are connected at once.
See below.

## Tools

| Tool | State | Answered, done / refused |
|---|---|---:|
| `vulti_request_access` | whole | 832,611 / 737,256 |
| `vulti_list_logins` | whole | 165,833 / 72,903 |
| `vulti_start_rotation` | whole | 143,531 / 446,799 |
| `vulti_arm_fill` | whole | 185,868 / 382,544 |
| `vulti_rotation_status` | whole | 32,032 / 107,987 |
| `vulti_commit_rotation` | whole | 25,834 / 135,705 |
| `vulti_abort_rotation` | whole | 24,441 / 115,611 |
| `vulti_check_signin` | whole | 93,678 / 337,962 |
| `vulti_list_pending` | whole | 95,869 / 23,709 |
| `vulti_settle_pending` | whole | 27,790 / 448,400 |
| `vulti_set_second_factor` | whole | 51,286 / 68,348 |
| `vulti_set_label` | whole | 53,468 / 65,747 |
| `vulti_set_site` | whole | 166,098 / 310,956 |
| `vulti_set_username` | whole | 40,191 / 79,186 |
| `vulti_note` | whole | 87,040 / 151,544 |
| `vulti_retire` | whole | 35,846 / 83,197 |
| `vulti_move_secret` | whole | 50,923 / 427,342 |
| `vulti_convert` | whole | 78,414 / 160,253 |
| `vulti_add_secret` | whole | 23,926 / 95,286 |
| `vulti_end_session` | whole | 118,526 / 361 |

Also whole: the MCP frames (`initialize`, `ping`, `tools/list`, errors), the
fill for a page, the extension's reports, lock, keeping the access over a
restart.

## Rules

Tests are in `blood/helpers/agent/desk_tests.blood`. `mutants.py` takes each rule
out of a copy and runs them: 20 changes, 20 caught by the test named for them.

| Rule | Blood test |
|---|---|
| a password goes to a new site only once the user confirms | "a password goes to a new site only once the user says yes in the app"; "after a yes the password goes there, and only there"; "a new access is no yes to a site the agent moved a login to" |
| a new access ends what the last one had begun for other logins | "a new access ends what the last one had begun for other logins" |
| a pending save is settled only for a login the user allowed | "a pending save is settled only for a login the user allowed"; "a login made to look like another one does not get its pending save" |
| a new password handed to a page is not dropped without word of it | "a new password a page got is not dropped without word of it"; "nor when the access ends, a new one begins or the time runs out" |
| a start whose access ended meanwhile begins nothing | "a start whose access ended meanwhile begins nothing" |
| access is for logins that were offered, whatever is answered | "access is for logins that were offered, whatever is answered" |

Eight more cover locks, time limits, one question at a time, saves no page got,
the protocol, and that no answer has a password. The package's result:
`ok listed=0 picked=22 executed=22 passed=22 failed=0 skipped=0 refused=0`
(18 new, 4 of the first port).

## Comparison

`harness-agent-blood` gives both sides the same steps over a made-up vault each.
After every step it compares, byte for byte: the reply, what the page gets, the
question the user would see, the access as it is kept, whether anything changed,
and the whole vault with its pending saves.

| Run | Sessions | Tool calls answered | Steps while a call waited | Mismatches |
|---|---:|---:|---:|---:|
| random | 300,000 | 4,842,909 | 1,285,744 | 0 |
| the same, every other message broken somewhere | 200,000 | 1,741,392 | 600,532 | 0 |

- In them: accesses that overlap, end or are asked for again, wrong and foreign
  logins, new sites, other vaults, locks, saves that fail, changes by other
  devices, arguments of the wrong kind or size. Every wording the module refuses
  with came up at least once.
- **The comparison notices a missing rule.** Six rules taken out of Blood gave 14
  to 21 mismatches each within 4,000 sessions (it stops at 21).
- Two mistakes of the port were found this way in its first runs and fixed: a
  missing `}` in two answers.
- An earlier run of 100,000 broken sessions showed 3 alarms, "a password is in
  it". They were the harness's: a broken message had turned the agent's own words
  into a made-up password. Both sides had answered the same. I changed that
  password and ran everything again; the table is that run.

**One difference in kind.** The core gives the app each step, reading and saving
too, so another call can come between any two. Blood asks for these at once and
waits only for the user, a new password and its pending save. Calls were
interleaved at those places, not between a read and a save.

## Passwords

- **In answers: none.** Every reply, every question to the user and every kept
  access was searched for every password of its session, plain and as JSON: 0.
- **In memory: none left** once a call, a lock or an access ends. `wipe/wipe.c`
  scans all writable memory and the stack after each of 21 steps, and finds the
  passwords while Blood is to hold them.
- **What Blood does not wipe:** ids, sites and usernames kept as `str`. A password
  saved as a username is therefore not wiped. Blood has no promise about copies
  in registers or on the stack; the scan found none.
- A finished rotation keeps its passwords until the access ends or the vault
  locks, as in the core.

## Behind the seam

`seam/helpers_agent_desk.h`. The core still does: every random number, new
passwords, one-time codes and reading their keys, the vault and its format, and
the rules for sites, login pages, health, labels and notes. No cryptography was
written.

## Size and speed

| | Blood | Rust |
|---|---:|---:|
| lines, tool texts included | 2,413 | 3,318 |
| lines of code, without comments and tool texts | 1,859 | 2,355 |
| `initialize`, first in a new process | 5.5 µs | 13.1 µs |
| `tools/list` | 5.9 µs | 67.2 µs |
| `vulti_list_logins`, 1 login | 6.3 µs | 7.8 µs |
| the same, 300 logins | 1,822 µs | 1,564 µs |
| `vulti_note`, 300 logins | 125 µs | 45 µs |
| whole program, one call | 3.1 ms, 1.34 MiB | 2.9 ms, 1.27 MiB |
| peak memory, listing 300 logins | 4.6 MiB | 3.5 MiB |

- Medians of 9 with **other work running (load 8 to 9)**: good for comparing only.
- Both programs contain the Rust core, so whole-program figures say little about
  Blood. Blood is slower with many logins: the vault crosses the seam as bytes at
  every call.
- Blood's lines leave out what it shares with the 13 tools: `sjson` (597, the
  JSON reader) and `held` (258). Rust's include its reader. So the Blood is not
  clearly shorter.
- A program with only the Blood part, both agents in the library, is 433,224 B.

## Found in Vulti

**A change can be lost when two calls run at once.** Every edit reads the vault
and then saves the whole entry. If two calls both read before either saves, the
second save undoes the first, which has already been answered as done.

- Reproduce: `target/m-agentblood/release/lost`
  (`harness-agent-blood/src/bin/lost.rs`). It prints
  `label "" (set, and answered as set), notes "a note"`.
- Seen in the core, driven by hand. From reading, not run: the desktop app has
  one thread for each agent connection and no lock around a call, and the Mac's
  actor lets another call in at each `await`. So it takes two agents connected at
  once.
- It loses an edit. I found no way for it to give a password away.

Small: in `struct Rotation`, the comment for `kept_for_review` stands above
`unreported`.

## Blood problems

None stopped the work.

1. `let x = if b { f() } else { .None }` is refused ("`.None` has no expected
   type"), though the first branch gives the type. Write the type.
2. A `catch` arm must say `E.A`, where a `match` arm may say `.A`.
3. What an `Option` holds cannot be changed in place: no `mut` in a pattern. The
   access is a flag and a struct for this.

Each in a few lines:

```blood
fn one(n: u64) -> Option<u64> { .Some(n) }
pub fn f(b: bool) -> u64 { let x = if b { one(1) } else { .None }; x ?? 0 }

enum E { A, B }
fn g(n: u64) -> u64 fails { E } { if n > 1 { fail E.A } else { n } }
pub fn h(n: u64) -> u64 { try { g(n)? } catch { .A | .B => 0 } }

struct G { n: u64 }
pub fn k(mut g: Option<G>) { if mut g is .Some(x) { x.n = 1 } }
```

`blood lint` has 11 remarks on the package and no error.

## What blocks shipping

- **Platforms.** The desktop app needs Windows, Linux and macOS x64. Blood builds
  no Windows and no macOS x64 program here. This layer was built and run on macOS
  arm64 only.
- **No seam for an app.** `vb_desk_run` is for the harness. An app needs one
  export for each function of `agent.desk`, and a host over the real core.
- **No gain yet.** The rules are in the Rust core already, once for all platforms.

Not run: the real apps, extension, vault or an AI agent; Linux; two calls at once
from two threads (`Desk` is for one).

## Run it

```sh
harness-agent-blood/build.sh OUT                    # builds; OUT/wipe is the memory scan
target/m-agentblood/release/diff 300000 4 301       # WILD=1 for broken messages
harness-agent-blood/mutants.py OUT
target/m-agentblood/release/bench
```
