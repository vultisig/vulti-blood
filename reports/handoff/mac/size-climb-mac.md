# The all-Blood Mac app made smaller, one measured step at a time

Base: main 9ae045b2, toolkit 93b6799b, Blood 0.0.23 (fork, 0236ff9a). Branch `vulti-wip/mac-size` in `SCRATCH/e100/vb`, seven commits, not pushed.

## Result

| Bytes | Before | After | Less | |
|---|--:|--:|--:|--:|
| **The bundle, signed** | 16,790,362 | **15,083,274** | 1,707,088 | **-10.2 %** |
| The program in it | 15,865,488 | 14,229,360 | 1,636,128 | -10.3 % |
| `vulti-mcp` | 355,216 | 319,600 | 35,616 | -10.0 % |
| `vulti-native-host` | 338,352 | 303,008 | 35,344 | -10.4 % |
| **Zipped** (`ditto -c -k`) | 8,712,040 | **7,814,459** | 897,581 | **-10.3 %** |

The 17,620,896 bytes in the order were for main 183e155f; that build was not made again. The words (217,540 and 7,504) and the rest are as they were.

| Segments of the program | Before | After |
|---|--:|--:|
| `__TEXT` | 15,613,952 | 14,024,704 |
| `__DATA_CONST` | 65,536 | 65,536 |
| `__DATA` | 49,152 | 49,152 |
| `__LINKEDIT` as signed | 163,840 | 114,688 |

One change on this branch could bring 1.03 MB more: a one-word change in the compiler (C1 below).

## What was kept

Bytes of the signed bundle.

| | Step | Less | Commit |
|---|---|--:|---|
| 1 | Link without function starts, exported names and long Objective-C stubs | 65,408 | 4c2bf864 |
| 2 | One network layer that chooses at run time, in the place of two that each had all the code below them made anew | 886,464 | 4cb3b38b |
| 3 | One small stable sort for the app's own `sort_by` calls, in the place of std's, which is made anew for each | 558,144 | 2a53d389 |
| 4 | One reader of JSON for nine copies of the same source, one of texts for three | 65,664 | 721e12be |
| 5 | The public suffix list by buckets, without its 64 KB index | 65,664 | 3176bdf2 |
| 6 | The two helper programs with link time optimisation | 65,744 | de738f8b |
| 7 | The small sort leaves a list that is in order after one pass: for speed (below) | 0 | 50fe1aa8 |

Steps 3 and 4 are made by `workspace.sh` in the copy that is built (`tidy.py`, `gather.py --app`): the sources of the screens and the ports stay as they are. `mac/ui-shell/app.sh` is new and builds the program with the link settings of step 1; `bundle.sh --exe` takes what it makes. **A program built in the old way, by `blood build` alone, does not have step 1.**

All tries are in `size-climb-mac/ledger.tsv`.

## Look at this before merging: the machine code of the cryptography

**No source of the cryptography, a format, a derivation or random generation was changed. Its machine code was, in part.** Of the 896 functions of the ciphers, curves, ML-KEM, sealing, shares and picture keys that the base has, 755 are the same instruction for instruction in the final program, 123 differ, and 18 are no longer there by name (24 others are new).

- It begins with step 2, grows with step 3, and is in none of the link settings.
- ML-KEM's `ntt` was looked at: the same source and the same instructions, one layer fewer written out, so 3,904 bytes for 4,608. The likely cause is that the compiler shares functions out over LLVM's units by the size of the whole program, so that others are put into each other; that was not traced in the compiler.
- An ordinary small change of the app does not do this: main at 1ac737f8, a few commits before the base, has all 896 the same.
- What speaks for it: a vault made by the base's program opened with those of steps 2, 3, 5 and 7 (`ub.sh`), and all tests and walks below.
- **Not done: a check of the new machine code for constant time.** The fork's own tests for that (`ct-test`) were not run.

## Tests

| | Base | After each kept step |
|---|---|---|
| Walks (`walk.sh`) | 489 well, 0 not | 489 and 0 |
| The app's tests | 516 run, 515 passed | 516 and 515 (steps 1, 2); 518 and 517 (from step 3, with two new ones for the sort) |
| The slow tests | 11, 0 failed | 11, 0 |
| `psl` and `health`, the core's that step 5 touches | 34 of 34 | 34 of 34 |

- **The one that fails is the same before and after**: `app.doors_tests`, "a socket that another process answers on is left alone". `ui/screens-mac.md` has the reason: the socket's path in the Mac's temporary folder is longer than macOS allows.
- Step 6 changes the helpers alone, so the app's tests were not run again for it. The helpers' 16 tests passed, and `mac/ui-shell/helpers-check.py` says yes to both programs.
- The core's other tests were not run.
- Step 5: 83,922 names, made from every name in the list, get the same answer from the old and the new table.
- **Start and unlock**, at each of the seven commits: a copy named "Vulti Blood Size", signed, over a made-up vault, unlocked with its picture and name, its window behind the others. The same list was there each time, element for element. Its folder, settings and cache are deleted.
- The signed bundles verify whole. The bundle named "Vulti Blood Screens" was never started.

## Speed

**The load was 4 to 10 nearly all the time, not under 4: other work ran on this Mac.** So the programs ran in turn, and instructions and cycles were counted too.

| Median, ms | Logins | Base | Final | | Runs each |
|---|--:|--:|--:|--:|--:|
| Unlock, to the list | 1,000 | 105.7 | 108.2 | +2.3 % | 8 |
| the same, in cycles | 1,000 | | | -0.1 % | 8 |
| Unlock, to the list | 10,000 | 345.0 | 349.2 | +1.2 % | 8 |
| the same, in cycles | 10,000 | | | +0.2 % | 8 |
| List and search, nine steps | 1,000 | 0.17 to 0.52 | | -2.4 to +0.3 % | 90 |
| List and search, nine steps | 10,000 | 0.22 to 0.63 | | +0.3 to +2.1 % | 90 |
| Cold start, no window | 1,000 | 11.6 | 11.2 | -3.1 % | 5 * |
| Cold start, no window | 10,000 | 11.5 | 10.8 | -6.2 % | 5 * |
| A login opened, all done | 1,000 | 133.8 | 123.0 | -8.1 % | 5 * |
| A login opened, all done | 10,000 | 361.1 | 370.4 | +2.6 % | 5 * |
| A login saved, all done | 1,000 | 117.8 | 118.8 | +0.8 % | 5 * |
| A login saved, all done | 10,000 | 379.8 | 374.8 | -1.3 % | 5 * |

\* `compare.sh` with the program of steps 1 to 6; step 7 came after.

- **`compare.sh` itself said unlock was 3.5 % slower at 1,000 logins and 9.2 % at 10,000** (5 runs, that same program). It was measured again alone, with the order of the programs turned about: -0.5 % (22 runs) and -0.4 % (16 runs). So the first figure was the load.
- **One loss was real, and step 7 mends it:** a cleared search at 10,000 logins took 0.69 ms for 0.63 (+9.3 %), because the small sort was slow on lists already in order.
- The small sort is still 19 % slower than std's for 10,000 items in random order (1.14 ms for 0.96), and faster up to 1,000. No step above shows it.
- One look into the suffix list takes 30 ns for 20.
- Locking swings too much to say anything (10 to 38 ms).

## Refused

**For speed:** C2 below, the only one. `--opt s` and `--opt z` were not timed here; the iOS work found them about twice as slow where the app computes.

**For other reasons**, with what each would save on the base:

| | Would save | Why not |
|---|--:|---|
| `--opt z` / `s` / `2` for the whole program | 4,926,640 / 1,852,960 / 525,248 | compile the cryptography anew |
| `--strip-blame` | 1,428,192 (1,296,864 after all steps) | a trap no longer says where, and it changes much of the cryptography's machine code. **Yours to decide** |
| `-no_compact_unwind` | 131,328 | Objective-C exceptions could no longer pass through the program |
| Pages of 4 KB | about 17,000 | arm64 Macs use 16 KB |
| Words that no source names (596 of 1,701) | not built | one made at run time would silently be English |
| `--lto full` for the program | none: 911,280 larger | |

## What is left

The last five tries for the branch (`.sort()` too, one `login_page`, the helpers with thin and with full LTO, step 7) gained 0.4 % together, so the climb stopped. What would take it further, each measured on top of all steps:

| | | Less | State |
|---|---|--:|---|
| **C1** | **Compiler: `uwtable(sync)` for programs with Objective-C.** The compact unwind table then serves, and the DWARF one, 0.95 MB, goes | **1,034,208** | `compiler-1-unwind.diff`. 897 of the 903 cryptography functions the same; the other six read JSON or SSH texts. 243 tests of the compiler, 242 passed; the one that fails (`objc-live-blocks`) fails without the change too. Its full tests, and an exception thrown through the app, were not run |
| C2 | Compiler: C1, and `minsize` for the app's own package | 771,552 more | `compiler-2-small.diff`, the package's name written in: a trial. **Slows the list steps by 1.5 to 5 % at 10,000 logins, so not advised as it is.** Leaving out the list's own code might do; not tried |
| D1 | The walks' driver out of the shipped program | 1,469,568 (as linked) | `app-no-driver.diff`. Built, never started. The program that is tested would no longer be the one that ships. **Yours to decide** |
| T1 | Toolkit: the shaders' source text beside the compiled ones | 55,839 | not built. It is what the app falls back on when a Mac refuses the compiled ones |
| T2 | Toolkit: the std sorts that are left (13 bodies) | about 110,000 | an estimate from the link map |

The gains of C1 and D1 were not measured together. Where the bytes lie is in `map-before.txt` and `map-after.txt`: after the steps the app's state and work is 18 %, std 13 %, the screens 11 %.

## Files in `size-climb-mac/`

`ledger.tsv`; `map-before.txt`, `map-after.txt` (by `size-mac/size-linkmap.py`); the three diffs; `speed-*.tsv`; the scripts. In the speed files `base` is the base, `k2m` step 2, `t` step 3, `p` and `final` steps 1 to 6, `q` the final program, `small` C2. The single lines of one list run (`p` and C2 at 60 a step) were written over; its medians are the ones given here. The scripts read `env.sh`, which is not here: it sets the paths and the signing identity.

The compiler's worktree `DEV/blood-fork-wt/size-climb-cc` has both compiler changes, not committed.
