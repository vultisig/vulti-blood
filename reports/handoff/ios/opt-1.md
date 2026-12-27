# Size and start-up hill-climb of the iOS simulator app, 1 (DRAFT)

2026-12-27, on the Mac, headless (`simctl` only; Simulator.app and Xcode never opened). Compiler `blood 0.0.23`, Xcode 27.2 iphonesimulator SDK, `ld-27106.1`, runtime iOS 27.2. A simulator of my own, "BloodIOS-opt" (iPhone 17), UDID `6C4D9481-95BB-478B-A3B5-1ACC44CABD60`, shut down, not deleted. Bundle id `org.vulti.blood.opt`. Nothing committed or pushed. Built in `/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt/` (a copy of `ios-red`; that folder was not changed).

## Answer

| | Step 0 | Final (step 12) | Change |
|---|---:|---:|---:|
| Binary as linked | 17,729,096 | 9,293,384 | -47.6% |
| Binary shipped (stripped, ad-hoc signed) | 17,644,176 | 9,255,328 | -47.5% |
| `.app`, sum of files | 17,647,118 | 9,258,270 | -47.5% |
| `zip -9` of the `.app` | 8,212,704 | 5,011,275 | -39.0% |
| Cold launch, process made → first frame drawn by the GPU (median) | 293 to 305 ms | 283 to 291 ms | -8 to -22 ms |
| First launch after a fresh install (same end point) | 934 ms | 827 ms | -107 ms |

- **Size: five build changes take the app from 17.6 MB to 9.3 MB**, none of which changes the optimisation level of the core. In order of gain: `-Wl,-dead_strip` (-4.0 MB), `-Wl,-x` (-3.05 MB), `--strip-blame` (-1.12 MB), `-Wl,-deduplicate` (-192 KB), `-Wl,-no_function_starts` (-38 KB).
- **Start-up was already near the simulator's floor and moved little.** An empty UIKit app with nothing of ours takes 231 ms to put its window up; ours takes about 60 ms more to its first frame. Two small host patches take 8 to 22 ms off that.
- **None of the size changes made a launch slower or faster**; binary size does not show in launch time here.
- **The first screen is byte-identical** (`cmp` of the screenshot, clock fixed at 9:41) at every kept step, on a cached launch and on a fresh install.
- **The largest remaining gain is not adopted: `--opt s` gives 7.77 MB and `--opt z` 6.44 MB**, but both recompile the crypto ports. See Risks.
- **`--strip-blame` changes generated code too, not only a table** (`__text` -141 KB): the trap call sites, crypto ports included, no longer load a blame record. It is not an optimisation-level change, but the coordinator should know before adopting it.

## How it was measured

- **Sizes**: `stat` of the linked binary; of a copy after `strip -x`; of the binary inside the signed `.app`; sum of the `.app`'s files; `zip -9 -r` of the `.app`.
- **Cold launch**: app terminated, 1.5 s rest, `simctl launch`. The time is from the kernel making the process (`kp_proc.p_starttime`) to the first frame's command buffer completing on the GPU. The marks are the toolkit's own `START_STEP` lines (`BLOOD_UI_START=1`), turned on for iOS in my scratch copy, plus one mark in the completion handler and five in the host (`opt-1/patches/measurement-only-marks.patch`, not for a shipped build).
- **Every measured binary carries those marks**, step 0 included (they add 2,288 bytes to step 0).
- **Interleaving**: variants were run in turn in blocks (install, one discarded launch, 5 launches), 2 or 3 rounds each, so 10 or 15 launches per variant per run.
- **Noise**: the Mac's load average was between 6 and 55. In a quiet run the spread of one variant is about ±8 ms; in a loaded block medians rise by 20 to 110 ms. I compare only inside one interleaved run, and give min and max. A difference under about 8 ms is not a finding.
- **Fresh install**: `simctl uninstall`, install, launch. This empties the app's container, and with it Metal's cache of compiled shaders.
- **Not measured**: anything after the first frame. `simctl` cannot tap, so scrolling, typing and frame times are unknown for every variant.

## Where the launch time goes (final host probes, quiet run, n=12, median)

| Stage | ms |
|---|---:|
| Process made → `main` entered (dyld, runtime) | 201 |
| `main` → scene connecting (UIKit) | 31 |
| Stand-in file writes, controller made, `viewDidLoad` | 6 |
| `BloodSurface` made (first `CAMetalLayer`) | 7.6 |
| Hidden `UITextField` made | 7.6 |
| Window up, first layout | 10 |
| `blood_ios_open` | 1.2 |
| Metal device, queue, shader library from cache, first pipeline | 3 |
| First frame: laid out | 3.4 |
| First frame: its letters (glyphs rasterised) | 16.7 |
| First frame: drawable, other pipelines, handed over | 2 |
| GPU draws it | 8.9 |

- The empty app reaches `main` in 193 ms and its window in 231 ms, so the first 230 ms are the simulator's and UIKit's, not ours.
- The largest cost of ours is the glyphs of the first screen (17 ms), inside the toolkit's renderer. I did not change it.
- **On a fresh install the shaders are compiled from source: about 590 ms**, once per install (a reinstall over the app keeps the cache). This is the one start-up cost a person would notice.

## Ledger

Full table with all columns: `opt-1/ledger.csv`. Times are medians of process → GPU, compared inside the same interleaved run.

| # | The one change | Shipped binary | `.app` | zip -9 | Launch ms (against) | Decision |
|---|---|---:|---:|---:|---|---|
| 0 | Baseline: `ios-red` build, clang `-O1`, no linker flags | 17,644,176 | 17,647,118 | 8,212,704 | 293 | base |
| 1 | `-Wl,-dead_strip` | 13,646,192 | 13,649,134 | 6,472,612 | 296 (293) | KEPT |
| 2 | `-Wl,-x` | 10,593,392 | 10,596,334 | 5,560,914 | timed as step 3 | KEPT |
| 3 | `strip` before signing | 10,591,264 | 10,594,206 | 5,560,256 | 291 (293) | KEPT, 2 KB |
| 4 | `blood build --strip-blame` | 9,474,000 | 9,476,942 | 5,100,505 | 297 (310) | KEPT |
| 5 | `-Wl,-deduplicate` | 9,281,536 | 9,284,478 | 5,031,971 | 302 (304) | KEPT |
| 6 | Host C at `-O2` | 9,298,048 | 9,300,990 | 5,035,779 | 302 (304) | REVERTED: +16 KB, no gain |
| 6b | Host C at `-Os` | 9,281,824 | 9,284,766 | 5,030,126 | 306 (304) | REVERTED: nothing |
| 7 | `-Wl,-dead_strip_dylibs` | 9,474,000 | 9,476,942 | 5,100,505 | not timed | REVERTED: 0 bytes |
| 8 | `-Wl,-no_function_starts` | 9,435,648 | 9,438,590 | 5,076,580 | 303 (304) | KEPT |
| 9 | `-Wl,-no_data_in_code_info` | 9,435,648 | 9,438,590 | 5,076,579 | not timed | REVERTED: 0 bytes |
| 10 | Host: text field after the first frame | 9,298,048 | 9,300,990 | 5,036,498 | 291 (302) | KEPT |
| 11 | Host: `ui_metal_begin_early()` at `main` | 9,298,272 | 9,301,214 | 5,036,003 | 292 (302); fresh 881 (993) | KEPT |
| 12 | Final: 1+2+3+4+5+8+10+11 | 9,255,328 | 9,258,270 | 5,011,275 | 283 (305) | FINAL |
| 13 | A `CAMetalLayer` warmed on another thread | 9,255,328 | 9,258,270 | 5,011,305 | 289 (283) | REVERTED: no gain |
| 14 | Host C with `-flto` | 9,254,352 | 9,257,294 | 5,011,585 | 281 (283) | REVERTED: inside noise |
| 15 | Host C at `-O2`, on the final | 9,271,792 | 9,274,734 | 5,015,142 | 290 (283) | REVERTED: no gain |
| 16 | `-Wl,-no_compact_unwind` | 9,189,664 | 9,192,606 | 4,974,904 | 284 (283) | NOT ADOPTED: risk |
| 17 | Host `-ffunction-sections -fdata-sections` | 9,255,328 | 9,258,270 | 5,011,275 | not timed | REVERTED: 0 bytes |

Steps 6, 10 and 11 were measured on step 5 with the host at `-O2`; the final uses `-O1`. Steps 13, 14, 15 and 17 are four consecutive candidates with no gain, where I stopped.

Measured for the record, **not adopted** (all on step 4):

| # | Change | Shipped binary | zip -9 | Launch ms (step 4: 297) | Why not |
|---|---|---:|---:|---|---|
| R1 | `--opt 2` | 9,079,904 | 4,958,438 | 291 | recompiles crypto ports |
| R2 | `--opt s` | 7,765,264 | 4,339,635 | 310 | recompiles crypto ports |
| R3 | `--opt z` | 6,441,856 | 3,864,416 | 413 (loaded block; min 297) | recompiles crypto ports; screen speed unknown |
| R4 | `--lto thin` | 10,488,800 | 5,516,381 | 361 (loaded block; min 290) | 1.0 MB bigger; crypto risk |
| R5 | `--lto full` | 9,745,136 | 5,380,076 | 312 | 271 KB bigger; link takes 48 s; crypto risk |
| X1 | The Mac's `shaders.metallib` in the simulator | 9,396,688 | 5,081,367 | fresh 946 (993) | Metal did not take it; source path ran |

## What to adopt

Copyable form: `opt-1/recommended-flags.txt`.

1. Archive: `blood build vulti_app --target ios-sim-arm64 --emit staticlib --emit-header BloodApp.h --strip-blame -o app.a`
2. Link line: add `-Wl,-dead_strip -Wl,-x -Wl,-deduplicate -Wl,-no_function_starts`
3. After the link, before `codesign`: `strip <binary>`
4. `opt-1/patches/host-main-early-metal.patch`: first lines of `main()`: `setenv("BLOOD_UI_METAL_EARLY", "1", 1); ui_metal_begin_early();`
5. `opt-1/patches/host-lazy-text-field.patch`: the hidden `UITextField` is made after the first event returns, or when a field first wants the keyboard.

Notes for the helper rewriting the host:

- **clang passes `-no_deduplicate` to the linker at `-O1`.** That is why `-O2` looked 176 KB smaller than `-O1`. With `-Wl,-deduplicate` given, `-O1`, `-O2` and `-Os` are within 17 KB of each other.
- Blood never strips an archive (compiler source, `link_policy.blood:1603`); `-dead_strip` and `-x` are the host build's job. They are what Blood passes on its own release links.
- The early-Metal switch is read from the environment by the toolkit (`BLOOD_UI_METAL_EARLY=1`), hence the `setenv`. A call that needs no variable would be cleaner; that is the toolkit's to decide.
- The patches are against the `first-screen-1` host copy, so they will need re-applying by hand on the rewritten host.

## Risks

- **`--strip-blame`** is a hidden flag (not in `blood build --help`). Per the compiler source it keeps trap codes and collapses blame to one anonymous record; `blood_last_trap_msg()` in the host's `NSLog` lines will then name no function or line. It fits "no crash reports", but it makes a trap in a test build hard to place: keep it for release builds only. It also changes the trap call sites in every function (see Answer).
- **`--opt 2|s|z` and `--lto`** apply to the whole archive, crypto ports included. On record in the compiler source: release builds pass `-mllvm -unswitch-threshold=0` because loop unswitching turned masks into secret-dependent branches; with LTO the code is generated in *our* link, which needs `-Wl,-mllvm,-unswitch-threshold=0` added by hand (I added it for R4 and R5); constant-time checks run on x86-64 Linux only; nothing verifies `--opt s` or `z`. There is no per-package optimisation level, and the archive's objects are hash buckets, so the crypto objects cannot be taken from a different build.
- **`-Wl,-no_function_starts`**: tools that symbolicate a stripped binary lose function boundaries. Nothing at run time uses them.
- **`-Wl,-x` and `strip`**: no symbol names in the binary. A debugging build should leave both out.
- **Lazy text field**: before the first frame the field does not exist. I guarded the keyboard path, and the first screen has no focused field, but nothing was typed in any build, so typing is untested with this patch.
- **Early Metal**: on the Mac this path is still behind a variable "so that a start with it and one without can be timed". I saw the same first frame with it, on cached and fresh launches, and nothing more.
- **`-Wl,-no_compact_unwind`** (-66 KB): no frame could be unwound. The host has no `@try`, but an exception thrown by UIKit through our frames would behave differently. Left for the coordinator.

## Against the released app

Released `VultiPhone`, same SDK, Release (`baseline-1.md`): main binary 59,479,536 as built, 42,991,360 after `strip -x`; `.app` 130,244,141.

**The totals are not comparable.** The Blood build is one screen-drawing binary with no networking shell, no AutoFill or Share extension, no watch app, no assets and no word lists; the released app has all of them.

The nearest like-for-like is the released main binary's link map without its networking: Rust core 6,208,275 + the app's Swift 7,866,027 + UniFFI bindings 655,958 = **14,730,260** bytes of sections. The Blood final has **9,179,687** bytes of sections (`__TEXT` 9,117,727, `__DATA_CONST` 44,472, `__DATA` 17,488), which holds the core, all the screens, the toolkit and its renderer. Whether the two hold the same features I did not check, and the Blood side will grow when the shell, clipboard, typing and networking arrive.

No start-up time of the released app was measured, so there is no speed comparison.

## Findings for others (not changed by me)

Live code in the final binary, from the link map:

- **Sorting in `std` is about 475 KB** in about 300 copies (`merge_idx` 123 KB in 49 copies, `sort_by_stack` 103 KB in 50, `sort_runs_u8_small` 69 KB in 48, and five more families).
- **Modules named `vulti_app_mac.*` are 589 KB** (`grants`, `list`, `sharing`, `pairing`, `activity`, `sessions`, `reconcile`, `quick`, `held`). Whether a phone needs them is the app's question.
- `image.jpeg` 109 KB, `image.png` 79 KB, `std.compress` 135 KB, `agent.desk` 105 KB, the public-suffix list 151 KB as one string.
- The networking packages (`libtailcat`, `bonjour`, `road`, `nearby`) contribute 0 bytes: nothing reaches them from the iOS entry.
- The Mac's precompiled `shaders.metallib` is compiled out on iOS; iOS always compiles the 49 KB of shader source. A metallib built for iOS would remove the 590 ms of a first launch.

## What I did not try

- **A precompiled metallib for iOS**: the Metal Toolchain is not installed (`xcrun metal`: "missing Metal Toolchain") and I was not to download anything. This is the biggest untried speed win.
- An order file: time to `main` equals the empty app's, so there is nothing for it to win in the simulator.
- The device target (`ios-arm64`), any real device, App Store thinning or compression. `zip -9` is only a proxy for download size.
- Anything after the first frame: frame times, scrolling, typing, memory.
- Rasterising the first screen's glyphs earlier or off the main thread (17 ms, the toolkit's renderer).
- Removing the Mac-named modules or the sort copies; `--rt-prefix` (it localises symbols through `ld -r`; `-x` already removes them).
- The stand-in `main.m` writes its three-line file at launch (about 1 ms); the real host will differ.

## Files

- `opt-1/ledger.csv`: every step, all columns.
- `opt-1/recommended-flags.txt`: the build to adopt.
- `opt-1/patches/`: `host-main-early-metal.patch`, `host-lazy-text-field.patch` (proposals); `measurement-only-marks.patch` (timing marks, not for shipping).
- `opt-1/pictures/`: step 0 and final, cached and fresh install, and each kept step. The eight cached pictures are one identical file; so are the two fresh ones.
- `opt-1/tools/`: `measure.py`, `fresh.py`, `step.sh`, `build_host.sh`, `bundle.sh`, and the raw timings (`m-*.json`, `f-*.json`).
