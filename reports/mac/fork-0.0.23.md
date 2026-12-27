# The Mac library built by the 0.0.23 fork

2026-12-27, on Linux x86-64. The library of main `82c9dfa0`, built by `blood 0.0.23 (#ef822534, store vintage #ce5d0f30)`, sha256 `4f233e4b272e2e36861197f4a7e25c11f5d95e7f7ffc991f8690c7565637c19f`:
the fork at `0236ff9a`, before its arm64 masks (`ee537182`), which change no x86-64 code. An experiment: nothing ships, no cryptographer has reviewed it. No Mac was used here.

| | Result |
|---|---|
| Built | 333 functions with each back end: built-in `4c631c7a0e245359`, clang `4bac98a463582021` |
| Cases beside the Rust | 24 parts, two seeds, both back ends: **7,110,076 in all, 0 wrong, 0 traps**; deepest stack 208 of 512 KiB |
| Broken copies | **96 of 549 run on 0.0.23, all caught; the other 453 not run.** The whole list was run on 0.0.22 by the Mac library session |
| Search of memory (`residue.sh`) | both back ends pass: no ended object leaves a copy off the stack |
| The same search, the same library built by 0.0.22 | the same line for line, but for how many sites and names are left (no port wipes those) and how often two threads met. `qrWithTailcat`, whose text `blood/vaults` grows, leaves one copy with both |

**Does the search see a passphrase that is not wiped?** Yes. With `defer std.text.zeroize(mut p)` taken out of `emergency.blood`, its bytes from the 16th on are found from `sealEmergencyKey` on, with both back ends.
With the wipe there is one place left: when the passphrase is refused for being the vault's name, the plain copy of the name (`v` in `sealing`) stays in a freed block until that is used again. Told to the Mac library session.

**Not run:** later changes of main (names, the rebuild patch, search) with the fork; speed; arm64; a Mac.

## Cases by part, both seeds and back ends together

| Part | Cases |
|---|---|
| activity | 67,474 |
| codes | 120,362 |
| cosign | 411,178 |
| emergency | 240,454 |
| entries | 480,464 |
| files | 1,130,000 |
| folders | 281,600 |
| hold | 24,594 |
| imports | 497,670 |
| items | 904,386 |
| key | 258,954 |
| list | 102,520 |
| log | 166,304 |
| opening | 100,310 |
| pairing | 167,118 |
| passkeys | 25,668 |
| pictures | 6,736 |
| quick | 157,994 |
| reconcile | 90,186 |
| sessions | 175,132 |
| sharing | 268,310 |
| slice | 1,044,876 |
| slots | 100,518 |
| ssh | 287,268 |
