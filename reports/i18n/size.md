# Translations: fewer bytes, the same words

2026-12-27. **Linux x86-64 only; nothing here ran on a Mac.** Reference texts: `i18n/` of vultisig/vulti at `3f6bfc16`, unchanged. Blood 0.0.23 built from its source (`f3fc22cb`), toolkit `a350b25c`.

## Outcome

- **The Mac app's translations: 1,281,158 bytes → 221,339** (83% less). The program grows 7,232 bytes.
- Same text for every key in every language; loaded no slower (below).
- Built as `app.patch` (`core/words.blood`, `main.blood`, `bundle.sh`), **applied** by Screens A, with a test of the way from the bundle to the pack. AutoFill's own copy (another 1,277,839) is untouched.

## Today

| language | file bytes | keys | values that equal the English | values that repeat another (bytes) |
|---|--:|--:|--:|--:|
| de | 127,854 | 1665 | 29 | 36 (532) |
| es | 125,560 | 1665 | 15 | 17 (194) |
| fr | 129,014 | 1665 | 30 | 26 (430) |
| it | 124,408 | 1665 | 30 | 26 (329) |
| ja | 143,921 | 1665 | 9 | 78 (1,254) |
| ko | 131,108 | 1665 | 9 | 73 (950) |
| nl | 123,441 | 1665 | 50 | 26 (402) |
| pl | 125,343 | 1665 | 13 | 55 (1,141) |
| pt-BR | 123,799 | 1665 | 20 | 18 (274) |
| zh-Hans | 115,887 | 1665 | 6 | 61 (638) |
| en (plurals only) | 7,504 | 63 | | |
| **all** | **1,277,839** | | | |

- Plus `core.json`, 3,319 bytes, bundled and never read by the Blood app (its lines are in `screens/b_model.blood`).
- Format: JSON, the English text as key, so each of ten files repeats 46,901 bytes of English.
- **Dead keys: 566 of 1665** appear as no string literal in the app, the services, AutoFill or the ported core (tests left out). An upper bound for this app today: the files serve every platform, and screens are still being ported.
- Loading: **already one language only**, at start (`main.words()`), parsed into two maps. AutoFill reads its own copy on each request.

## Proposals

| | saves | verdict |
|---|--:|---|
| One pack: keys once, values per language, uncompressed | 537,381 | built (`--store`), slower to load: 582 to 663 µs |
| **The same, each block zlib (`std`'s own inflate)** | **1,059,819** | **built, in the patch** |
| Drop dead keys on top | 69,190 more (282,318 uncompressed) | **not built** |
| Load only the chosen language and English | 0 | already so |
| Leave out `core.json` | 3,319 (counted above) | in the patch |
| Store repeated values once | at most 1,254 a language before compression | not worth it |
| One copy for app and extensions | 221,339 per extension that reads words | for the extensions session |

Dead keys: a key built at run time cannot be ruled out by reading the sources, and the failure is silent English. Worth another look when the port is complete, with a run that records what is asked for.

## What the patch does

- `blood/i18n/pack.py` (Python's standard library; the translators' files do not change) makes `words.pack`: a shared key table and one block per language. `bundle.sh --words` runs it.
- `en.json` (7,504) is also bundled as it is: reading English out of the pack took 210 µs against 43.
- `Words.read` takes a pack or a JSON file and fills **the same two maps**, so `t`, `with` and `count` are untouched.
- The app takes `words/<language>.json` if there is one, else `words.pack`. A development run over the translators' folder works as before.

| in `Resources` | before | after |
|---|--:|--:|
| translations | 1,281,158 | 221,339 (`words.pack` 213,835, `en.json` 7,504) |
| the program, Linux release, stripped | 14,559,816 | 14,567,048 |

The App Store compresses downloads, and the ten JSON files zlib to about 350 kB, so **the download shrinks by much less (roughly 0.1 MB, estimated) than the installed app (1.06 MB)**.

## Load time and memory

One load (read and parse), median of 15 runs, release, warm file cache. Memory: the growth of `RssAnon`.

| language | µs before | µs after | kB before | kB after |
|---|--:|--:|--:|--:|
| de | 479 | 471 | 636 | 624 |
| es | 484 | 463 | 624 | 624 |
| fr | 505 | 489 | 636 | 632 |
| it | 464 | 444 | 636 | 620 |
| ja | 518 | 493 | 640 | 668 |
| ko | 521 | 495 | 624 | 628 |
| nl | 455 | 428 | 620 | 608 |
| pl | 489 | 484 | 636 | 620 |
| pt-BR | 455 | 463 | 628 | 612 |
| zh-Hans | 477 | 474 | 592 | 600 |
| en | 43 | 43 (same file) | 64 | 64 |

- The differences are within noise: "no slower", not "faster". A lookup is 19 to 23 ns both ways.
- After: the failed open of `words/<language>.json` that now comes first is not in the figure.
- Memory is unchanged because the maps are. Searching the unpacked block instead would hold less; not built.

## Proof

`checks/i18n/run.sh <vulti clone> <folder>` (environment as for `workspace.sh`):

- **11 languages, 16,020 texts, 1,260 plural forms, byte for byte; 43,380 calls of `t`, `with`, `count` the same.** 3 of 3 tests, on the compressed and the stored pack.
- Plurals (n = 0, 1, 2, 4, 5, 12, 22, 25, 101), numbers and other values put in, Japanese, Korean and Chinese are all in the above.
- Right-to-left: none of the ten is. A fixture adds Arabic, Hebrew, direction marks, combining marks and joined emoji to every table: 16,053 texts and 1,282 forms, the same.
- Broken copies, all 5 caught: a wrong value (ko), a wrong plural form (pl), a missing key (ja), es and it swapped, a language left out (nl). A cut-short pack gives no table and does not trap.
- With the patch, the app's fast tests: 512 run, 509 pass; the 3 that failed there are the three above, run without their input files.
- `checks/i18n/bench.sh` gives the timings.

## One copy for the app and its extensions (not built)

    Vulti Blood.app/Contents/Resources/words.pack, words/en.json
    Vulti Blood.app/Contents/PlugIns/VultiAutoFill.appex    (no words of its own)

The extension reads `../../Resources/words.pack` from its own bundle's URL and hands the bytes to `vulti_fill_open` as now; `Words.read` already takes them. Changes: the URL in `AutoFill.m`, and the `cp -R "$words"` in `extensions/build.sh`. **To prove on a Mac: that the sandboxed extension may read the containing app's resources.** If not, each gets its own pack (221 kB instead of 1.28 MB).

## Downloading the language at first start (costed, not built)

| against | bundle then holds | saves |
|---|--:|--:|
| (a) one shared copy, uncompressed (743,777) | `en.json`, 7,504 | 736,273 |
| (b) one shared copy, compressed, one language unpacked (221,339) | `en.json`, 7,504 | **213,835** |

The device would then fetch about 38 kB (keys 17.7, one language about 20). It needs:

- a place to fetch from, kept for every released version (keys change with the English);
- a signature check before use (the text of a password manager's prompts is worth forging), with a version, so an old table cannot be replayed; the file kept in the app group, where the extensions can read it;
- a first start that contacts a server, telling it the address and language before the person has done anything;
- offline at set-up: English, then a silent change later or a button;
- another language later: another fetch, or none until online.

App Store, by reading the [review guidelines](https://developer.apple.com/app-store/review/guidelines/): 2.5.2 forbids downloading *code* that changes features; 2.4.5(iv) forbids Mac apps to download "resources to add functionality or significantly change the app"; 4.2.3(ii) asks to disclose the size and prompt first if the download is needed to function at launch. A translation is arguably none of these, since English works without it, but it is a point a reviewer can raise. (On-Demand Resources for macOS: not looked up.)

**Against it:** 0.2 MB of installed size, about 1% of the app, for a server, a signing key, a network request at first start and an English-only offline case.

## For the Mac

1. `mac/ui-shell/bundle.sh --screens … --words <vulti>/i18n/words` (needs `python3` at build time, as `workspace.sh` does).
2. Start in German, Japanese and English (`defaults` or System Settings' per-app language): the same words as before, a plural among them.
3. Time `words()` or the start, before and after.
4. For sharing: whether the extension can read the app's `Resources`.
