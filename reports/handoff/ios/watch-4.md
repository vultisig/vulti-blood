# Blood iOS: the watch app ships only the text it can show (the word lists, cut as a checked build step)

DRAFT. 2026-12-27, the Mac of `setup.md`: macOS 26.6, Xcode 27.2, watchOS 27.2 simulator. An experiment: nothing ships.
No cryptography, format or key handling was touched. Nothing was committed or pushed; no tracked file was edited. Ad-hoc signatures only.
The owner's word: "trim the word list for watch then". This makes `watch-2.md` step 8 (a trial on one screen, two languages) a step with checks.
The Mac was busy (load average 8 to 40); nothing here is a time.

## Answer

- **The watch app: 3,500,115 bytes to 2,254,959 (1,245,156 less, 36%).** Its word lists: **1,277,839 bytes to 32,683**. The program is the same
  byte for byte (2,062,384 stripped and signed; the two builds' programs without their signatures: `cmp` equal).
- **49 keys are kept in each of the ten languages** (of 1,665), 0 of 63 in `en.json`. Every one has the file and line that needs it (`watch-4/words-watch.json`).
- **Dynamic lookups it could not resolve: none.** Three calls look like one and are not (`WatchModel`'s own private `func say`); the compiler confirms it (below).
- **Nothing a person can see changed: 187 pairs of pictures, whole lists against cut lists, in English and all ten languages: 11 the same in every pixel,
  176 the same outside the clock, 0 different.** And the app's own lookup code gives the same text for every kept key in every language (539 lines, equal).
- **The broken copy is caught four ways**: one entry taken out of the German list of a built app: the check of the app fails, the run-time lookup differs in that one line,
  the one picture that shows the text differs (in English on the screen), and a list that lacks a text stops the step before anything is written.

## 1. Which text can the watch ever show

**How the app finds text** (`apple/Shared/Core/Words.swift`, one of the watch's files): `tr("English", values)`, `trn(n, "English {0}")` for a count,
and `shown("English")` / a raw value marked `// shown` for text that `say(text)` translates later. The key is the English text as written in the code.
`say` also translates what the core returns ready-made (`i18n/core.json`, 132 lines, by pattern). There is no other way in: the table's own functions
are reached through `Words.current`, which only `Words.swift` uses.

**The watch's Swift** is 15 files: the 14 that `apple/project.yml` gives the target VultiWatch (`Watch/` 3, `PhoneWatch/` 2, 9 of `Shared/Core/`) and the wrapper
`bindings/blood/vulti_ffi.swift`. The tool reads the list from `project.yml`, stops if the project file's own Sources phase names other files, and I compared it
with what the build compiled (`VultiWatch.SwiftFileList`): the same 15, plus Xcode's generated `GeneratedAssetSymbols.swift`, which has no text.

**What I found by reading, and the tool finds by a small Swift tokenizer** (comments, strings with `\( )`, raw and multi-line strings, nested calls):

| | Count |
|---|--:|
| keys of a `tr(...)` whose key is one plain literal | 39 |
| `trn(...)` (counts, plural forms) | **0**: the watch counts nothing |
| `shown(...)` and `// shown` raw values (`local`, `direct`, `relay`, `Other device`, `Secure Enclave`, `Software`) | 6 (one is also a `tr`) |
| other string literals of these files that happen to be a key of the lists, kept by caution (`Apple Watch`, `Vault`, `Wi-Fi`, `name`, `unknown`) | 5 |
| **kept** | **49** |
| `tr`/`trn` with a key that is not a literal; `tr`/`trn`/`say`/`shown` used as a value; `Words.current` outside `Words.swift` | **0** (the tool stops on any) |
| calls of the lookup `say(...)` | **0** |
| calls that look like it: `say(tr(...))` at `Watch/WatchModel.swift:180, 181, 182` | 3: they call the model's own `private func say(_ line:)` (line 199), which sets the trouble line; what they pass is already a `tr` |

Of the 39, **21 are in the watch's own two files** (`Watch/WatchHome.swift`, `Watch/WatchModel.swift`: 16 lines a person reads and 5 accessibility labels),
and one more of a shared file is read on its screen ("Other device", the name of a phone that gave none).
The other 17 are error and key-change messages of the shared files (`Wire.swift` 10, `Async.swift` 2, `Identity.swift` 5): the watch never puts them on its screen
(a failed joining shows one of three fixed lines; an error's `reason` goes to the phone inside `Words.inEnglish`, which is the key itself whatever the lists hold).
They are kept all the same: the rule is "a call that can run", not "a screen I saw".

**What the core returns as text to the watch: nothing that is looked up.** The watch has no call of the lookup `say`, so no line of `core.json` can be translated on it,
and no error text of the core reaches its screen. So the 132 keys of `core.json` are not kept. Two things back this beyond reading:

- **The compiler.** With `@available(*, unavailable)` on the global `func say` in the copy, the watch target still builds (`** BUILD SUCCEEDED **`, 0 "is unavailable").
  With one call of it added to `WatchHome.swift`, the build fails with `'say' is unavailable`, so the check can fail. Both edits are reverted.
- **The other way is one switch**: `--keep-ready` keeps the whole ready-made family too (180 keys a language, 94,929 bytes in all, the trial's size). The tool does that by itself
  if a `say(...)` of the app's own ever appears with a text that is not a literal. Today that would cost 62,246 bytes for text that cannot be shown.

**Plural forms:** none needed today. If a `trn` appears, the tool keeps the entry with all its forms, wants it in `en.json` too, and stops if a language lacks a form it needs (Polish: one, few, many).

**What a missing key looks like: English, silently.** `tr` returns `Words.current.text(en) ?? Words.plain(en)`; `trn` returns the key. No error, no mark. That is why the step must fail at build time.

## 2. The tool: `watch/words-watch-local.py`

```sh
python3 watch/words-watch-local.py <checkout> -o <folder> [--keep-ready]   # the cut lists and the manifest, anywhere
python3 watch/words-watch-local.py <checkout> --apply                      # into <checkout>/bindings/blood/words; the watch target alone takes them
python3 watch/words-watch-local.py <checkout> --check <VultiWatch.app>     # after a build: the app ships what the Swift needs now
python3 watch/words-watch-local.py <checkout> --self-test                  # 16 of 16: each check can fail
```

- **Input**: `<checkout>/i18n/words/*.json`, `i18n/core.json`, the target's Swift. **Output**: a list for every language the app ships (the ten and `en.json`),
  written as the app's own tool writes them, so only entries go (the tool first checks that each whole list reads back byte for byte); and the manifest:
  for each kept key its kind and every `file:line` that needs it, the entries and bytes of each language, the calls that are a file's own function, and the unresolved lookups (always empty: with one, nothing is written).
- **It stops, writing nothing**: exit 3 on a lookup it cannot resolve; exit 1 when a kept key is missing from a language, empty, a plural where the code has no count or the reverse, or lacks a needed plural form;
  exit 2 when the checkout is not as expected (the two project files disagree on the Swift files, `Words.swift` is not the lookup this was read from, a list is not in the app's format).
- **`--apply`** changes, in the checkout, the target VultiWatch alone: its `words` resource is `bindings/blood/words` (one new file reference in `project.pbxproj`, one line of `project.yml`).
  The folder is still named `words`, so `Words.swift` finds it unchanged. Every other target keeps `i18n/words`. A second run only writes the lists again.
- **How it differs from the trial `watch/words-local.py`** (not edited): the trial kept every string literal and every key of `core.json` and checked nothing.
  This one reads the calls, says where each key is needed, stops on what it cannot resolve and on a missing text, cuts `en.json` by the same rule, checks a built app, and can be shown to fail.
  It keeps 49 keys where the trial kept 179: the difference is the lines of `core.json`.

**One thing the tool takes on trust:** a call of `say` in a file that declares its own `func say` is taken for that function. Swift does resolve it so inside the type;
a file that declared its own `say` in one type and called the global one from another would be misread. The compiler check above is the proof for today's code; it is a build, not part of the tool.

### Wired into the watch build

`watch-4/drop-in-local.patch` (against `watch/drop-in-local.sh` as tracked) and `watch-4/drop-in-local-after-watch-2.patch` (the same on top of `watch-2/drop-in-local.patch`).
One line after `project-local.py`, as `internal-wrapper-local.py` has one:

```sh
[ -n "${WATCH_WORDS_WHOLE:-}" ] || python3 "$here/words-watch-local.py" "$to" --apply
```

and two lines of its closing message that give the `--check` to run after a build. Both patches apply and pass `sh -n`. Under `set -eu` a stop of the tool stops the drop-in.
**The lists are cut when the drop-in runs, not at each build.** If the watch's Swift gets a new text afterwards, the build still succeeds and the text shows in English;
`--check <app>` after the build is what catches that (it reads the Swift again). A script phase inside the Xcode target would close this gap; I did not add one.

## 3. Sizes

The watch app of the copy `/Users/dev/Dev/Vulti/vulti-watch-words` (below), Release, watch simulator, arm64, with `watch-2.md`'s kept settings: the wrapper of steps 1, 3, 4
(sha256 `c3c9a905253fa8d3`), `-Osize`, then `strip` and an ad-hoc signature.

```sh
cd <copy>/apple && nice -n 15 xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator \
   SYMROOT=<scratch>/build-<name>/sym OBJROOT=<scratch>/build-<name>/obj ARCHS=arm64 VULTI_RUST=YES CODE_SIGN_IDENTITY=- \
   LD_GENERATE_MAP_FILE=YES SWIFT_OPTIMIZATION_LEVEL=-Osize build        # ** BUILD SUCCEEDED ** both times
strip VultiWatch.app/VultiWatch && codesign -f -s - VultiWatch.app
```

| | Whole lists (before) | Cut lists (after) |
|---|--:|--:|
| Program as built | 3,232,848 | 3,232,848 |
| Program, stripped and signed | 2,062,384 | 2,062,384 |
| the same without the signature | | `cmp`: equal |
| `words/`, 11 files | 1,277,839 | **32,683** |
| `core.json` (still shipped whole) | 3,319 | 3,319 |
| **`VultiWatch.app`, 28 files** | **3,500,115** | **2,254,959** |

"Before" is `watch-2.md`'s step 7 to the byte, rebuilt here. The trial's figure there was 2,317,047; this is 62,088 less, the core's lines.
Both apps: `org.vulti.blood.watch`, ad hoc, no team. `--check` on the cut app: "every one of the 49 keys the watch's 15 Swift files need is shipped, in 11 lists, with the whole list's value".

| Language | Entries, whole | kept | Bytes, whole | **cut** | with `--keep-ready`: entries | bytes |
|---|--:|--:|--:|--:|--:|--:|
| de | 1,665 | 49 | 127,854 | 3,314 | 180 | 9,449 |
| en (plural forms only) | 63 | 0 | 7,504 | 3 | 9 | 715 |
| es | 1,665 | 49 | 125,560 | 3,171 | 180 | 9,502 |
| fr | 1,665 | 49 | 129,014 | 3,137 | 180 | 9,447 |
| it | 1,665 | 49 | 124,408 | 3,225 | 180 | 9,421 |
| ja | 1,665 | 49 | 143,921 | 3,876 | 180 | 10,205 |
| ko | 1,665 | 49 | 131,108 | 3,416 | 180 | 9,331 |
| nl | 1,665 | 49 | 123,441 | 3,154 | 180 | 9,188 |
| pl | 1,665 | 49 | 125,343 | 3,218 | 180 | 9,635 |
| pt-BR | 1,665 | 49 | 123,799 | 3,189 | 180 | 9,389 |
| zh-Hans | 1,665 | 49 | 115,887 | 2,980 | 180 | 8,647 |
| **all** | | | **1,277,839** | **32,683** | | 94,929 |

`en.json` is still shipped, as `{}`: the app reads it at start and an absent file reads the same, but I removed entries, not files.

## 4. Proof that nothing a person sees changed

### The screens, in every language

**Which states.** The app itself has no switch for pictures or tests. `scripts/shots/watch.sh` patches `WatchModel.init` in a throwaway copy to read `VULTI_SHOT`
and shows four states (ask, ready, unlocked, code); the baseline helper used a fifth (add). The model can be in more than that, so I listed every state that puts
different text or a different sign on the screen and gave the same patch a case for each (`watch-4/demo-patch.py`, applied to the copy for one build and reverted):

| State | What it shows | How the demo reaches it |
|---|---|---|
| add | "Add on your iPhone" | nothing helped |
| ask | "Help {0} unlock?", two buttons | `joining = .ask` |
| ready | "Ready" | a vault helped, connected |
| unlocked, code | "Unlocked", "Code sent" | the app's own `event(.unlocked)`, `event(.code)` |
| open | "Open Vulti on {0}" | helped, not connected |
| other | the same with "Other device" as the name | the phone's name is `DeviceNames.fallback` |
| passcode | "Set a passcode" | `noPasscode = true` |
| done | "Added" | `joining = .done` |
| failed-denied, failed-save, failed-again | "Not added", "Couldn't save", "Try again on {0}" | the app's own `joined(error)` with each kind of error |
| far, epoch, locked | "Too far from {0}", "Add again on {0}", "Watch locked" | the app's own `event(.refused(reason))` |
| stop | "Stop helping {0}?", two buttons | `stopping` starts true |

16 states. Where the app has a function that makes the line (`event`, `joined`), the demo calls that function, so the `tr` that runs is the app's own; the three timers that
take a line away again are skipped in the demo so that the picture does not depend on when it is taken. (The script's own demo writes `helped = "Unlocked"` as plain English; mine goes through `tr`.)
Not pictured: `.adding` (a spinner that moves, no text), and "your iPhone", which no reachable screen shows (the line that would hold it is replaced by "Add on your iPhone" when nothing is helped).

**Which builds.** One build of the patched copy with the cut lists as the step made them (`--check` passes on it; the tool gives the same 49 keys with the demo patch in).
Its twin for the whole lists is the same `.app` with `words/` replaced by `i18n/words` and signed again: the two differ in the lists and nothing else.
Then, without any patch, the two real builds of section 3 as they start (state `launch`: the simulator has no passcode, so the real app shows "Set a passcode").

**How.** `watch/shots-words-local.sh <udid> <out> <whole.app> <cut.app> [states]`: for each of en, de, es, fr, it, ja, ko, nl, pl, pt-BR, zh-Hans it installs the whole app,
launches each state with `-AppleLanguages (<language>)`, takes the picture when two shots a second apart are the same file, then the same with the cut app.
A simulator of my own, headless. `watch/same-screens-local.py <whole> <cut>` compares each pair pixel by pixel and exits 1 on any difference outside the clock's box
(the top right corner, 280,28..415,74 of 416x496) or a missing picture.

| | Pictures | Pairs | The same in every pixel | The same outside the clock | Different |
|---|--:|--:|--:|--:|--:|
| Demo build, 16 states x 11 languages | 352 | 176 | 0 | **176** | **0** |
| The real builds as they start, 11 languages | 22 | 11 | **11** | 0 | **0** |
| **all** | **374** | **187** | 11 | 176 | **0** |

`shots: 352 pictures, 0 not as wanted` and `shots: 22 pictures, 0 not as wanted` (every picture stood still, the app was running each time); the comparer's exit is 0 for both.
The two pictures of a demo pair are about two minutes apart, so each differs in the clock: **every differing pixel of all 176 lies in 297,39..384,63**, well inside the box left out
(280,28..415,74; `watch-2.md` found 299,39..383,63 for the clock). The real app's pairs happened to fall in the same minute and are the same in every pixel.
Whole output: `watch-4/compare-demo.txt`, `compare-real.txt`.

**Can this comparison see a language at all?** Yes: of each state's 11 pictures (whole lists, clock left out) 11 are different from each other in 13 states and in the real app's start,
10 in three states (`ready`, `unlocked`, `code`: two languages draw the same there; none of them is the English picture). No language shows any state as English does.
And section 5 shows it fail.

**What the mask could hide:** a change only inside the clock's corner. The app's text is centred on the screen and no line of it reaches that corner in any of the 374 pictures' differences;
the lookup comparison below does not depend on pixels.

### The lookup itself, for every kept key (not only what a screen shows)

The pictures show 16 of the 49 texts. They cannot show the five accessibility labels, "your iPhone", or the 27 entries no screen has. `watch/words-same-local.sh <checkout> <app>` compiles the app's own
`Words.swift` with `watch/WordsSame-local.swift` for the Mac and prints, for each of the 49 keys in English and the ten languages, what `tr` (with two values), `say`
and `trn` (seven counts) give, once from the whole lists and once from the built app's own `words/` and `core.json`:

```
words-same: 49 keys, 539 lines, 450 of them not the English text        (twice)
words-same: the same, 539 lines (whole lists against .../app-trim/VultiWatch.app)
```

(The 40 lines of the ten languages that are the English text: `Apple Watch`, `Wi-Fi`, `Secure Enclave` and the like, where the translation is the same word, in both runs alike.)
This runs on the Mac, not in the watch simulator: it is the same Swift file and the same JSON, not the same process.

## 5. The deliberately broken copy

**One needed entry removed from a built app.** `Too far from {0}` taken out of `words/de.json` of a copy of the demo build (`Zu weit entfernt von {0}`), signed again:

```
$ python3 watch/words-watch-local.py <copy> --check app-broken/VultiWatch.app
words: CHECK FAILED: the lists that are shipped are not what the watch's Swift needs:
  de: 'Too far from {0}' is not shipped; the watch would show it in English (apple/Watch/WatchModel.swift:180: tr(...))
exit 1
$ watch/words-same-local.sh <copy> app-broken/VultiWatch.app
words-same: DIFFERENT in 1 lines; the first, as shipped:
> ["de","Too far from {0}","Too far from A","Too far from {0}", ...]
exit 1
```

And on the screen: the broken app in German, state `far`, reads **"Too far from iPhone"** where the whole lists give "Zu weit entfernt von iPhone"
(`watch-4/pictures/broken-cut-de-far.png`, `broken-whole-de-far.png`); a state that does not use the entry is unchanged:

```
$ python3 watch/same-screens-local.py bk/whole bk/cut --all
de-far.png: DIFFERENT: 11592 pixels in 47,139..367,363 of 416x496
de-ready.png: same
2 pairs: 1 the same in every pixel, 0 the same outside the clock, 1 DIFFERENT
exit 1
```

**A text missing from a language's whole list** (`Watch locked` out of `pl.json`, in a scratch copy): the step stops, exit 1, and the lists that were there are untouched (same checksum before and after):

```
words: STOPPED, nothing written: a language lacks what the watch needs:
  pl: 'Watch locked' is missing (apple/Watch/WatchModel.swift:182: tr(...))
```

**A key the tool cannot know** (`func probe(_ k: String) -> String { tr(k) }` added to `WatchHome.swift` in the scratch copy): exit 3,
``apple/Watch/WatchHome.swift:126: `tr(...)` whose key is not one plain string literal``.

**`--self-test`: 16 of 16** (`watch-4/self-test.txt`): six kinds of lookup it cannot resolve, five kinds of bad list, three kinds of bad shipped lists, and two inputs that must pass and do.

## Errors met, whole

- My demo patch as first written: `error: member 'unlocked(asker:)' expects argument of type 'UInt8'` (and the same for `code`); mended, `event(.unlocked(asker: 1))`.
- `watch/words-same-local.sh` as first written had a compiler flag that does not exist; mended before its first good run.
- No build of the app failed but the two that were meant to.

## What I did not do

- **The patched `watch/drop-in-local.sh` was not run whole** (it builds the Blood library and would rewrite `bindings/blood`). I ran the line it adds, `--apply`, on the copy, twice.
- **No script phase in the Xcode target**: the lists are cut at drop-in time and checked after a build by `--check`, which someone has to run.
- **The cloud's `watch/drop-in.sh` is not patched**, and nothing here ran on Linux. The tool is plain Python 3 and should run there; `words-same` and the pictures need a Mac.
- **No real watch, no `arm64_32`, no device build**: the simulator's arm64 Release build only. The resources are the same files on any of them.
- **The pictures are of a demo build** (the shot script's way), apart from the real app's first screen. The demo's states are set, not reached by a phone asking: no vault, no pairing, no unlock was done.
- **Accessibility labels were not read off the screen** (no VoiceOver run); they are covered by the lookup comparison only.
- **Dynamic Type, other watch sizes, right-to-left**: one size (46 mm), the default text size. The app ships no right-to-left language.
- `core.json` (3,319 bytes) is still shipped whole, though the watch cannot use it; `en.json` is shipped empty. The InfoPlist strings of the ten languages are untouched.
- The `@available(unavailable)` check of `say` was done by hand in the copy; it is not in a script.
- The translations themselves were not judged (the lists say they are machine-made); only that the watch shows the same ones as before.
- I did not rebuild or touch the iPhone target, `/Users/dev/Dev/Vulti/vulti-watch`, or anyone else's simulator.

## Files

New in this repository (untracked, nothing committed; no tracked file edited):
`watch/words-watch-local.py` (the step), `watch/words-same-local.sh` and `watch/WordsSame-local.swift` (the run-time comparison), `watch/shots-words-local.sh`, `watch/same-screens-local.py`; this report;
`reports/handoff/ios/watch-4/`: `words-watch.json` (the manifest), `words/` (the 11 cut lists), `drop-in-local.patch`, `drop-in-local-after-watch-2.patch`, `demo-patch.py`,
`self-test.txt`, `compare-demo.txt`, `compare-real.txt`, `compare-broken.txt`, `pictures/` (27 of the 378: de, ja, pl in four states from both builds, the broken pair, one of the real app). All 374 are in scratch.

Outside: **`/Users/dev/Dev/Vulti/vulti-watch-words`** (new, 17 MB): a copy of `apple/`, `i18n/`, `scripts/` and `bindings/blood/` of `/Users/dev/Dev/Vulti/vulti-watch` (not the 1.1 GB of other bindings, no `.git`),
with `--apply` done: `bindings/blood/words/`, `words-watch.json`, and the two project files changed for the watch target. Its Swift is byte for byte the checkout's again.
`/Users/dev/Dev/Vulti/vulti-watch` itself: read only, nothing changed.
Scratch: `/private/tmp/claude-501/s/190793729218/scratchpad/watch4/` (`build-*`, `app-full`, `app-trim`, `app-shot-full`, `app-shot-trim`, `app-broken`, `shots/`, `shots-real/`, `same/`, `broken-src/`, logs).

Simulator: a new one of my own, **"BloodIOS-watch-words"** 91695C8B-22FD-4FEB-80F3-A59AD37BF810 (Apple Watch Series 12 46mm, watchOS 27.2), booted with `simctl boot`, shut down at the end, not deleted.
Simulator.app was never opened. "BloodIOS-watch", "BloodIOS-pair-phone", the booted iPhones and every other simulator were not touched.
