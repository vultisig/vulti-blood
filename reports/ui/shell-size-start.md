# The bundle's size, and what runs before the first window

2026-12-27, main `3b7f6f15`, for decision 45. **Measured on Linux x86-64** (Blood 0.0.23, toolkit `e63e3896`) or read in the code; nothing here ran on a Mac. The Swift app's figures are the Mac's own (`reports/handoff/mac/baseline-sizes.md`: arm64, `strip -x`).
Linux and arm64 code differ in size, so the two columns below show how far apart the apps are, not by how many bytes. MB is a million bytes.

## In short

- **Disk: won by far, whatever is done next.** The Swift bundle is 57.8 MB, ours about 23 MB with everything in it. Its weight is Go's tailcat (15.2), iroh (7.0) and the Rust core twice (6.2 and 6.5), which we do not have.
- **About 5 MB more can go** without costing any speed (proposals 1 to 6).
- **Building the whole app small is not worth it:** 21 % smaller and about twice as slow where it computes.
- **Start: our own code needs about 7 ms** from the process's start to the first call for a window. What decides on a Mac is macOS and the toolkit, and what of ours asks macOS before the window: four questions can wait.
- **A fault found on the way: the real app always starts in English.** It is given its translations in the bundle and looks for them in the folder it was started from. Being mended.

## What is in the two bundles

| Part | Swift app (Mac, arm64) | Ours (Linux, stripped) | |
|---|---:|---:|---|
| The program | 44,261,656 | 14,073,224 | 12,042,917 on the Mac at `39020c0f`; it has grown since |
| AutoFill's program | 9,229,520 | 4,483,672 | ours linked to the library's test program, which is small |
| Safari's program | 78,792 | not measured | |
| `vulti-mcp`, `vulti-native-host` | 96,040 and 76,400 | 467,160 and 438,392 | **we lose**; 321,888 and 303,072 since today (proposal 2) |
| Translations, in the app and again in AutoFill | 2 × 1,277,839 | 2 × 1,277,839 | the same files |
| Browser extension, in the app and in Safari's | 2 × 260,852 | 260,894 and 260,852 | |
| Icon and pictures | 263,000 + 36,204, and 630,604 in AutoFill | none yet | `bundle.sh --icon` takes one; the PNGs are 368,490 together |
| **Whole** | **57,768,072** | **about 22.8 MB** | a sum of the rows above, with the icon once and Safari's program left out |

The Swift app is also shipped for two kinds of Mac, which doubles its programs; ours would be too.

## What our program is made of

Function by function, from a build with `--symbols` (11.9 MB of code; 1.3 MB of tables and texts and 0.5 MB of function names for traps come on top).

| Part | Bytes | |
|---|---:|---|
| `app`: screens, state, jobs | 3,583,810 | the walk's driver is 61,302 of it |
| `std` | 2,780,886 | sorting alone (`sort`, `merge`, `insertion`, `radix`, `apply`) is about 900,000: **59 copies of one sort, one for each type sorted** |
| `ui`, the toolkit | about 1,000,000 | on a Mac its Objective-C and 110,601 of shaders come on top |
| `image` | 730,978 | VP8 219 K, PNG 198 K, JPEG 141 K, WebP 100 K, others 47 K |
| `mac`, the core's calls | 690,645 | |
| Network (`tls`, `libtailcat`, `road`, `bonjour`, …) | about 900,000 | the Swift app has 22.2 MB for it |
| Emergency pictures (`picture`) | 275,714 | |
| Vault, shares, sync, the rest of the core | about 1,900,000 | copies of one function in two packages: 81,287 in all. Nothing to win there |

## How it is built

The same program, four ways. "Create" makes a vault with its emergency key by the walk's script, "login" adds and edits logins: processor seconds, the lower of two runs with nothing else at work, except where it says so.

| | Bytes | Emergency picture | Create | Login |
|---|---:|---:|---:|---:|
| `--release`, as now | 14,073,224 | 0.20 | 13.1 | 1.03 |
| `--opt 2` | 13,207,144 | not run | | |
| `--opt s` | 11,084,728 (-21 %) | 0.32 | 26.8 | 1.75 |
| `--opt z` | 9,725,136 (-31 %) | 0.44 | 34.4, beside other work | 2.50 |
| `--lto full` | 14,743,896 (+5 %) | 0.21 | **11.1** | 1.01 |
| `--opt s --lto full` | 10,934,488 (-22 %) | not run | | |

The size options are for the whole program: the compiler has none for one package. `--lto full` is worth a try on the Mac: 0.7 MB for perhaps 15 % where it computes; its build takes 200 s in place of 50.

## Proposals, the largest first

| | What | Saves | Costs | Whose |
|---|---|---:|---|---|
| 1 | **AutoFill reads the translations from the app round it** (`../../Resources/words`), and every table is kept compressed: 1,277,839 becomes 351,588 | 2.2 MB | under 1 ms to unpack one language; whether macOS lets the sandboxed extension read there is for the Mac to say | shell |
| 2 | **The helpers built with `--opt z`** | 0.28 MB | nothing: they pass messages on. **Done today** | shell |
| 3 | **`strip -x` in `bundle.sh`** | unknown: nothing on Linux, where `--release` leaves no symbols | nothing. **Done today**, for the Mac to measure | shell |
| 4 | **AutoFill's library with `--opt s`** | 0.96 MB | its one unlock about 1.7 times as long in our code; measure it on the Mac first | shell |
| 5 | **One sort by index in place of 59** for the lists that are short | up to 0.8 MB | a call through a pointer for each comparison. For upstream: `std` could do it for cold sorts | A, toolkit |
| 6 | **Pictures of a person's own decoded by macOS** (ImageIO, `ui_shell.picture`), as the Swift app does; our PNG stays for the emergency key | 0.5 MB | the app then trusts Apple's decoder with a file, as the Swift app does. **A decision, not only a size** | B, owner |
| 7 | The walk's driver, `plain`, `qr` and the test keys left out of the shipped program | 0.1 MB | a second way to build, so the tested program is no longer the shipped one | A |
| 8 | One library for the app and AutoFill (a framework in the bundle) | up to 4 MB | every start loads it; nothing unused can be left out of it. Not proposed | |

## What runs before the first window

Read in `on_mac/real_app.blood`, `on_mac/watched.blood` and `main.blood`, in this order. "Linux" is by `strace`, so a little long.

| | Step | Linux | On a Mac, by reading | Can it wait? |
|---|---|---:|---|---|
| 1 | the system loads the program | 3 ms | more libraries; first start after an install checks the signature | no |
| 2 | `another_runs`, asked **twice**: in `real_app` and again in `watched` | - | a question to Launch Services each time | the second is one too many |
| 3 | the app group's folder | - | a question to `containermanagerd` | no: the vault is there |
| 4 | the computer's name (`NSHost`) | - | **may be slow:** `NSHost` can ask the network. The Swift app does the same | yes: the network needs it, not the window |
| 5 | the network's identity, from the keychain | - | a question to `securityd` | yes, with 6 |
| 6 | `open_road` | 0.6 ms | it returns at once, the rest is on a thread of its own | yes: after the first frame |
| 7 | the notices of sleep and lock, the helpers' sockets | - | on threads, but for `lock_on.watch` | sockets yes, the notices no |
| 8 | the translations of one language | up to 3 ms (128 KB of JSON) | the same | no |
| 9 | what is on the disk: is there a vault | 0.3 ms | the same | no |
| 10 | the window, Metal, the fonts, the first frame | not here | the toolkit's; its shaders are compiled ahead, not at the start | no |

**Right after the first frame, on the thread that draws** (`read_help`): the bundle's browser extension, 260 KB, is read whole and compared with two copies on the disk, and seven browsers are looked for, at every start. The Swift app does this at its start too. It
belongs in a job, or behind a comparison of the bundle's version with the one that was copied last.

**The change I propose:** the order 1, 2 once, 3, 8, 9, 10, then the first frame, then 4 to 7 (without the notices). It is in A's `real_app.blood`: the road would have to come to a window that is there already. Worth it only if the Mac shows that 4 and 5 take time, so measure first.

The Swift app to beat: **0.20 s** to its first screen (`baseline-times.md`, from the kernel's start time of the process, median of five).

## For the Mac

In `reports/handoff/mac/ui/shell.md`, section 11: the bundle's files by size, `strip`, the start beside the Swift app, how long steps 2 to 7 take, `--lto full`, and whether AutoFill can read the app's translations.
