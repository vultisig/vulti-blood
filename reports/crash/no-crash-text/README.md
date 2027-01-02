# Packages without the crash text (decision 116, from 27.8)

**Limits first.** No cryptographer has read this. The iPhone's and the Mac's code was compared as clang-18 makes it from Blood's, not as Xcode's clang does, so those are not the bytes a Mac builds. The code for Windows, x64 and arm64, was not compared at all: the same back end builds it from the same source, in Windows' own object format and by its own calling rules. Names and counts show what differs; they are no proof. Constant time for the Wear app's two processors was not run: the Wear app keeps the text in 27.8.

**What it is.** `blood build --strip-blame`, by `VB_PACKAGED=yes` (`release/lib.sh`): file, line and name of each place that can trap leave the program. Our apps print them nowhere. The suites, walks and fuzzers keep them. `release/check.py` refuses a package that has the text; `checks/crash/text-broken.py` shows that it does. A program for the web or for an Apple Watch has the text's mark in no case, so there it goes by what the package says it was built with.

| | With | Without |
|---|--:|--:|
| Linux x64, program (27.6) | 18,020,336 | 16,484,184 |
| Android arm64, library (27.6) | 14,404,384 | 13,280,528 |

**The code, function by function** (`checks/crash/same_code.py`; `same_code_broken.sh`: 14 planted faults of 14 seen). No function gone or new. Crypto packages, fewer selects (a mask that became a branch) or other jumps by kind:

| What | Functions that differ | Of those with fewer selects or a jump more | Read |
|---|--:|--:|---|
| core, x86-64 | 135 | 0 | |
| core, arm64 | 143 | 2, and 6 more in the picture key and quick | `eight-arm64.diff` |
| Linux app, x86-64 | 395 | 3 | `three-x86-64.diff` |
| Android app, arm64 | 380 | 5 | `four-arm64.diff` |
| core, iPhone | 297 | 5 | `five-ios-arm64.diff` |
| core, Mac | 297 | the same 5 | `five-macos-arm64.diff` |

All were read by the secure session: lengths, capacities, flags and public data; none on a key, a password or a picture's bits. None in seal, xchacha, unlock, pairing, cosign, emergency or std.crypto.

**Apple Watch**, arm64_32, by its own session: known answers, all 24 parts, 1,780,458 cases, 0 wrong, constant time with nothing unexplained, two planted leaks found (`reports/watch/arm64-32.md`).
**Known answers**, the core without the text, 24 parts with two seeds each, x86-64 and arm64 (the latter under qemu): 0 wrong, 0 traps in all 48 of each.
**Constant time**, the phone's arm64-v8a: the same report with the text and without, byte for byte; two planted leaks found on the library without it (`constant-time/`).
**What stays in memory**, x86-64, both back ends, 15 programs each: nothing left behind (`residue-x86-64.txt`).
**How deep a secret may lie**, x86-64, 217 functions (`depth-x86-64.txt`): without the text at most 32 bytes deeper. All stay under 64 KiB of the 96 that are overwritten, but for the two that make an ML-DSA signature, 158,040 and 149,304 bytes with the text and without: those never relied on that cover. Pairing has one of its own for its scalar, and the signature wipes its own frames (`reports/crypto/mldsa.md`).

The same on arm64, run under qemu, 217 functions (`depth-arm64.txt`): without the text at most 32 bytes deeper, none over its limit; the deepest covered 63,888 of 98,304 bytes, the two ML-DSA ones 157,184 and 148,352 of 180,224.
**What wipes**, the core on both processors, 1,110 functions (`same_code.py --wipes`): no call that wipes is gone, in ML-DSA 190 and 190. A few functions have a store less; in those of the signature, of ML-KEM and of std.crypto that were looked at, each is a value no longer laid aside in the frame, none a zero. A wipe that became a loop of plain stores counts as its stores, so a loop that runs fewer times would not show here; the searches for what stays in memory speak for those.
**What ML-DSA leaves of its secrets**, x86-64, with the pinned compiler, four builds (Blood's own back end and clang, each for this processor and for plain x86-64), with the text and without: of the seed, rho', rho'', K and s1 nothing on the stack after key generation and four signatures, 21 rows of 21 in all eight (`mldsa-residue-x86-64.txt`). A copy without the wipes of `seeds` and `mask_seed` is found in all eight, 6 rows each. A copy without `clear4`'s and s1's wipes is NOT found: s1 lies there transformed, which this search does not know. The places that constant time reports are the same with and without the text; for clang some counts are others than `harness-ct/accepted/mldsa.txt` has, with the text too, so they come of the compiler and not of the text. Those of `eta_block` were read by the secure session in the machine code, this processor's and the NDK's for the phone (`eta-block/`): branches and addresses go by how many half-bytes were kept, none by a value. The list stays as it is: its numbers belong to one processor, so for the clang build here the row is red for a known and read reason. Not run on arm64.
**Owed:** everything for wasm32; the web app keeps the text.
**Where a crash was:** beside each package, in `work/names`, lies the same link with its functions' names (`release/named-cc`); `checks/crash/where.py` holds the two against each other, then names the function at an address. There are no lines. Linux and Android so far; it is never packed or published.
