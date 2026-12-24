# The list model: Kotlin against Swift

What the vault's main list shows is written twice in Vulti, once for
Android and desktop and once for the iPhone and Mac. This compares the two,
then defines the one behaviour the Blood port has.

- **K** is `android/vault/src/main/java/com/vulti/engine/ListModel.kt`
  (`Items.kt` beside it). **S** is `apple/Shared/Core/EntryList.swift`
  (`Items.swift` beside it; `QuickTier` is `QuickTier.swift`). **UI** is
  `docs/APP-UI.md`, **SPEC** is `docs/SPEC.md`. All as in the worktree
  `usage-overflow`.
- Every difference below was seen by running both unmodified sources,
  unless it is marked *(read)*: then it is from the source only. The
  examples of parts 1 and 2, the bugs and the file orders are a test
  (`the_examples_in_differences_md` in harness-list_model).
- Counts are from `differences 1200 53759` (harness-list_model): 12,000
  generated cases, English, macOS 26, JDK 27. 331 of them ask for one kind
  of 2FA, which Kotlin does not have, so 11,669 compare Kotlin with Swift.
  The generator prefers awkward text: the counts say how often a cause
  shows there, not how often a user meets it. A case can count under
  several causes.

**Kotlin and Swift differ on 2,564 of 11,669 cases**: 526 of 2,920 with
ASCII text only, 640 of 2,924 with accented Latin, 657 of 2,920 with other
scripts, 741 of 2,905 with text chosen to be hard.

## 1. What is listed, found and offered

| # | Kotlin | Swift | Input that shows it | Documentation | Cases |
|---|---|---|---|---|---|
| 1 | 2FA filter: one-time codes only (K:64) | also a login whose second factor is kept elsewhere (S:55) | a login with "text message to 0400 111 222" and no code; filter 2FA: missing on Android | UI 1001-1003 "or a login whose Other two-factor is set": **Swift** | 19 |
| 2 | search does not look at the second factor (K:139-145) | finds its address or number, a number however spaced (S:194-202) | search `0400111222`: found on Apple only | UI 1014-1015: **Swift** | 80 |
| 3 | notes are searched for items only (K:143) | notes of logins and files too (S:198) | a login with the note "old bank", search `bank` | UI 829-834, 1287 name site, username, label, file name; notes only for items (1498): **Kotlin** | 323 |
| 4 | the filter is offered for a file, a code or an item (K:217) | for a second factor kept elsewhere too (S:62) | a vault whose only 2FA is by text message | UI 1000: **Kotlin**. But then #1's logins cannot be filtered in such a vault; the text looks unfinished | 19 |
| 5 | no 2FA by kind | `TwoFactor` (S:74-131) | - | UI 1008 "(Mac and iPhone)": both right | - |
| 6 | a query of only line breaks is no query (K:132, 278: `trim`, `isBlank`) | it is searched for, and finds nothing (S:189, `.whitespaces`) | search "\n" (a paste) | silent; the rule trims all white space | 97 |
| 7 | a missing title is the kind's name in the device's language (Items.kt:30-36), for sort and letter too | the core's English name (Items.swift:13) | an untitled Wi-Fi item with the app in German: another place and letter | silent. Kotlin sorts by what the row says | 0 in English; Kotlin in German against English: 109 of 4,000 |

## 2. Text: comparing and matching

| # | Kotlin | Swift | Input | Documentation | Cases |
|---|---|---|---|---|---|
| 8 | `<` on strings: UTF-16 units (K:120) | `<` on `String`: code points after canonical composition (S:207-211) | "😀" and "Ａ" (full width): Kotlin 😀 first, Swift Ａ first | silent | 54 |
| 9 | as stored | "e◌́" (two characters) equals "é" | "e◌́clair" and "f": Kotlin éclair first, Swift f first. Also site rows, labels and usernames: one group or two | silent | 30 (order); part of the 38 groups put together or apart |
| 10 | `contains` on UTF-16 units (K:142-144) | `contains` on whole visible characters (S:198-202) | search `👍` in "👍🏽", `👩` in "👨‍👩‍👧", `❤` in "❤️": Kotlin finds, Swift does not | "case-insensitive" only | 16 |
| 11 | "ΟΔΟΣ" in lower case is "οδος" (final sigma) | "οδοσ" | both sort and group "ΟΔΟΣ" and "οδος": Kotlin one group, Swift two. Neither finds "οδοσ…" from "οδος" | SPEC 6.29: labels that differ only in case are one | 13 (text); part of the groups |
| 12 | `trim()`: line breaks and U+001C-1F too, not U+200B | `.whitespaces`: U+200B too, no line break | " bob" with U+200B in front | silent | 2 |
| 13 | label groups match by `equals(ignoreCase)` (K:212), the menu by the core's lower case | both by its own lower case (S:243-270) | see "Bugs" 1 and 2 | SPEC 6.29 | 12 + part of the groups |
| 14 | first letter: compatibility form, marks dropped (K:281-286) | `folding` without case, accents, width (S:362-367) | "ﬁle", "①": see below | UI "folded": silent | 4 + 23 |
| 15 | a host's parts: an empty part counts, ASCII and other *digits* (K:108-112) | empty parts dropped, anything *numeric* (QuickTier:1189-1194) | host ".hidden": searched as "" / "hidden"; host "½.¼" is a number to Swift, searched whole | UI 829: neither is a domain, so silent | part of 16 |

Letters: of all 1,112,064 characters, 1,033 fall under another letter:
1,025 compatibility characters that Kotlin files under a letter and Swift
mostly under "#" (ª º ǆ ʰ ℀ Ⓐ 𝐀), and "ẞ", the Kelvin and Ångström signs
and the ff ligatures go one way or the other. Lower case of one character on
its own is the same on both for every character.

## 3. Files

| # | Kotlin | Swift | Input | Documentation | Cases |
|---|---|---|---|---|---|
| 16 | labels and folders by `CASE_INSENSITIVE_ORDER` (K:420, 462, 509) | by `localizedStandardCompare`, as Finder does (S:574, 595; `moveTargets` in AppModel.swift:2432) | "file10", "file2": Kotlin in that order, Swift 2 before 10 | UI 1256 "by name", 1257 "by label": silent on numbers | 29 files, 103 folders |
| 17 | é after z | é beside e, by the device's language | "École" and "Taxes": Kotlin École last, Swift first | silent | 369 files, 843 folders |
| 18 | `_`, `-` and space by code | by the system's rules | "a-b", "a_b": Kotlin in that order, Swift the other | silent | 91 files |
| 19 | equal but for case: files by id; folders in the hash set's order *(read)* | "tax" before "Tax"; files equal in full keep vault order *(read)* | "Taxes", "taxes" | silent | 56 files, 281 folders |
| 20 | "512 B", "1.0 MB" (K:386-390) | "512 bytes", "1 MB", "Zero bytes", "1,5 MB" by the device's language (S:170-175) | a file of 512 bytes | UI "PDF · 1.2 MB"; K:385 says it is as the Apple apps show it: **Kotlin** nearer | 351 |
| 21 | anything after the last dot (K:374) | `pathExtension`: none if it has a space (S:165-168) | "scan.a b": "A B" / "FILE" | silent | 128 |
| 22 | - | search of files trims as #6 | search "\n" | silent | 71 |

## 4. Shape only (no difference in an answer)

- `siteLogins` takes a host in Kotlin (K:335), a root key in Swift (S:428).
- `mergeRecent`, `isLongList`, `FileTree.named` and `moveTargets` are in the
  Kotlin model; in Swift the first is the core's and the others are in the
  view model and view (AppModel.swift:2392-2432, VaultViews.swift:542). The
  Swift runner has those few expressions copied, not compiled from the app.
- Which rows reach the model (files hidden, notes only when searching) is
  decided in the screens on both sides, not here.
- Swift turns times into `Int64` and would stop on one of 2^63 or more
  (S:420, 430) *(read)*. The generator stays below 2^62.

## Bugs this turned up

1. **Kotlin loses logins from sort Label.** The core's menu holds one label
   of "İx" and "i̇x" (they are equal in lower case) but Kotlin's
   `equals(ignoreCase)` says they differ, so the second is grouped under a
   key that is not in the menu and is never shown (K:212-213). 12 cases.
   Needs two such labels in one vault.
2. **Swift puts such a login under No label.** Labels "ΟΔΟΣ" and "οδος": the
   core's lower case has the final sigma, Swift's has not, so the one the
   menu dropped is not found (S:243-247, 268-270). Kotlin joins them.
3. **Kotlin's sort Label joins "ı" with "i"** and "ſ" with "s", which the
   core keeps as two labels; the second is then under the first's heading.
4. **Android's 2FA filter and search** miss what the documentation says
   (#1, #2), and **Apple's search** finds logins by notes, which it does not
   say (#3).
5. **Item search on Apple in Greek capitals.** The core's search text has the
   final sigma, Swift's query has not: "ΟΔΟΣ" does not find a note titled
   "ΟΔΟΣ". Kotlin does.

## Which platform text calls they use

- Kotlin: `String.lowercase()`/`uppercase()` (root locale, full mappings),
  `compareTo`, `contains`, `startsWith(ignoreCase)`, `equals(ignoreCase)`,
  `CASE_INSENSITIVE_ORDER` (each UTF-16 unit, upper then lower), `trim`,
  `isBlank`, `Char.isDigit`, `java.text.Normalizer` NFKD, `Regex \p{M}`,
  `String.format(Locale.US)`. None depends on the device's language.
- Swift: `lowercased()`, `uppercased()`, `<`, `==`, `contains`, `hasPrefix`,
  `split`, `trimmingCharacters(in: .whitespaces)`, `Character.isNumber`,
  `folding(options:locale: nil)`, `NSString.pathExtension`, and two that
  follow the device's language: `localizedStandardCompare` and
  `ByteCountFormatter`. (Both translate the words "FILE" and "No label".)
  The same 4,000 cases in Swedish differ from English
  in 247, in Turkish 180, in German 173 (sizes in all three: 173).

## The rule

One rule, the same on every device and in every language, from what Blood
has. Where the documentation decides (#1-#4, #20), it is followed.

1. **Key.** A text's key is each character's own lower case (Unicode's
   simple mapping), "İ" as "i" and U+0307 as both platforms have it, and
   final sigma "ς" as "σ". Two texts are the same (label, username, site)
   when their keys are.
2. **Order** is by key, code point by code point. Name order: title,
   username, id (the id as it is). Newest, Recently changed and Retired:
   the later time first, then name order. Files and folders: key, then id
   or the path itself. So "file10" is before "file2", and "é" after "z".
3. **Matching** is the key of the query, trimmed, as a part of the key.
   No accents are dropped: "e" does not find "é", as on both platforms.
4. **Trimming** and "blank" are Unicode White_Space.
5. **Digits** are 0-9: a searched number is digits and ` +-().`, four digits
   or more; a host of only digits and dots is an address.
6. **Labels**: the built-ins in the core's order, the user's own by key
   (first spelling kept), Other, then No label. Every row is in a group.
7. **Letter**: the first character after trimming; A-Z; an accented Latin
   letter (U+00C0-024F, U+1E00-1EFF) and a full-width one by its base letter
   (Kotlin's answer for these: "ß" is under S, "Ø" and "Æ" have none);
   "#" for anything else.
8. **File type** is what follows the last dot, in capitals one character at a
   time; "FILE" if nothing does, or nothing is before the dot. **Size**: B,
   whole KB, MB with one decimal, halves up, always a point.
9. **Titles** are the ones the caller passes (the core's), so #7 is the
   caller's choice.

How often each platform departs from it:

| Cause | Kotlin (of 11,669) | Swift (of 12,000) |
|---|---|---|
| any | 370 | 2,460 |
| 2FA filter; second factor in search | 19; 80 | 0; 0 |
| notes of logins and files searched | 0 | 328 |
| filter offered for a second factor alone | 0 | 19 |
| query of line breaks (list; files) | 0; 0 | 102; most of 73 |
| row order above U+FFFF; decomposed accents; other | 67; 0; 2 | 0; 34; 15 |
| groups: put together or apart; order or heading; a row lost | 25; 25; 12 | 28; 18; 0 |
| groups: only the hidden key (final sigma) | 64 | 42 |
| search, other text matching | 3 + 2 (files) | 19 |
| letter (text; sections) | 3; 18 | 3; 24 |
| file order (accents; marks; numbers; case; punctuation) | 28; 0; 0; 0; 0 | 366; 11; 29; 56; 91 |
| folder order (accents; numbers; case) | 0; 0; 3 | 843; 103; 281 |
| file size words; file type | 0; 0 | 351; 128 |

By script, any cause: Kotlin 34 ASCII, 27 Latin, 96 other scripts, 213 hard;
Swift 507, 622, 657, 674. Kotlin's 34 on ASCII are the 2FA filter and search
alone: for ASCII text its order is the rule's.

What a user would notice if both apps took the rule: Finder-like order of
files and folders goes on Apple (#16-#18); that needs collation, which Blood
does not have, or the app sorting that one list itself.

## What Blood's std has for Unicode (0.0.22, Unicode 18 tables)

Has: simple lower, upper and title case of a character, simple case folding
(`fold_char`, `eq_fold`), white space, alphabetic and alphanumeric, word and
grapheme breaks, display width, UTF-8 decoding and checking.

Lacks, and what was done instead:

- normalisation (NFC, NFD, NFKC, NFKD; one private form inside its IDNA):
  so "é" and "e◌́" stay two texts (names of files made on a Mac can be the
  second), and the letters come from a table in the port;
- full case mapping (İ, ß, ligatures) and final sigma: rule 1;
- combining-class or general-category lookups (`\p{M}`);
- a numeric or decimal-digit property: rule 5;
- any collation, language tailoring or number-aware comparison: rule 2.
