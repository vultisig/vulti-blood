# Phase 5, first slice: Vulti's Mac app over Blood logic

Date: 2026-12-24. Blood 0.0.22, Xcode 27.2, macOS 26.6, arm64. The app is the
branch `blood-mac-slice` of Vulti (from 0740d38, five local commits, not
pushed). The Blood is the committed modules of `64a9449`. **The app was built,
not launched** (see "Launch").

## Answer

The Mac app builds with a switch, `VULTI_BLOOD`, off by default.

- **Off**: the app is the one from before. All 55 sections of code and data of
  the program are byte for byte those of a build of 0740d38 (symbol tables
  left out: they hold the build folder's name).
- **On**: the seven parts below run in Blood, on Apple silicon. An Intel or
  universal build works too, and its Intel half has no Blood in it.

## What is wired

| Call | Where in the app | Blood |
|---|---|---|
| the list: rows, search, filter, sort, letter sections, Recent, label and username groups | `VaultList` | `list_model.view` |
| a site's logins | `SitePage` | `list_model.site` |
| devices not seen for 30 days | `AppModel.lostDevices` | `behind.unseen_devices` |
| password health, breach prefixes | `HealthModel` | `health.analyze_with_usage`, `breach_prefixes` |
| the login page that is stored and shown | `EntryList.loginPage` | `login_page.normalize` |
| one-time codes on screen | `TotpRow`, `TotpCardRow` | `totp.code_at` |
| the form's generator and its strength line | `EntryForm` | `genpass` |

Compared but not wired: `openSiteUrl`, `itemTitle`, `itemSearchText`, the
list's menu choices (they ask about two other sets of entries, so they would
cost two more calls). Not compared or wired: the file explorer. Swift orders
files as Finder does, by the device's language; Blood orders by key.

Codes are still made by Rust in AutoFill, the browser, agents and the locked
quick store, and passwords for agents too.

If a call fails, the app logs the function's name and a number and uses the old
path. So the old code stays; nothing was deleted.

## Proof

`VultiHarness --blood`: a fixed corpus and seeded random cases, the same input
through both paths. It ran against two cores, because the Blood modules are
ports of the `harden-*` branches, which are **not merged** into this branch:

- the app's own core (0740d38);
- the same with `harden-login_page`, `-health`, `-totp`, `-item` and `-genpass`
  applied, in a scratch copy.

| Call | Cases | Apart, hardened core | Apart, the app's core |
|---|---|---|---|
| devices not seen | 20,046 | 0 | 0 |
| `normalizeLoginUrl` | 21,714 | 0 | 68 |
| `openSiteUrl` | 20,902 | 0 | 631 |
| `totpCode` (with RFC 6238's 18) | 20,044 | 0 | 0 |
| `passwordStrength`, every style | 1,024 | 0 | 0 |
| breach prefixes | 1,501 | 0 | 0 |
| password health | 1,501 | 0 | 1,341 |
| the same without "weak" and the order | 1,501 | 0 | 0 |
| `itemTitle`, `itemSearchText` | 10,000 each | 0 | 1,121 and 60 |
| list rows, Recent, Recent first, menus, site pages | 4,000 each | 0 | 0 |
| letter sections | 254 | 0 | 0 |
| groups, whole and cut to the first rows | 1,381 each | 0 | 0 |

- Generated passwords cannot be equal. 24,000 have the core's shape for their
  style, and all 2,048 words are the core's.
- 64 blocks on many threads, 3,200 rounds: the same answers. No call failed.
- The app's existing tests pass with the switch on: `--behind` (4 checks),
  `--list` (114), `--long-list` (34), `--health` (30).
- **Limits.** "Devices not seen" was compared for what the app can hold: device
  ids 1 to 3, each once, in order. The Rust takes any. List vaults never give a
  file or an item a second factor, as the app does not.

**The list is not equal for awkward text.** A second list run uses accents
stored as two characters, joined emoji, invisible spaces and Greek final sigma.
On such text the Android and Mac apps differ too, and Blood takes Android's
side (`blood/list_model/DIFFERENCES.md`, classes 7, 8, 11 and 12). The same
counts with both cores:

| Awkward text, apart | List model of `a7ebfdc` (app's core) | Now |
|---|---|---|
| rows | 297 of 4,000 | 314 of 4,000 |
| letter sections | 16 of 218 | 0 of 211 |
| groups | 2 of 1,191 | 0 of 1,125 |
| site pages | 9 of 3,703 | 12 of 3,686 |

Of the 314, 267 are the same rows in another order and 47 are searches (for
"e", "é" or ".") that find other rows. A third run is the same without an accent on its own, "Ａ",
"ﬁle", ".hidden" and "½.¼": **0 of 4,000 apart**, so these explain all of it.
The counts are fixed in the test, so a new difference fails it.

**What a user would see change today**, with the unmerged core: another order in
Password health, some passwords newly weak or no longer weak, other times in
the weak line, and login pages stored without session ids. Merging the
`harden-*` branches first would remove all of that.

## Packaging

- **One library, not many.** Every Blood archive holds the runtime, so two in
  one program collide. `--rt-prefix` for each would link, with seven runtimes.
  Blood also refuses a call to a dependency's `@export`. So
  `scripts/build-apple.sh` puts the committed sources of the seven modules in
  one package, unchanged, and builds that: 49 functions, one runtime.
- **macOS 14 builds.** `MACOSX_DEPLOYMENT_TARGET=14.0` with `--target
  macos-arm64`; every object and the app say 14.0. The scout said 15 only:
  that is Blood's default and what it supports, not a hard limit. **It has not
  been run on macOS 14.**
- **Intel: no.** `--emit staticlib` is refused for it, and `--emit cdylib
  --target macos-x64` crashes the compiler.
- Two builds from two commits with the same modules gave the same bytes.
- The library calls `__ulock_wait` and `__ulock_wake`, which Apple does not
  document. That matters for the App Store, not for a notarised download.

```sh
scripts/build-apple.sh --into <vulti checkout>     # library (not in git) and bindings (in git)
cd <vulti checkout>/apple && xcodebuild -project Vulti.xcodeproj -scheme Vulti \
    -configuration Release CODE_SIGNING_ALLOWED=NO VULTI_BLOOD=YES build
```

## Measurements

Release, unsigned, arm64.

| | Off | On | Added |
|---|---|---|---|
| program | 59,417,368 | 61,396,024 | 1,978,656 (3.3%) |
| program without symbols | 43,109,064 | 44,560,584 | 1,451,520 |
| app folder | 73,220 KB | 75,152 KB | 1,932 KB |

In the program, by the linker's map: library 1,011,509 bytes, generated
bindings 254,689, adapters 37,425. The archive is 2,445,384 bytes. (The map is
of the build before the list model changed; the table is of this one.)

Times in ms on a made-up vault of 5,000, each the median of nine processes.
"First" is a call's first in its process; the calls ran in this order, so only
the first row has a cold runtime. "Again" is the middle of nine more. Blood's
times include the adapter: framing the vault and building Swift's rows. The
Mac was busy (load about 10).

| Call | Blood first | Old first | Blood again | Old again |
|---|---|---|---|---|
| list, sort Name | 8.1 | 27.4 | 7.2 | 27.7 |
| list, search "bank" | 3.8 | 14.2 | 3.6 | 13.8 |
| list, Recently changed | 5.7 | 5.9 | 4.8 | 5.8 |
| list, Label | 6.1 | 8.3 | 6.2 | 8.0 |
| list, Username | 7.8 | 24.9 | 7.8 | 24.6 |
| **site page** | **2.6** | **0.9** | **2.7** | **0.9** |
| password health | 39 | 102 | 40 | 100 |
| **breach prefixes** | **6.3** | **5.1** | **6.2** | **4.9** |
| devices, login page, code, generator, strength | under 0.02 | under 0.04 | under 0.002 | under 0.03 |

The site page is slower because the whole vault is framed for a few rows, and
SwiftUI asks for it several times a redraw. Sites' registrable domains were
looked up beforehand, on both sides, by the Rust core: Blood has no public
suffix list.

| Lines | |
|---|---|
| Swift list logic not used with the switch on (kept as the fallback) | 128 |
| adapters (`apple/Blood`) | 307 |
| added at call sites | 77 |
| generated Swift, with the 430-line runtime | 2,157 |
| Blood of the seven modules, without tests | 11,898 |
| tests and timing in the harness | 510 |

So this slice adds far more Swift than it retires. It would pay only where
Blood replaces the Rust and the Kotlin copy as well.

## Secrets

Passwords (health) and one-time-code keys are written into memory the adapter
owns. It is wiped when the call is over, and so is the output buffer. Notes,
code keys, files and old passwords are not sent to health, only whether there
is one. The list gets no password, but does get usernames and, in a search,
items' notes.

Not wipeable from Swift: the `String`s the vault is held in, the copies
`withUTF8` may make, the generated password and the code once they are
`String`s, and UniFFI's copies. No memory scan was done for this slice.

## Launch

Not done. The app has no setting for a test folder, and an unsigned build uses
the real `~/Library/Application Support/Vulti` and the real `org.vulti.mac`
keychain items. It also rewrites the browsers' native-messaging files to point
at itself. For a person, **in a separate macOS account with no Vulti in it**
(not tried):

```sh
ditto /Users/dev/Dev/Vulti/vulti-blood/target/m-slice/dd-on/Build/Products/Release/Vulti.app /Users/Shared/VultiBlood.app
# then, logged in to the other account:
open /Users/Shared/VultiBlood.app
```

To check by hand: the list under each sort, a search, a folded label group,
Show more, a site page, Password health, a code counting down, the generator,
and `[vulti] ... blood:` on stderr, which must not appear.

## Blocked by Blood 0.0.22

1. Intel: no static library, and the compiler crashes on the shared one.
2. macOS 14 builds, but Blood does not support it.
3. No export from a dependency, hence the package made by the script.

## Open

- The rest of the vault list still in Rust or Swift: item titles, sites, menus,
  files.

## The generator (`bindgen/`)

New: five schemas (`behind`, `list_model`, `health`, `totp`, `item`), fields
that are a bit of a flags byte, a result's constant first byte, `room` for the
first buffer, `--rt-prefix` and `--condition`. `run-tests.sh` passes: 6,315 or
6,316 checks in each of six runs, 0 failed. The five new schemas are tested
only through Swift; no Kotlin was built from them. `behind` has one of its five
functions called by the app, `list_model` two of five.

A field added inside a frame does not show in the C signatures, which is all
`vbgen check` compares. So `build-apple.sh` now also runs the golden vectors of
the commit it builds through the generated Swift (`bindgen/check-vectors.sh`):
11,725 cases of 48 functions, all right; the 49th draws its own random bytes and
has none. With the list model's old schema the build fails: 68 cases of `text`
whose input the schema does not take.
