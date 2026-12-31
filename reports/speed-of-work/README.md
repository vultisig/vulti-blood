# Speed of the work: from a change to a verdict

Begun 2026-12-30, 10:16 UTC. Owner: "speed up CI and builds and tests etc, should be as fast as possible".
This file is the measurement; mends follow, largest first, each with the same verdicts before and after
(on main and on the gate's broken copies). Nothing here weakens a check.

**Machine:** one cloud container, Linux x86-64, 4 cores, 15 GB, idle but for the run measured; each row ran alone.
**Sources:** main at `616dfbf1`. **Compiler:** vultisig/blood `vulti/all-0.0.25` `f81cf33e`, built here by
`reports/fork/fork-0.0.25/setup.sh` (SHA-256 `90155066…fd68`, as recorded), toolkit pin `f29d7ce1` with its own std
store. The gate's own lists of broken copies and AutoFill's library still ask for 0.0.23: not timed yet.
Wall and CPU (user + system, children included) are from one run each; peak is the largest resident process.

## The gate's fast part (`push.sh`), part by part

| Part | Wall s | CPU s | Peak MB | Verdict |
|---|--:|--:|--:|---|
| `names.py`, `disks.py`, `symbols.py` | 0.4 | 0.4 | 22 | ok |
| `workspace.sh`, Linux | 9 | 9 | 75 | made |
| `workspace.sh`, Mac | 8 | 8 | 75 | made |
| `blood build app.main`, nothing cached | 275 | 956 | 2,817 | built |
| the same, **workspace remade at the same path, same bytes** (what `push.sh` does each try) | 220 | 660 | 2,808 | built, same bytes |
| the same files at another path | 200 | 638 | 2,907 | built, same bytes |
| the same, nothing touched | 19 | 38 | 1,578 | built |
| the same, one line changed in `app/state.blood` | 29 | 56 | 2,552 | built |
| `blood test app --skip-tag slow`, first time after the build | 782 | 2,789 | 7,256 | 771 of 771 |
| the same again, nothing touched | 329 | 1,076 | 5,586 | 771 of 771 |
| Mac part: `blood build --target macos-arm64 --emit ir` | 307 | 937 | 2,887 | built |
| `devices.sh` and `onlooker.py one` | 115 | 233 | 377 | 185 and 174 lines, 0 tell |
| `next.sh`, compiler there, its std built on the way | 539 | 976 | 1,907 | 0 refused |
| `next.sh` again | 361 | 652 | 1,757 | 0 refused |
| AutoFill's library (`fill/test.sh`) | | | | not run: asks for 0.0.23 |

One push with everything there and nothing cached by content: about 5,300 CPU-seconds, so **22 minutes at best on
4 cores** if nothing waited; one after another the parts take 30. A second try (main moved) pays most of it again.

## Once per machine

| | Wall s | CPU s | Peak MB |
|---|--:|--:|--:|
| Compiler 0.0.25 from the 0.0.23 seed, and its std store | 395 | 975 | 8,026 |
| The toolkit's std store | 109 | 291 | 1,408 |
| `next.sh`'s own std store (the difference of its two rows) | 178 | 324 | |

Disk: 4.3 GB for the compiler's folder, 0.9 GB of cache after two workspaces of the app.

## The slow part (`slow.sh`), fork 0.0.25, the same machine

Whole: **3,195 s wall for 3,934 CPU-s** (53 minutes at 1.2 cores of 4), all green: 14 of 14 slow tests, onlooker 0 of 7,585, walks 489 and 0,
`steps.py` 0. The release test program and its 14 tests: 24 minutes. The release build with symbols: about 29 minutes at 103 % of one core.
`BLOOD_JOBS=1`, which is there to run the tests one after another, holds the compiler to one core as well. Session A's own figure on 0.0.23: 26 minutes.

## Why the same bytes are compiled again, and the way round

Bisected on the app (0.0.25, `blood build app.main`, wall s / CPU s; the bisect ran with 2 jobs beside `slow.sh`):

| What was done to a built workspace | | |
|---|--:|--:|
| nothing | 19 | 38 |
| every source touched; `app/` copied anew; `pkg/`, `ports/`, `shell/`, `blood/` each removed, copied back and touched; `workspace.blood` anew; the program removed | 21 to 27 | 35 to 42 |
| **the root folder new, the old contents moved in** (`mv ws ws.x; mkdir ws; mv ws.x/* ws/`) | 352 | 672 |
| removed and made again by `workspace.sh` | 364 | 674 |

The fork session found it in upstream's source (0.0.23 to 0.0.27, `compiler/drive_core/paths.blood`, `WorkspaceOrigin`): a workspace's store
keeps the file id and birth time of its root folder and is made anew when they differ; only the object cache survives. Upstream's documented
way round is `BLOOD_DB`, a store outside the workspace:

| With `BLOOD_DB` kept (all cores, alone) | Wall s | CPU s | Program |
|---|--:|--:|---|
| first build, store empty, objects cached | 220 | 675 | |
| root folder new, same path | 19.5 | 39 | same bytes |
| the same files at another path | 19.9 | 40 | same bytes |

**A store belongs to one workspace path, and the last row above proves nothing: its files were the same.** Found by the planted faults
before anything was pushed. On 0.0.23, a store that was made at one path and is given to a workspace at another makes the compiler print one
warning ("BLOOD_DB ... belongs to workspace ...") and then build the first path's sources: 5 s, exit 0, the old program byte for byte though a
line of the source had changed, and 787 of 787 tests green where an empty cache gives 786. A changed toolkit pin was missed the same way.
With the store at its own path and the root made anew each time (0.0.23, tried alone), each equals an empty cache byte for byte: a changed
source, a changed toolkit pin, back to unchanged; a deleted source file refuses to build. So: the gate's workspaces go on being made anew,
each path has a store of its own with the path in its name, and no row here counts as proof unless its inputs differed.

## One push on the gate's own compiler (0.0.23, SHA-256 `94a976ef…d654`), main at `658cd59e`

`push.sh` whole, its fetch and push taken out, nothing else on the machine:

| | Wall s | CPU s | Fast tests |
|---|--:|--:|---|
| before, cache empty | 1,018 | 3,844 | 787 of 787 |
| before, the same sources again | 740 | 2,826 | 786 of 787 |
| after (first design of the stores), stores empty | 774 | 2,968 | 786 of 787 |
| after, the same sources again | 413 | 1,530 | 786 of 787 |

The one red test is main's own, in the unchanged script too: "a save that hangs at any of its files, and Lock over it" takes 27.4 s of
its 30 s limit when it passes and runs out of time when four other compiles run beside the tests. Session A splits it into three.
The two "after" rows above are of the first design, whose stores a workspace at another path could meet.

**The mend as it is on `vulti-wip/speed-of-work` (`4fd118a3`)**: a store for each workspace path (`blood/ui_app/db.sh`), and in `push.sh` the
Mac's part, AutoFill's library, the next compiler and the walks end before the fast tests begin:

| | Wall s | CPU s | Fast tests |
|---|--:|--:|---|
| after, stores empty (objects cached) | 847 | 2,588 | 787 of 787 |
| after, the same sources again | **447** | 1,584 | 787 of 787 |

**Warm equal to cold**, each case through `checks/ci/fast.sh` (text checks, build, 787 fast tests, two and three devices, onlooker), the workspace
made anew each time; cold is no store and an empty cache:

| Planted | Warm | Cold |
|---|---|---|
| nothing, twice | green, program `9f22612a…` | the same |
| a changed source (`state.blood`: DELETE in any case) | red on "settings: Delete vault only when DELETE is typed", `dc8e1c87…` | the same test, the same bytes |
| a changed toolkit pin (the commit before) | 777 passed, 10 refused, exit 1, `47aa7f08…` | the same |
| a deleted test file (3 tests) | 784 listed; its tests by name: refused | refused |
| a deleted source file | the build refuses | the build refuses |

The two deletions were run at `blood` itself: through `fast.sh` a text check stops both in half a second. Not shown: `slow.sh` whole after its
change (its release build no longer runs on one core; its test program still compiles on one); the Mac's IR takes no store (its folder stays
empty), so that part costs what it did; nothing ran on a Mac. Stores: the app's is 3 GB after two runs and 4.3 GB after seven; over 8 GB one
begins again, and one that nothing used for 7 days goes.

## The fast tests, closer (0.0.25)

| | Wall s | CPU s | Verdict |
|---|--:|--:|---|
| root kept, test program never built there | 674 | 2,393 | 771 of 771 |
| root kept, workspace remade inside, nothing changed | 354 | 1,162 | 771 of 771 |
| the same with the compiler's phase profile | 364 | 1,200 | 771 of 771 |
| **a planted fault** (one line of `app/state.blood`: DELETE in any case), cache warm | 407 | 1,288 | 770 of 771, exit 1 |

The profile: three groups of tests; what the compiler does before they run is 17 s, 10 s and 0.4 s. The other 330 s are the 771 tests
themselves, linked and run six at a time. No verdict is reused ("test verdict cache disabled for app: native link inputs could not be proved").

## The Rust side: the root workspace from a clean checkout (30 Dec, the same machine, Blood 0.0.22 as pinned)

Each alone, clean `target/`. Before: main. After: branch `vulti-wip/speed-of-work` at `86f3eab3` (not on main yet).

| | before | after |
|---|---|---|
| `scripts/build-blood.sh`, no arguments | stops at `actlog`: undefined `va_host_psl_domain` | 62 s, 22 libraries, the crypto seam first |
| `cargo test --no-run` | 506 s wall, 1,945 CPU-s | 373 s, 1,443 CPU-s |
| `target/` | 24 GB | 9.4 GB compiled, 9.7 GB after the tests |
| `cargo test --no-fail-fast` | stopped by hand, unfinished, at 3 h 56 min | 51 min (3,045 s, 6,401 CPU-s) |
| tests | 306 reached: 267 ok, 22 ignored, 17 failed | 370: 346 ok, 23 ignored, 1 failed |

- The change: `build-blood.sh` with no arguments builds the 22 modules the root's tests load, not every package
  under `blood/`; `opt-level = 3` for `vb-picture`, `vb-picture_gallery`, `vb-picture_key`; `debug = "line-tables-only"`.
  No test is changed; overflow checks and debug assertions stay on.
- Why it was slow: the picture harnesses compile Vulti's reference into their own crate, where "dependencies at
  opt-level 3" does not reach. Three test programs ran 1,912 s, 1,375 s and 1,105 s; a fourth
  (`picture_key`'s `tests/vectors.rs`) was at 2 h 27 min when the run was stopped.
- Why 24 GB: about 180 test programs of about 200 MB each; every one links `vulti-core` whole, with full debug info.
- The same results: of the 306 tests the run before reached, 267 ok and 22 ignored are the same after, 1 fails the
  same (`vb-picture_gallery` `the_copy_is_the_pinned_source`: "no Vulti clone beside this repository"), and 16
  that failed with "Blood library not built" pass. None went from ok to anything else. 64 tests were never reached before.
- A failing test's backtrace with line tables only still names function, file and line.
- Whose the `actlog` link is: nobody's fault. `actlog`, `quick`, `sites`, `sync` and `vault` call a function of
  their own harness (`va_`, `vq_`, `vs_`, `vy_`, `vv_host_psl_domain`), all outside the root workspace, and cannot
  be linked alone; each has its harness's own `build-blood.sh`.
- Still slow after: `picture_key` `tests/vectors.rs` 1,748 s (57% of the run), its `differential` 271 s,
  `sjson` fuzz 187 s, `picture_key` `seam` 176 s, `picture_gallery` vectors 117 s.
- Not run: the 25 harnesses outside the root; a Mac; a planted fault (nothing is remembered between runs here).

### The one command, `scripts/check.sh` (branch at `779ab28b`, not on main yet)

Against the bar "green from a clean checkout, under 30 minutes and 8 GB on 4 cores". Clean `target/`, no Vulti clone.

| | `86f3eab3` | `779ab28b` |
|---|---|---|
| compile (`--no-run`; with the clone and the Blood libraries in the second column) | 62 + 373 s | 376 s |
| tests | 3,045 s | 1,576 s |
| verdict | 346 ok, 23 ignored, 1 failed | 347 ok, 24 ignored, 0 failed |
| `target/` | 9.7 GB | 4.8 GB |

- Green: yes. Size: yes. Time: about 32 minutes, two over the bar.
- The clone of Vulti (public, not checked out): 4 s, 150 MB. Without it one reference test failed and two
  (`vb-picture`, `vb-picture_key`) passed having checked nothing ("is not there: skipped").
- No debug info for dependencies; line tables for the workspace's own crates.
- `picture_key` `tests/vectors.rs`, timed case by case: of 1,062 lines, the ten of `hide` and `embed_checked`
  are 87% of its 29 minutes (reference 771 s, Blood 780 s over all lines); `--release` takes as long (1,670 s
  against 1,748 s). Those ten are now a test of their own, ignored in a plain `cargo test`, 1,362 s alone,
  run by `scripts/check.sh --slow`. Every other line stays in the plain test (333 s with the test beside it).
- The 370 tests of the run before: 346 ok and 23 ignored the same; the one failure passes with the clone.
- Planted faults in the Blood library, the split test against them: the harness's own `mark-at-half`
  (`embed.blood`): the plain test refuses it in 262 s (embed lines differ). `hide` begun a step stronger
  (`mod.blood`): the plain vectors test passes, the slow one refuses it (`hide/Photo-900x600` differs).
  **So a fault that only `hide` shows is seen by these vectors only with `--slow`**: until something runs
  `--slow` daily, nothing does. Whether `tests/seam.rs` or `differential.rs` would also see it was not tried.
- Slowest left in the plain run: `picture_key` vectors 333 s, differential 244 s, `sjson` fuzz 205 s,
  `picture_key` seam 155 s, `picture_gallery` vectors 100 s, `merge` properties 99 s.

### The gate's compile-only parts, the core in the gate, and the harnesses outside the root (31 Dec, branch `vulti-wip/speed-of-work`)

Not on main yet; through session A's batch. 4 cores; the gate's parts on 0.0.23, the core on 0.0.22.

**Verdicts kept for the parts that only compile** (`blood/ui_app/kept.sh`). `--emit ir` and `check` take nothing from a
`BLOOD_DB` (by design, 0.0.23 to 0.0.27), so the Mac's part, Windows, Android and the iPhone were compiled at every push.
A green verdict is kept under a key of every input by content; a kept one says "NOT compiled now: as compiled at <time>";
`VB_DB=off` and the slow gate neither read nor write it.

| | compiled | kept |
|---|---|---|
| `others.sh` (Windows to IR, Android and iPhone checks) | 306 s | 38 s (three workspaces assembled and hashed) |
| the Mac's part to IR | 73 s | 4 s |
| type checks added: the Mac's (app, shell/ui_shell, shell/ui_keys, apple_glass) | 71 s | 0 |
| Windows' (app, without its tests) | 26 s | 0 |
| Android's widened (app, shell/ui_shell, shell/ui_keys) | 34 s | 0 |

- Planted in `blood/ui_app`, kept and with `VB_DB=off` the same each time: a type error red; a file deleted red; a
  comment added: compiled again, green; unchanged again: kept. The Windows toolkit pin changed was red both ways before
  `kept.sh` was reached, so it shows nothing. Not tried: a changed std store, a changed compiler.
- **A build to IR compiles only what the program reaches**: an uncalled `fn planted_fault() -> u64 { "no" }` went through
  the Windows and the Mac IR builds. And **`blood check app` passes over the packages beside the app**: the same plant in
  `shell/ui_shell`, `shell/ui_keys`, `apple_glass` gave "ok: check" in all four workspaces, and was refused with the
  package named. Android's and the iPhone's own files sit in `shell/ui_shell`.
- Red as the sources stood (merge of main `59902302`), so not widened and nothing changed: Windows' `shell/ui_shell`
  on 0.0.23, 2 definitions (`bell_tests.blood:43` `take_signal`; `ui_shell.main` needs `ui_shell.bell.Events`, no default
  layer); the iPhone's on 0.0.25, 8 (`cannot provide std.Unsafe` at `exchange.blood:72`, `iphone.blood:45`, `:60`,
  `jobs.blood:284`, `lock_on.blood:84`-`86`; `needs ui_shell.cf.Sys` at `jobs.blood:303`). The shell session mends the
  iPhone's; the gate's line names both as not checked.
- `@target` is refused on an ordinary function; a `@c_fn` marked macos, windows or linux with a type error in its
  body is refused by `blood check` on Linux. All 46 marks in the tree are macos: 16 extern services with 93 foreign
  declarations, 30 functions. Whether a marked foreign declaration matches Apple's signature nothing here can see.

**The core in the gate.** `push.sh` runs `scripts/check.sh --changed origin/main` (only the root packages the push
can reach; `scripts/changed.py` makes the map from the tree and names what is tested elsewhere), `slow.sh` runs
`scripts/check.sh --slow`. Tried under the gate's environment: `blood/totp` touched: 2 packages, green, about 6 minutes
from an empty target; totp's period 30 to 31: FAILED, exit 1; nothing changed: none run; the 0.0.23 compiler: stops.
With an empty cargo home and no clone of Vulti: green, 318 s (the script makes a mirror for cargo, for its own process).
The two reference tests that passed without a clone having checked nothing now fail unless `VB_ALLOW_SKIP=1`.
Not run here: `push.sh` and `slow.sh` whole with these lines.

**The 24 harnesses outside the root workspace** (`scripts/check-others.sh`; `harness-ct` is not a test harness).
Each: `build-blood.sh`, then `cargo test --release --locked --no-fail-fast`; one target folder, 1.2 GB. One after
another: 137 minutes, 285 passed, 0 failed, 8 ignored. The Blood cache was warm (libraries in seconds); for some
minutes other checks of mine ran beside p384 to pqid and seal3 to emergency.

| harness | library s | tests wall s | tests CPU s | passed | failed | ignored |
|---|---|---|---|---|---|---|
| shares | 5 | 1519 | 3951 | 33 | 0 | 0 |
| unlock | 4 | 997 | 2377 | 12 | 0 | 0 |
| cosign | 5 | 940 | 1727 | 5 | 0 | 0 |
| sync | 11 | 480 | 1829 | 13 | 0 | 1 |
| p384 | 6 | 462 | 922 | 16 | 0 | 0 |
| actlog | 4 | 414 | 1515 | 16 | 0 | 0 |
| frost | 5 | 349 | 774 | 12 | 0 | 0 |
| vault3 | 5 | 336 | 720 | 6 | 0 | 0 |
| mldsa | 4 | 329 | 615 | 13 | 0 | 3 |
| vault | 7 | 314 | 1098 | 16 | 0 | 1 |
| pairing | 7 | 304 | 1162 | 10 | 0 | 0 |
| sshroot | 2 | 235 | 879 | 11 | 0 | 0 |
| quick | 12 | 214 | 799 | 13 | 0 | 2 |
| seal3 | 4 | 210 | 579 | 9 | 0 | 0 |
| seal | 4 | 199 | 462 | 16 | 0 | 0 |
| emergency | 4 | 188 | 706 | 9 | 0 | 0 |
| p256 | 7 | 172 | 341 | 17 | 0 | 0 |
| pqid | 5 | 134 | 338 | 8 | 0 | 0 |
| passkey | 9 | 88 | 246 | 10 | 0 | 0 |
| keys | 14 | 68 | 133 | 22 | 0 | 0 |
| siterules | 1 | 45 | 84 | 4 | 0 | 0 |
| mlkem | 0 | 31 | 80 | 8 | 0 | 1 |
| xchacha | 0 | 30 | 83 | 6 | 0 | 0 |
| nonce-residue | 0 | 11 | 23 | 0 | 0 | 0 |

## Not measured yet (this file grows)

the whole gate on its own compiler (0.0.23, running), the lists of broken copies, `cargo test` from a clean checkout, the core's differential and
harnesses, the walks, the fuzz replay, the verification replay, each platform's build, the Windows workflow's
minutes, the compiler's suite. Recorded elsewhere, not rerun: verification replay 8 min 20 s for 45 bundles and
39 min 52 s whole (`reports/review-2026-12-30/verification.md`), walks 1 h 52 min (`reports/walks/README.md`),
Windows core 16 min (`reports/windows/core.md`).

## The ten largest wastes

Measured where a number stands; the rest from reading the scripts (counts are of lines and calls), to be measured.

1. **Blood's cache does not know the same bytes again.** A workspace made anew, at the same path or another, with
   identical files, is compiled nearly from nothing: 220 s for 19. `push.sh`, `slow.sh`, `next.sh`, every platform
   build and 34 callers of a `workspace.sh` remove the folder and make it again. The tests pay the same: 782 s
   against 329.
2. **The app is compiled five times for one push**: debug build, test program, Mac's IR, the next compiler's
   check, AutoFill's library; `slow.sh` adds a release test program and a release build with symbols. No verdict
   is kept: the same files, pushed again or looked at by `slow.sh` minutes later, are built again.
3. **The fast tests still take 329 s when nothing is compiled** (1,076 CPU-s for 771 tests; the six slowest take
   13 to 32 s each, waiting on clocks). The compiler's verdict cache is off for the app ("native link inputs
   could not be proved"), so no test's result is ever reused.
4. **One compile of the whole app for each broken copy**: 465 lines in `broken.sh`, 290 in `sharing-broken.sh`,
   each a `blood test app`, with a cache that is deleted at the end.
5. **One build of the whole core for each broken line of the differential**: up to 599 lines in
   `mac/differential`, each through `mac/blood-ffi/build.sh`, which removes its sources first.
6. **The Rust side has no shared build**: 11 `vulti-core` packages in the root lock, 25 harnesses with a workspace,
   a lock and a target folder of their own (about 162 crates each), `lto = true`; 40 or more target folders in a
   whole run. This is the clean-checkout `cargo test` that ran past 90 minutes.
7. **The compiler and its std are built once per consumer**: the gate, `next.sh`, the Windows tools (`get.sh`,
   for each of two jobs), release, each from the seed (395 s, 8 GB) and with a std store of its own (109 to 178 s).
8. **The same core built again by each check**: watch, wear, fuzz, Windows, crash, each into a private folder;
   both back ends everywhere with separate caches.
9. **The verification replay builds its checker on every run** in a new folder and starts one process per bundle,
   one after another; the whole run builds the prover nine times.
10. **Nothing runs by itself on a push.** A red main is seen when somebody runs the gate. The Windows workflow
    keys its cache by `get.sh` alone and builds the tools in both jobs when it misses. Beside that: four heavy
    compiles side by side on 4 cores, each sized for 3 or 4 (peaks 7.3 + 2.9 + 2.8 + 1.9 GB of 15).

## Order of mends

1. A store of our own (`BLOOD_DB`) for each of the gate's workspaces, which are still made anew; `slow.sh`'s
   compiles on every core. Same program bytes with and without; a planted fault caught with the store warm.
2. A verdict kept by content in the machine's scratch (compiler's hash, std store, every file of the workspace):
   `slow.sh` after `push.sh`, a second try, and the Mac's part are not built twice for the same files.
3. One store of compilers and std stores for each pin, keyed by pin and source hash, shared by the gate,
   `next.sh`, the Windows tools and release (whose bytes must stay the same with it on and off).
4. Jobs sized to the cores and the memory; the cheap parts first so that a failure shows early.
5. Broken copies edited in one kept workspace, so that each costs a part and not the whole.
6. One target folder and shared builds for the Rust side; the Rust's answers kept by seed where the pin is fixed.
7. A map from paths to gate parts, the whole gate before any push it cannot prove narrow, whole runs nightly.
8. A Linux job that runs the fast gate on every push to main and `vulti-wip/*`; Windows caches by pins.
9. The verification replay: the checker kept, bundles side by side.
10. For the Mac agents, the same as text; the compiler's slow places, with numbers, to the fork session.
