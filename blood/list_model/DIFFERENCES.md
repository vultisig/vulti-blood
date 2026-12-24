# The list model: Kotlin, Swift and the port

What the vault's main list shows is written twice in Vulti, once for
Android and desktop and once for the iPhone and Mac. The two apps are the
specification: **where they give one answer, the port gives it**. Where they
part, this says which side the port takes and why.

- **K** is `android/vault/src/main/java/com/vulti/engine/ListModel.kt`,
  **S** is `apple/Shared/Core/EntryList.swift`; their text rules are `Sites`
  in `PasswordImport.kt` and `QuickTier.swift`. Both unmodified, at the
  commit in `harness-list_model/APPS_COMMIT` (Vulti's branch `harden-apps`),
  built and run by the harness. Java 17, which the desktop app ships (JDK 27
  gives the same counts); macOS 26; English.
- An earlier version was written against the apps before that branch and held
  the port to a rule of its author's. Its answers are kept in
  `vectors/list_model.before.bin`; the test
  `what_changed_since_the_first_rule` names the 46 of 720 that changed, and why.

## What is checked

`blood_answers_as_the_apps_where_they_agree` asks Kotlin, Swift and Blood 5
seeds of 10,000 generated cases and fails when the two apps agree on any part
of an answer, or on which of two rows, files or folders comes first, and Blood
does not:

| Seed | All alike | Blood as Kotlin | as Swift | All differ | **Apps agree, Blood differs** | 2FA by kind |
|---|---|---|---|---|---|---|
| 3340 | 8,492 | 1,214 | 15 | 8 | **0** | 271 |
| 424242 | 8,491 | 1,213 | 11 | 14 | **0** | 271 |
| 1 | 8,496 | 1,222 | 9 | 5 | **0** | 268 |
| 2 | 8,500 | 1,214 | 14 | 9 | **0** | 263 |
| 3 | 8,456 | 1,247 | 24 | 15 | **0** | 258 |

"All differ" is an answer with two causes in it: Blood is with Kotlin on one
and with Swift on the other. 2FA by kind is only in Swift, and
Blood is held to it: 1,325 of the 1,331 are the same, the other 6 are classes
7, 9 and 11 below.

`folders_alike_but_for_case_as_the_apps_where_they_agree` does the same for
folders that differ in one character's case, for every one of the 1,499 sets of
such characters. It found what the generated names had not: "ǅ" goes before
"Ǆ" (and three pairs like it) in both apps, and the port had them the other way.

**The one exception**, checked character by character over all 1,112,064: 41
letters (U+0277, U+027C, U+AB4B, U+AB4C, and 37 first assigned in Unicode 18)
got their other case in Unicode 18. Blood has those tables; the apps' systems
do not yet, so the apps leave the letters as they are. Nothing to change: the
apps will answer the same once their systems have Unicode 18.

## Where the apps differ, and whom the port follows

Counts are from `differences 1200 53759` (harness-list_model): 11,675 cases, of
which **1,462 differ** between Kotlin and Swift (166 of 2,924 with ASCII text
only). The generator prefers awkward text: a count says how often a cause
shows there, not how often a user meets it. A case can count under several.

At the commit before (0740d387) it was 1,793, 512 of them folders alike but for
case in Kotlin's chance order. That class is gone, and two others seem to have
grown: folder order by accents from 801 to 822, by numbers from 77 to 133.
They did not. A list counts under the first place where the two apps part, so a
case tie hid what came after it. Against the port, which had Swift's order of
such ties already, Swift differed in 822 and 133 before as well.

| # | Class | Cases | Kotlin | Swift | Port | Why |
|---|---|---|---|---|---|---|
| 1 | Folder order: other scripts, accents | 822 | "Taxes", "École" | "École", "Taxes" | Kotlin | Swift asks the system for the language's order (`localizedStandardCompare`); Blood has no collation |
| | File order: the same | 363 | | | Kotlin | |
| 2 | Folder order: numbers | 133 | "Year 10", "Year 9" | "Year 9", "Year 10" | Kotlin | the same |
| | File order: numbers | 46 | | | Kotlin | |
| 3 | File order: spaces and punctuation | 59 | "a-b", "a_b" | "a_b", "a-b" | Kotlin | the same |
| 4 | Folder order: one text but for case | 0 | "taxes", "Taxes" | the same | both | see below for rare letters |
| | File order: the same | 52 | by id | "tax", "Tax" | Kotlin | a defined order on both sides; the port's file order is Kotlin's throughout |
| 5 | File type | 124 | "scan.a b" is "A B" | "FILE" | Kotlin | Swift's `pathExtension` refuses a space, "/" and marks of direction |
| 6 | Letter sections; letter of a title | 23; 11 | "ª", "①…", "Ⓐ", "𝐀", "Ǆ" by their compatibility form | "#" | **Swift** | 1,002 characters. Kotlin needs compatibility decomposition, which Blood has not; Swift's are a small table |
| 7 | Row order above U+FFFF | 76 | "😀" before "Ａ" | "Ａ" before "😀" | Kotlin | by UTF-16 unit. Taking Kotlin's row order whole is what makes the promise above hold for every pair |
| 8 | Row order: decomposed accents | 36 | "e◌́clair" before "f" | after "f" | Kotlin | Swift compares after composing; Blood has no normalisation |
| | File order: the same | 10 | | | Kotlin | |
| 9 | Groups: order or heading | 39 | 7 and 8, in headings | | Kotlin | |
| 10 | Groups: rows put together or apart | 2 | "éa" and "e◌́a" are two usernames | one | Kotlin | as 8 |
| 11 | Search; search of files | 20; 5 | `👍` finds "👍🏽", `👩` "👨‍👩‍👧", `❤` "❤️", `e` "e◌́clair" | not found: whole visible characters only | Kotlin | finding is the more useful, and 8 |
| 12 | (in 11) a host's parts | | ".hidden" is searched as "" | as "hidden" | Kotlin | not domains either way |
| 13 | Row order: other letters; site page order | 1; 1 | 7, met another way | | Kotlin | |

In class 4 the apps still part on 328 of the 1,499 sets, none a letter people
name folders with:

- 318 with **Swift**: capitals above U+FFFF (307: "𐐀", "𐐨"), which Kotlin
  compares by halves, and capitals newer than Java 17 (11: "Ꟁ"). Kotlin has
  the capital first there.
- 6 with **Kotlin**: "ı", "ſ", "ς", "µ", "ẛ" are small letters beside "i", "s",
  "σ", "μ", "ṡ"; Swift has them elsewhere in the set.
- 4 with **Kotlin**: "K" and U+212A, "Å" and U+212B, "Ω" and U+2126, "ι" and
  U+1FBE are two folders; Swift's `Set<String>` takes them for one, and lists
  one of the two.

So Blood differs from Kotlin only in class 6 and those 318, and from Swift
in the others; `apps_depart_from_the_rule_only_as_documented` holds that.
The examples are a test too (`the_examples_in_differences_md`).

Worth fixing in the app: `FileTree.folders` in Swift is a `Set<String>`, so of
two folders whose names only look the same one is not listed (the
four pairs above).

## Not compared by the harness

- A missing title is the kind's name in the device's language in Kotlin, the
  core's English name in Swift. The port takes titles from its caller.
- The size's decimal mark ("1.2 MB", "1,2 MB") is the language's in both
  apps. The caller passes it. "FILE" is a word for the caller to translate.
- `mergeRecent`, `isLongList`, `FileTree.named` and `moveTargets` are in the
  Kotlin model; in Swift the first is the core's and the others are in the
  view model and views. The Swift runner has those few expressions copied.
- Swift turns times into `Int64` and would stop on one of 2^63 or more
  *(read, not run)*. The generator stays below 2^62.

## The rule

The same on every device and in every language.

1. **Key** (`Sites.fold`), for titles, usernames and searching: each
   character's own lower case, "İ" as "i" and U+0307, final sigma "ς" as "σ".
2. **Sites** (`Sites.lower`) are one when they are alike with only Latin,
   Greek, Cyrillic, Armenian and full-width letters made lower case.
3. **Order** is by key and UTF-16 unit: title, username, id. Newest, Recently
   changed and Retired: the later time first, then the same. Files and
   folders: by each character's capital's lower case (so "ı" is as "i", "ſ" as
   "s"), then a file's id; of two folders, the one with a small letter first.
4. **Matching** is the key of the query, trimmed, as a part of the key. No
   accents are dropped: "e" does not find "é", on either platform.
5. **Trimming** (`Sites.trim`): Unicode White_Space, U+001C-1F, U+200B, U+FEFF.
   For a title's letter and a second factor's address it is Swift's
   `.whitespaces`, which leaves line breaks.
6. **Digits** are the decimal digits of any script up to U+FFFF: a searched
   number is digits and ` +-().`, four or more; a host of only digits and dots
   is an address.
7. **Labels** are the core's `label_menu`: the built-ins by their exact
   key; the user's own, one whatever the case, by Rust's `to_lowercase`; Other;
   then No label. That is the one place where a sigma can be a final one,
   which takes the tables in `tables.blood`. An own label spelled "Finance"
   (only an import can make one) is not the built-in, in both apps.
8. **Letter**: the first character without accent, case or width, A-Z; "ß",
   "ẞ" S; "ﬁ" F; "Ø", "Æ" and the rest "#".
9. **File type**: what follows the last dot, in full capitals ("ß" is "SS");
   "FILE" if nothing does, or nothing is before the dot. **Size**: B, whole KB,
   MB with one decimal, halves up.

## What Blood's std has for Unicode (0.0.22, Unicode 18 tables)

Has: simple lower and upper case of a character, simple case folding, white
space, alphabetic and alphanumeric, word and grapheme breaks, UTF-8.

Lacks, and what was done instead:

- Cased, Case_Ignorable and capitals of several letters: `tables.blood`,
  written from Rust's std (Unicode 18 too) by the harness's `tables` binary;
- decimal digits: the 37 zeros, in `text.blood`;
- normalisation: "é" and "e◌́" stay two texts; the letters come from a table;
- collation and number-aware order: classes 1 to 3.
