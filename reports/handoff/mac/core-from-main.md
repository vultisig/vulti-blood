# Vulti Blood on the core of main: built, signed and checked, not launched

2026-12-27, Apple M5 Max, macOS 26.6, Xcode 27.2. Core, tailcat and iroh shim from vulti-blood `811afd74`, fork compiler `0.0.23 (#a6b7e1c4)`. App branch `vulti-wip/first-mac-build-13` at `3bee780f` (local, not pushed). Test vaults and made-up passwords only.

- **The signed app is built and has not been launched.** Pre-launch check: 5 programs and 87 other files, **0 hits**. The same check on a build of the real app's sources finds 38.
- **`build.sh` and `drop-in.sh --keep-iroh` both worked unmended**, on their first run on a Mac.
- **The new core leaves no copy of a short password after a lock** that could be told as its own. The core before it left 5 to 144, the Rust core 104 to 1,083.
- **The app itself still leaves about 800 to 3,200 copies**, in its own Swift values, with every core. The core cannot mend that.
- **The quick store's rebuild is 8% faster**: 984 ms, was 1,066. Rust takes 843. Nothing else in the timing table changed clearly.
- **17 of the 28 untried iroh rows pass**, with 0 failed steps and 0 traps. That took 6 starts and 6 dials, the whole budget.
- **Two faults found:** a member who is removed can be left with an empty window (app), and one memory search on main gives a false alarm on a Mac (its test text).

## The signed app

`MAC3/e13/dd/Build/Products/Release/Vulti Blood.app`, where `MAC3` is this session's `scratchpad/mac3`. **That is a temporary folder: a clean-up or restart can remove it.**

| | |
|---|---|
| Build | exit 0, 134 s, no error |
| Signature | valid (`--deep --strict`), team `243DQ8379V` on all 5 programs, hardened runtime |
| Profile | the existing one, to 2027-12-26. Nothing was registered with Apple |
| Main executable, sha256 | `8001ada7e29f1334...` |
| Core | 329 functions, 8,985,464 bytes, sha256 `74c31167fad5dfef...` |
| Tailcat | 26 functions, 3,668,280 bytes, sha256 `ee9fa5190075565e...` |
| iroh | 20 functions, 121,891,600 bytes, the same file as in `iroh-back.md` |
| Names defined in more than one of the three | none, of 37,241 / 334 / 68 |

- It shares its bundle id with yesterday's signed app, which was running all night and was left alone. **Quit that one first.**
- I took the new build out of Launch Services. AutoFill may need `pluginkit -a` before it shows.
- `drop-in.sh` ends with "DO NOT LAUNCH" and 27 lines. They are iPhone and Watch ids, iOS constants and the browser folder table; none of them is in the Mac programs.

## Memory after a lock

A 12-character made-up password, as password and note of 150 logins. The probe searches all readable memory of its own process, 1,441 to 1,783 MB, without the system's shared library cache. It looks for UTF-8 and UTF-16. iroh and the network were off. Two rounds; both figures are given.

Copies 11 s after the lock:

| Case | | New core | Core before | Rust core |
|---|---|---:|---:|---:|
| Logins added, then locked | not the app's | **0 / 0** | 47 / 34 | 304 / 104 |
| | the app's Swift values | 1,389 / 1,688 | 787 / 902 | 865 / 1,338 |
| Fresh start, unlock, lock | not the app's | **0 / 0** | 5 / 14 | 343 / 418 |
| | the app's Swift values | 1,171 / 1,017 | 1,331 / 1,036 | 832 / 843 |
| Typed, saved, opened, searched, locked | not the app's | **9 / 9** | 144 / 104 | 1,083 / 902 |
| | the app's Swift values | 3,174 / 3,138 | 3,066 / 2,906 | 2,668 / 2,736 |

- **Whose a copy is, is read from the bytes round it.** Swift keeps a text of up to 15 bytes in the value, with its length in the last byte. That is a rule of thumb, not proof.
- **The 9 copies** are in ordinary allocated blocks and do not look like the core's. The core before had 9 or more of the same kind. Whose they are was not found. Three more copies are UTF-16, with every core.
- **300 copies are in the core's memory 1 s after a lock** in one of the two fresh-start rounds, and gone at 11 s. The rebuild of the quick store was probably still running.
- **Waiting does not clear the app's copies:** 799 to 1,245 are left after 41 s. About half or more are in freed memory.
- Control: 0 copies before the logins are added and before an unlock; 1,625 to 5,092 while open.

**The library's own searches** (`mac/blood-ffi/residue.sh`, 14 programs, both back ends): 26 of 28 pass, among them `residue_short`, the one for short passwords. **The script ends with exit 1**, because `residue_sharing` fails on both.

- It fails before its first call to the library. Its pattern `secret,end` is `ghijklmnopqrstuv`, a piece of the alphabet, and that text was already in the process 11 times, most likely in macOS's own tables.
- With another made-up text in a scratch copy, both back ends pass all 33 looks. Diff for main: `core-from-main/logs/residue-sharing-pattern.diff`, one line.

## Timing

Milliseconds, medians of five, the three builds in turn, 1-minute load 2.1 to 3.8. "Before" is attempt 4's build with the earlier core, run again tonight.

| | **New core** | Before, tonight | Rust, tonight | Attempt 4: Blood / Rust | Attempt 3: Blood / Rust |
|---|---:|---:|---:|---:|---:|
| Unlock, 1,000 | **437** | 439 | 747 | 446 / 746 | 433 / 745 |
| Lock, 1,000 | **444** | 534 | 395 | 901 / 433 | 405 / 190 |
| Unlock, 10,000 | **2,365** | 2,453 | 5,340 | 2,461 / 5,339 | 2,483 / 5,378 |
| Open one letter, 10,000 | **893** | 990 | 704 | 983 / 709 | 1,039 / 695 |
| Quick store rebuild, 10,000 | **984** | 1,066 | 843 | 1,064 / 843 | not measured |

- **Only the rebuild is a clear gain:** 982 to 1,004 against 1,062 to 1,076. It is still 17% slower than Rust.
- **Lock and one letter overlap** with the core before: 199 to 635 against 210 to 692, and 612 to 999 against 923 to 1,011.
- The new build has iroh linked in and never started; attempt 4's has none.

## Sizes

Bytes, arm64, unsigned as in the earlier tables.

| | Attempt 4, no iroh | With iroh, core before | **Now** |
|---|---:|---:|---:|
| App, `strip -x` | 29,126,853 | 40,910,629 | **40,993,622** |
| Main executable, `strip -x` | 17,229,000 | 29,012,776 | **29,112,184** |
| App, `strip` | | 37,383,605 | **37,466,598** |
| Main executable, `strip` | | 25,787,976 | **25,887,384** |
| Core part | 4,402,452 | 4,403,419 | **4,407,458** |
| Tailcat part | 1,662,677 | 1,599,452 | **1,692,150** |
| iroh part, with Rust std | 0 | 6,969,211 | **6,969,211** |

The signed app is 57,693,193 bytes as built, 40,962,169 with `strip -x` and 37,462,505 with `strip`.

## iroh parity

Two copies on this Mac that could not find each other on the local network, tailcat off, iroh's public relays. Each script was first rehearsed with iroh off, over Blood's tailcat and a relay on this Mac.

| Run | Starts | Dials | Connected after | Rows that pass |
|---|---:|---:|---|---|
| 1. New vault | 2 | 1 | 1.7 s | 5, 8 two-device vault made and joined; 130 key picture |
| 2. Two-device vault | 2 | 3 | 3.4 s, 1.0 s | 19 camera opens by itself; 80, 81 split code; 159 rename; 167 a 10 MB file; 169 Inbox; 181 SSH: once, declined, 15 minutes |
| 3. Sharing | 2 | 2 | 1.8 s | 82 code from the owner; 145 to 148 share; 151 remove; 152 member's edit |
| **Total** | **6** | **6** | | **17 rows** |

- The probe counts each dial and lets none out past its limit. It held back 2 more in run 2. The pair script then refused a seventh start.
- Where the app says how it is connected, it says direct. So this is no test of relay-only.
- **Not tried, 11 rows:** 6, 21, 102, 136, 140, 155, 157, 158, 168, 189, 206. The budget was spent. Several also need a third device, a browser or a bot.

## Faults found

| What | Where | Mend |
|---|---|---|
| Short passwords stay in memory after a lock, in the app's own list of logins | app, Swift, every core | Not simple: Swift does not wipe such values. **Needs a decision** |
| A device with no vault of its own is removed while a shared login is open on it: **its window goes empty**, with no message and no button | app, home screen | When nothing can be looked up any more, end the "Get is in use" state, which hides the other buttons. Read from the code, not tried |
| `residue_sharing` gives a false alarm on a Mac | main, `residue_sharing.py` | the one-line diff above |

The empty window came in the rehearsals and again over iroh. The code is the shared Swift, so the released app probably has it too; that was not checked.

## Not run

- The signed app: it was not launched, so nothing here is about its Secure Enclave keys, keychain or AutoFill.
- The full differential against the Rust core on arm64, and the bench of the engines alone.
- Passwords of 16 characters or more in the app's memory search. Swift keeps those another way.
- Tailcat through its public relays (entry 15): 0 runs.

## Left on this Mac

- Removed: the probe builds' settings files, caches, saved window states, test vaults and Launch Services entries. None could not be removed. No program of mine is running.
- Found from attempts 4 and 5, not mine and left: caches and saved window states of `com.vulti.baselineprobe4*` and `baselineprobe5*`.
- Kept: the worktree `first-mac-build-13`, and the builds in `MAC3/e13`.
- Raw output, scripts and the probe's sources: `core-from-main/`. `MAC3`, `HOME` and `TMPDIR` stand for real paths there.
