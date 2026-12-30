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

## Not measured yet (this file grows)

`slow.sh` (running), the lists of broken copies, `cargo test` from a clean checkout, the core's differential and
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

1. Workspaces filled in place: the folder is assembled beside and only files whose bytes differ are replaced, so
   the compiler's own cache answers. Same program bytes before and after.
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
