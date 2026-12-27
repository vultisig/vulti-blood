# The bundle with packed translations, on a Mac (queue entry 97)

2026-12-27, Apple silicon, macOS 26.6. vulti-blood main `274ccd4a` in a renamed scratch copy ("Vulti Blood Pull", `org.vulti.blood.pull`), toolkit `93b6799b`, Blood 0.0.23. Made-up vault. Not committed. Made in scratch only, not for the owner.

## Outcome

- **`mac/ui-shell/bundle.sh --screens` works as it is: exit 0, all its own checks "yes", nothing to mend.**
- **The bundle is 16,609,547 bytes in 8 files, 1,011,349 less than entry 90's 17,620,896 (-5.7 %).**
- **The words are on screen in German and Japanese, out of `words.pack`**: locked home, open vault, the Files list and Settings, with plurals. English is what the rounds of entry 94 ran in.
- **One language loads in 224 to 248 µs from the pack, 263 to 286 from JSON.** English, which stays JSON: 50 µs.

## Size

| File | Entry 90 | Now |
|---|--:|--:|
| `vulti-blood` | 15,618,912 | 15,684,688 |
| `vulti-mcp` | 355,216 | 355,216 |
| `vulti-native-host` | 338,352 | 338,352 |
| ten languages as JSON | 1,292,540 | |
| `words.pack` | | 217,540 |
| `words/en.json` | 7,504 | 7,504 |
| `CodeResources`, `Info.plist`, `PkgInfo` | 8,372 | 6,247 |
| **All** | **17,620,896** | **16,609,547** |

The translations went from 1,292,540 to 217,540 bytes (-83 %). The program is 65,776 larger; main moved on between the two, so not all of that is the reader of the pack. The words are the present ones of the app's repository, read only, as for entry 90. The JSON column for the ten is their sum.

## On screen

| | German | Japanese |
|---|---|---|
| Locked home | `i18n-mac/de-home.png` | `i18n-mac/ja-home.png` |
| Settings | `i18n-mac/de-settings.png` | `i18n-mac/ja-settings.png` |
| Every label read out of the window | `i18n-mac/words-de.txt` | `i18n-mac/words-ja.txt` |
| Plural, 3 and 1 in a folder | "3 Objekte", "1 Objekt" | "3件の項目", "1件の項目" |

- No label was left in English in what these screens show, but for names: "Autofill" in German is the translation's own word, "This device" is the test folder's name for the device.
- The Japanese letters come from the system's font; none is missing in the pictures.
- The line under "VULTI" is in the German picture and not in the Japanese one. That is meant: it goes once "How Vulti works" was read (`way_in.blood`), and the copy's settings said so by then.

**How the language was set:** by `AppleLanguages` in the scratch copy's own settings (`org.vulti.blood.pull`), taken away afterwards. No system setting was changed. Not by the argument `-AppleLanguages`: `window FOLDER` takes what follows as scripts.
**What this does not show:** the app ran as `window FOLDER`, with test keys. There the list of languages comes from a file in the folder, `tongue`. My test kit wrote it before the start, with what `host_mac.blood` gives in the real app: the bundle's `Resources` and macOS's list for this program. So the pack, the choice and the drawing are the app's own, while the app's own call for macOS's list was not run.

## Time to load one language

Median of 15, microseconds, load average 9.3 with others at work on the Mac. Words at the commit `3f6bfc16`.

| | JSON | Pack |
|---|--:|--:|
| German | 284 | 236 |
| Spanish | 280 | 234 |
| French | 286 | 246 |
| Italian | 281 | 232 |
| Japanese | 286 | 248 |
| Korean | 282 | 241 |
| Dutch | 263 | 224 |
| Polish | 284 | 245 |
| Portuguese (Brazil) | 278 | 239 |
| Chinese (simplified) | 264 | 230 |
| English | 50 | 110 (not used) |

`checks/i18n/run.sh` on the Mac: exit 0. All 11 languages, 16,020 texts, 1,260 plurals, 43,380 calls agree; with the right-to-left test language 16,053, 1,282 and 43,644. All five broken copies are caught.

## Not run

- Memory for one language: the check measures it only on Linux.
- The other eight languages on screen; a right-to-left one on screen.
- The bundle started as a person starts it, with keychain and Touch ID.

## Files

`i18n-mac/`: `bundle.sh.txt` and `bundle.txt` (the build and its output), `bench.sh` and `check-and-bench.txt`, `lang.sh` with `steps-*.txt` (the pictures), the words and pictures above. The bundle is in SCRATCH/e94/i18n.
