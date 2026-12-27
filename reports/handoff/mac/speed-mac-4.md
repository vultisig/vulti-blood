# The first reconcile, and the core's memory on the Mac (queue entries 64 and 72(b, c))

2026-12-27, 16:02 to 17:08 +04, Apple M5 Max, macOS 26.6. Library from main `782f032a`, fork compiler 0.0.23 (`#a6b7e1c4`): 331 functions, 9,164,520 bytes, sha256 `d9fdd7394f0134de...`. "Both patches": the same with `give-back.patch` and `trim-opened.patch`, sha256 `4a507af2302fd912...`. Rust at `3f6bfc16`.
Every library and every program went into a new folder. Load 2.0 to 3.3; the Mac was not touched before or during the timed runs. Main has since moved to `e1ff7a76`, which changes `mac/blood-ffi`; that was not measured.

## Outcome

- **The first reconcile at 10,000 logins, unlock included: 0.16 s. It was 1.91 s this morning; the Rust takes 3.85 s.** That is 0.04 of the Rust's time.
- **In the app the list holds all 10,000 logins 0.32 s after the other device's answer** (Swift app 5.1 s; `baseline-mac.md`).
- **In memory the Blood core loses to the Rust on the Mac at 10,000 logins:** at rest 139 MB against 122, after a save's reconcile 214 against 179, locked 212 against 179.
- **The two patches do not mend that here:** at rest nothing, after a reconcile and locked 10 MB less. Their price is small: a lock 1.19 ms instead of 1.04, no reconcile or save slower.
- **Why: macOS's allocator keeps large freed blocks, and `malloc_zone_pressure_relief`, which `give-back.patch` calls, does not make it let go.** Called after every step, it changed no figure by more than 2 MB, on either side.
- **No figure of `speed-mac`, `-2` or `-3` came from a stale program.**

## Entry 64: were earlier figures in doubt?

No. Each of the three reports built its libraries once, each into its own new folder with its own Cargo folder. The program's file is always newer than the library it links:

| Report | Library built | Program linked |
|---|---|---|
| `speed-mac` main / patched / clang | 05:27:44 / 05:27:52 / 05:31:55 | 05:29:13 / 05:30:04 / 05:37:15 |
| `speed-mac-2` | 09:15:37 | 09:16:26 |
| `speed-mac-3` | 10:26:43 | 10:27:48 |

## Times at 10,000 logins

ms, median of three runs of `speed "10000 logins"` for each library, in turns. All 31 rows: `med-main.txt`, `med-both.txt`.

| Call | Rust | Blood, main | Blood / Rust | with both patches | / Rust | `speed-mac-3` |
|---|--:|--:|--:|--:|--:|--:|
| **unlock and the first reconcile** | 3,853 | **164** | **0.04** | 160 | 0.04 | 0.50 |
| reconcile again, nothing new | 118 | 45.3 | 0.38 | 41.8 | 0.36 | 0.36 |
| reconcile with one login changed | 121 | 48.4 | 0.40 | 47.9 | 0.40 | 0.38 |
| one save, all of the core's part | 287 | 99.5 | 0.35 | 98.7 | 0.34 | 0.33 |
| lock: the end of the session | 1.61 | 1.04 | 0.65 | 1.19 | 0.76 | 0.57 |

- 28 of 31 rows are at or under 1.00. **Over 1.05: `entryIndex` of a save's new list 1.16 (0.97 in `speed-mac-3`) and `EntryIndex.init` 1.07 (was 1.02).** `VaultLog.fingerprint` is 1.03. With both patches the first is 0.98 again; why was not looked into.
- The core's part of a save is 0.1 s of the 0.83 s that the app needs for one.

## Memory at 10,000 logins

MB of footprint more than the process had with the slot's bytes read; a process for each side, median of three runs (they agree within 2.5 MB). `speed memory` reads Linux's `/proc`, so its reading was replaced by macOS's in a scratch copy (`mem-mac.diff`).

| | Rust | Blood, main | Blood, both patches | Linux: Rust / main / both |
|---|--:|--:|--:|--:|
| the log read | 64 | 45 | 45 | 31 / 36 / 36 |
| the most within the first reconcile | 194 | 212 | 200 | |
| **at rest: the list and its index** | **122** | **139** | **140** | 119 / 151 / 114 |
| **after a reconcile again** | **179** | **214** | **204** | 152 / 185 / 129 |
| the most within it | 179 | 215 | 205 | 152 / 208 / 191 |
| **locked** | **179** | **212** | **201** | 152 / 128 / 91 |
| locked, 75 s later (one run) | 179 | 212 | 202 | |
| the log and the vault ended too | 35 | 44 | 44 | 152 / 128 / 91 |

At 1,000 logins: at rest Rust 24, Blood 29, both patches 27; after a reconcile again 30, 33, 33. Locking gives nothing back on either side.

**What is in use, and what is only kept.** One run each:

| | Rust | Blood, main | Blood, both patches |
|---|--:|--:|--:|
| in use at rest (all zones, less the start) | 56 | 80 | 88 |
| in use when locked | 34 | 59 | 59 |
| footprint with `MallocLargeCache=0`: at rest | 63 | 84 | 84 |
| the same after a reconcile again | 79 | 84 | 85 |
| the same, locked | 43 | 64 | 64 |

- So 55 MB at rest and nearly 150 MB when locked are blocks that nobody uses.
- **Blood also has more in use than the Rust: 80 MB against 56 at rest.** The cache does not explain that part; it was not looked into.
- With the cache off a core save takes 115 ms instead of 99.5 and a reconcile again 50.5 instead of 45.3 (one run). The Rust's save goes from 287 to 298.

## What follows

- `give-back.patch` has no case on the Mac: its call frees nothing here. The two patches were only measured together, but the 10 MB fit `trim-opened.patch`, which copies less.
- What would help is not freeing and taking large blocks at every reconcile (buffers kept and used again), or a way for the app to run without that cache. Neither was tried.

## Not run

The table at 1,000 logins and the rows without a vault; a `--clang` library; the patches one by one; the patched core inside the app; the patches' answers against the Rust's. Nothing here needs the owner.

`speed-mac-4/`: the tables of all runs, `memory.txt`, `memory-zones.txt`, scripts, build logs. SCRATCH, DEV and HOME stand for local paths.
