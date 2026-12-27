# The tests' driver out of the Mac program that ships (D1)

Continues `size-climb-mac.md`. Branch `vulti-wip/mac-size` in `SCRATCH/mac3/e100/vb`, two commits more, not pushed. Files of this report: `size-climb-mac-2/`.

| Commit | |
|---|---|
| `e42fac8c` | Merge of main `2449c738` (toolkit now e7ba34a6). Four conflicts: `core/link.blood`, `main.blood`, `on_mac/real_app.blood`, `workspace.sh` |
| `311e7f57` | D1, 16 files |

## Size

| Bytes | The climb's end | After the merge, with the driver | **Ships now** | D1 alone |
|---|--:|--:|--:|--:|
| **Bundle, signed** | 15,083,274 | 15,056,159 | **13,578,671** | **-1,477,488 (-9.8 %)** |
| Program in it | 14,229,360 | 14,469,472 | **12,991,984** | -1,477,488 (-10.2 %) |
| **Zipped** | 7,814,459 | 7,806,939 | **6,983,352** | -823,587 (-10.5 %) |

- Against the climb's end the bundle is 1,504,603 bytes less (-10.0 %).
- The merge made the program 240,112 bytes larger and each helper 133,616 smaller. The helpers have the same size built without D1.

## How it is made

`app.sh --driver FOLDER` compiles once and links twice, from the very same object files:

- **`vulti-ui`, which ships.** `keys/no_driver.c` goes first on the link line. Nothing calls the driver, and the linker leaves it out.
- **`vulti-ui-driver`, for walks and tests.** `keys/driver.c`, from the archive of the device keys, calls the driver.

The two meet at one C name, `vulti_app_words`, which `main` calls only when it is given arguments. `app.sh` without the switch makes the shipped program alone.

## Is what is tested what ships?

`mac/ui-shell/same.py` compares every function of the two programs, and `app.sh --driver` fails if it finds a difference (`same.txt`).

| | |
|---|--:|
| Functions in the shipped program | 17,106 |
| **The same in the program with the driver** | **17,106** |
| Different | 0 |
| Only in the program with the driver (`driver-only.tsv`) | 1,392 functions, 1,282,700 bytes |

- 2,124,413 instructions are the same bit for bit in both programs and in the object file. The other 290,640 hold an address, and it leads to the same thing in both: the same name and place, or, for shared texts and constants, the same bytes.
- Outside the count is `vulti_app_words` itself, the one place where they part.
- Tried against mistakes: one bit changed in `xchacha.seal` is found, and a "shipped" program with the driver in it is refused.

**What this does not say.** The compiler makes one copy of a function for each set of devices it runs over. The walks run over stand-in keys and a test folder, so they use the driver's own copies. Of the 1,094 Blood functions that only the driver has, 718 have a sibling of the same source name that ships, compiled for the real keychain and Secure Enclave. Those siblings are in both programs and identical there, but no walk runs them. That was so before D1 too.

## The shipped program, started and used

It ran as a renamed copy ("Vulti Blood Ship", own identifier, no network), always without an argument, as the owner's bundles are started. Events were posted to its own window by a library put into the process (`shipkit.m`), the way of the earlier Mac reports; the walks' driver was not in it. For that library the copies were signed again without the hardened runtime.

| Copy | What was done | Result |
|---|---|---|
| **A**: the sources as they are, but for name and network; real keychain and Enclave path | Started twice, empty | "How Vulti works" once, then the locked home. No macOS question |
| **B**: also stand-in keys instead of the Enclave (`copy-b.diff`) | Made-up vault: picture key dropped, vault name typed, Open; list; search; login opened; note edited and saved; ended | All worked; exit 0 (`shipped-in-use.txt`, `window.png`) |
| **B**, a new start | Unlocked, note looked up, Lock, unlocked again | The saved note was there both times |

A was ended by its pid: on Quit it got as far as its own exit and then waited for a pipe that my library held. With that mended, B ended by itself.

**An unlock with the real keys was not done:** it asks for Touch ID, which I may not answer.

Given arguments, the program says this and ends with 2, writing nothing. Tried with `window FOLDER`, `walk FOLDER SCRIPT`, `plain FILE`, `qr`, `--help`, and `window`, `walk` and `plain` also in the hardened, signed bundle:

    Vulti Blood Screens: it starts in its bundle, with nothing said to it

**The start without an argument is unchanged:** `main` still goes straight to `real_app()`. There, only the sentence for a program outside a bundle is new.

## Tests

| | Merge alone | D1, program with the driver |
|---|--:|--:|
| Walk lines | 489 well, 0 not | 489 well, 0 not |
| Tests | 560 of 561 | 560 of 561 |
| Slow tests | 12 of 12 | 12 of 12 |

- The climb had 518 tests; main brought the others.
- The one that fails is the same in both columns, and it is the climb's known one: `doors_tests`, "a socket that another process answers on is left alone".
- `test.sh` ends with 1, for that test and because main's new `onlooker.py` needs Linux (`inotify`).
- `screens-test.sh`, `files-test.sh`, `links-test.sh`, `exports-test.sh` and `helpers-check.py` pass. AutoFill's library builds.

## Speed

Nothing is slower. Medians, the programs in turn.

| | Before | Now | Runs each | Load |
|---|--:|--:|--:|--:|
| Unlock, 1,000 logins (climb's end, now) | 113.1 ms | 110.6 ms | 8 | 3.8 |
| Unlock, 10,000 logins (climb's end, now) | 323.1 ms | 322.0 ms | 5 | 6.3 |
| Start to the first frame, renamed bundle (with the driver, shipped) | 134.9 ms | 134.3 ms | 15 | 3.7 to 3.9 |

- Unlock was timed with the driver program, because only a walk can time it. The climb's report has 108.2 and 349.2 ms.
- The start is counted from outside the process, so it is not the climb's 11 ms, which `compare.sh` takes inside a walk. `compare.sh` was not run again.

## Scripts

- **`bundle.sh --screens`** refuses a program or library that has the driver in it. `--driver` takes it all the same, for a test.
- **`mac/ext/one/build.sh mac`**, the app and AutoFill as one library, leaves the driver out too: 16,626,609 bytes before, 14,791,169 now. It was started only to see it refuse arguments.
- **iOS and Android:** their `workspace.sh` now also removes `core/by_words.blood`. **Windows:** the keys probe looks for a line whose indentation changed.
- **`push.sh` and the Linux gate need no change to go on working.** A plain `blood build app.main` has the driver on every system, as before. Two things to decide:
  1. On a Mac, before a release: `app.sh --driver`, then walks on `vulti-ui-driver`. `push.sh` cannot do this on Linux.
  2. The Linux and Windows packages still ship the driver. The same cut is possible there.

Compiled on this Mac with D1: Linux and Windows to IR, iOS to a library. Windows needed one `sed` line done by hand.

## Not run

- An unlock with the real keys (Touch ID).
- `push.sh`, `onlooker.py` and the Linux gate.
- Android, and the Linux workspace with its patches: the patches do not apply on this Mac, with or without D1.
- The Windows keys probe: it does not compile here, with or without D1 (`door_probe.blood`).

## Left on this Mac

Removed: the copy's three keychain items, settings, cache and folders. Two folders that macOS made stay, not opened: `243DQ8379V.org.vulti.blood.ship.shared` in `HOME/Library/Group Containers` and in `HOME/Library/Application Scripts`.
