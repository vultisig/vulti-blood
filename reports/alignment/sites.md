# Sites: one rule, in the Rust core

2026-12-25. Branch `align-sites` from `a7ca1a97b93688b1f6fb58f0555b00f96259a6dc`, not pushed. The code is
`crates/vulti-core/src/sites.rs`, exported by `crates/vulti-ffi/src/sites.rs`; the comparison is `harness/sites/` here.

## State

- The core has the whole rule. Both app families call it through the names they had (`Sites.*` in Swift; `siteToHost`,
  `shownSite`, … in Kotlin), behind a build switch.
- **Release builds still run the old Swift and Kotlin.** The switch is on in Apple Debug builds, Android debug builds and the
  desktop's tests; off in Release, `profile` and the packaged desktop app. Turning it on for a release is a decision still to
  make. Until then the `evil.com` fault below is in the released behaviour.
- `align-sites-delete` removes the old code and the switch.

## The rule

Address to host (`clean`), as a browser reads it:

1. White space at the ends goes (Unicode's spaces, the ASCII separators, U+200B, U+FEFF); then lower case, letter by letter.
2. `://` ends a scheme only when it comes before the first `/`, `?` or `#`.
3. The host ends at the first `/`, `?` or `#`.
4. What is before the last `@` goes, unless there is a backslash: a browser takes that for a slash, so the text is left whole
   and is no host.
5. `:` and digits at the end are a port, after `]` or when it is the only colon. White space beside the host goes.

Cleaning twice is cleaning once.

| function | what it gives |
|---|---|
| `normalize_host` | a page's host to its site: IP addresses whole (every form a browser reads), the 12 shared-hosting domains split by customer, else the registrable domain. Moved, not changed. |
| `lookup` | the site of an address: `clean`, `normalize_host` |
| `typed_host` | the whole host of an address, when it has a site, without one trailing dot |
| `site_of_login` | the site of a host **already stored**: every trailing dot dropped, then `normalize_host`. Never for a page. |
| `without_www`, `to_store` | `www.` goes only when the site is the same without it |
| `labels` | what a list shows (the site), searches (its first label) and groups by |
| `query` | what Get looks up: a bare name in lower case, else `typed_host` |
| `from_text` | the first http(s) address in a shared text that names a host |

`login_page.rs` had a second reader of IPv4 numbers; it is gone and uses this one.

`isBareName` and `fullSite` stay in the apps: one-liners that differ between them (37,408 of the 130,096 odd addresses).
`trim`, `lower`, `fold` and `isSpace` stay native too: they run per row and per key press, and the three compared equal the
core's (below).

## Compared four ways

`fourway 1500000 7`: Swift and Kotlin cut unchanged from the base commit, the core, and Node's URL parser. 2,742,160 texts:
130,096 odd addresses, 1,500,000 random ones, and every Unicode character inside a short text (1,112,064).
**Undecided differences: 0. Cases where the core gives another site than the browser: 0**, apart from a number alone (`163`,
17,339 cases), which docs/SPEC.md 6.7 keeps as a name a person types.

The site of an address (`lookup`):

| texts | same as both apps | apps agree, core differs | apps differ: core as Kotlin | as Swift | as neither |
|---|---|---|---|---|---|
| odd, 130,096 | 117,397 | 4,177 | 82 | 8,426 | 14 |
| random, 1,500,000 | 1,150,793 | 58,117 | 3,007 | 287,600 | 483 |
| characters, 1,112,064 | 1,112,062 | 0 | 0 | 2 | 0 |

`normalize_host`, `trim` and `lower` are the same in all. `fold` differs from Swift only on 280 random texts, and on 115 characters
newer than one app's Unicode tables.

The random addresses are made to be nasty; these are not rates to expect in a vault. `lookup` and `typed_host` counts are over
all 2,742,160 texts. A text with several reasons is counted under the first.

| # | decided difference | example | before | now | why | `lookup` | `typed_host` (Kotlin only) |
|---|---|---|---|---|---|---|---|
| 1 | a scheme only before the path | `bank.com/?next=https://evil.com` | both: `evil.com` | `bank.com` | browser | 54,670 | 54,353 |
| 2 | a backslash before an `@` | `https://evil.com\@bank.com` | both: `bank.com` | none | a browser opens evil.com | 10,066 | 9,984 |
| 3 | spaces beside the host | `https:// bank.com /x` | none, or by app | `bank.com` | needed so cleaning twice is cleaning once | 13,516 | 46,454 |
| 4 | more than one trailing dot, typed or a page | `bank.com..` | Kotlin: `bank.com` | none | another host to a browser | 132,596 | 132,596 |
| 5 | no port of digits after the colon | `bank.com:abc` | Kotlin: `bank.com` | none | browsers refuse it | 109,497 | 109,497 |
| 6 | several colons, no IPv6 address | `::1..` | Kotlin: `::1` | none | browsers refuse it | 4,275 | 4,153 |
| 7 | `[` without `]` | `[::1` | Kotlin: `::1` | none | browsers refuse it | 3,860 | 3,860 |
| 8 | text after `]` | `[::1]x` | Kotlin: `::1` | none | browsers refuse it | 11,244 | 11,255 |
| 9 | the Kelvin sign | `Kiosk.com` with U+212A | Kotlin: `kiosk.com` | none | decision 3: no Unicode hosts for now | 7,628 | 7,628 |
| 10 | white space only one app knows (U+200B, U+FEFF, U+0085) | `bank.com` + U+FEFF | Kotlin: none | `bank.com` | Swift's list, which the import has in both | 14,556 | 19,719 |

And in what is stored, shown and searched:

| # | decided difference | example | before | now | count |
|---|---|---|---|---|---|
| 11 | `www.` kept where the site differs without it | `www.gov.uk` | both stored `gov.uk`, never found on its own page | `www.gov.uk` | `to_store` 38,469 |
| 12 | a stored host's trailing dots | `bank.com..` | listed as `bank.com..` | `bank.com` | `name` 27,068 |
| 13 | dots before the name | `.bank.com` | Kotlin: no name | `bank` | `name` 24,295 |
| 14 | digits of another script are no IP address | `１.2.3.4` | the whole text | `１` | `name` 1,310 |
| 15 | Get: a bare name inside an address | `https://0]` | Swift: `0]` | none | `query` 24,588 |
| 16 | Get: lower case follows the core's Unicode | | by app | | `query` 3,903 |

13 follows Swift, against the order "Kotlin over Swift": with Kotlin's answer such a login cannot be found by name on Apple any
more. It decides a search, not where a password goes.

## What is already stored

`stored 1000000 7`: 1,130,096 addresses, each stored as the released apps (`336499a`) store it, then looked for on the page it
was saved for.

| stored by | stored | found, released | found, base `a7ca1a9` | found, now | lost since release | gained |
|---|---|---|---|---|---|---|
| Kotlin, new login | 408,997 | 358,429 | 355,754 | 357,644 | 11,010 | 10,225 |
| Kotlin, edited | 408,997 | 359,840 | 368,069 | 370,065 | 0 | 10,225 |
| Kotlin, imported | 583,457 | 355,431 | 277,647 | 354,642 | 10,964 | 10,175 |
| Swift, new or imported | 583,457 | 348,446 | 273,064 | 348,094 | 10,638 | 10,286 |
| Swift, edited | 583,457 | 350,393 | 281,314 | 360,679 | 0 | 10,286 |
| Swift, saved while locked | 398,953 | 350,393 | 298,113 | 298,113 | 58,598 | 6,318 |

For a host typed with several trailing dots, the page is the one without them.

**`bank.com..` is found again.** The base branch had lost it: the released core dropped every trailing dot when
looking up, the hardened one drops one. A page whose host really is `bank.com..` gets nothing.

**Every remaining loss comes from splitting shared hosting by customer (D0), already in the base, or has no page:**

- A Mac's login saved while locked is stored as `okta.com`, not `acme.okta.com` (48,161 of these cases). It no longer fills on
  `acme.okta.com`. This is the one a real person can meet. The core cannot tell whose it was; the user has to correct
  the login's site in Edit, or add the page under "Alternate sites".
- `www.acme.okta.com` stored as `acme.okta.com` (24,851), and `www.www.okta.com` stored as `www.okta.com` (2,997).
- `www.al.0`: ends in a number, which no browser opens (15,201).

A login already stored as `gov.uk` from `www.gov.uk` was not found on that page before and still is not.

## Suites

The Mac was locked, and a locked Mac refuses to read back the files the Apple engine writes with file protection. Unmodified, with
the switch on, `--import`, `--list` and `--auto` stopped at such reads (22, 113 and 22 checks passed first). The Apple harness
numbers below are from a scratch copy with only that write option removed (7 files). **Run it once more, unmodified, on an
unlocked Mac.**

| suite | switch on (core) | switch off (old code) |
|---|---|---|
| desktop `./gradlew test` | 408 tests, 0 failed | 408 tests, 0 failed |
| Android `:vault:testDebugUnitTest` | 39 tests, 0 failed | 39 tests, 0 failed |
| engine-test `list` | all 89 checks passed | all 89 checks passed |
| typecheck Mac / Phone / AutoFill / Share / MacAutoFill / Watch | 0 errors; 36 / 40 / 12 / 10 / 14 / 0 warnings | the same |
| Apple `--sites` | 8 ok | 8 ok |
| Apple `--import` | 111 ok, all checks passed | the same |
| Apple `--list` | 121 ok, all checks passed | the same |
| Apple `--fitted`, `--auto-lock`, `--health` | 7, 4, 31 ok, all checks passed | the same |
| Apple `--auto` | 474 ok, all checks passed | the same |

Warnings and check counts are the base's; the desktop's 403 tests became 408 (`SitesTest`).

- `cargo test --offline --release --workspace`: 702 passed, 0 failed, 8 ignored (69 result lines). The run before it had one
  failure, `sketch.rs` `a_sketch_never_brings_more_than_a_summary_would` (9 of 10). It is chance and not from here: the test asks
  for an exact count where the sketch hides 1 record in 4,096, and on the untouched base it failed 2 of 164 runs. Not changed.
- `VULTI_FUZZ=2000000 cargo test -p vulti-core --test sites`: 11 passed, 0 failed (a twelfth test was added after; it passes).
- Bindings regenerated with `scripts/build-bindings.sh`: no change to the committed files, both smoke tests pass.
- Extension: `frames.mjs` 25 ok, all checks passed, against `vulti-host` built from this branch, so with the core's rule.
  `sites.mjs` 172 passed, 0 failed; its fake app answers "which site" itself, so it does **not** exercise the core.
- The extension's own list of 25 hosting domains is checked against the core by a test that reads `background.js`: the core
  keeps two customers apart on every one.

`align-sites-delete`: six typechecks 0 errors, same warnings; Apple `--sites` 4, `--import` 111, `--list` 121 ok; desktop
`SitesTest`, `CoreUnitTest`, `LongListTest` 17 passed. Apple `--auto` failed once at 424 checks ("scan-only: a piece that asks
for the code back arrives so"), while other suites were running, then passed twice with 474. I did not look into why; the full desktop and
Android suites were not run on this branch.

## Cost of a call

Median of 9 runs of 100,000, release core, one run. The machine was busy (load about 13), so read these as sizes, not to the
nanosecond.

| call | desktop JVM: core | Kotlin | Mac (-O): core | Swift |
|---|---|---|---|---|
| clean | 4,441 ns | 121 ns | 248 ns | 1,016 ns |
| host of an address (`siteToHost`) | 4,391 ns | 4,469 ns | | |
| site of an address (`lookupHost`) | | | 1,056 ns | 1,197 ns |
| `withoutWww` | 4,144 ns | 10 ns | | |
| what is stored (`Sites.site`) | | | 434 ns | 1,156 ns |
| Get's query | 3,798 ns | 28 ns | | |
| site of a stored login | 4,190 ns | 4,002 ns | 836 ns | 188 ns |
| list names, first time per site | 4,612 ns | 3,835 ns | 1,480 ns | 247 ns |
| shown name, kept | 2 ns | 2 ns | 99 ns | 93 ns |
| search name, kept | 2 ns | 26 ns | 110 ns | 306 ns |

A UniFFI call costs about 4 µs on the JVM and 0.2 to 0.8 µs in Swift. The list keeps the three names per site, so sorting,
searching and typing cost the same or less. **No batched export was added**: the one place that pays per row is the import, about 10 µs a
row on the JVM by these figures (0.1 s for 10,000 rows), and the importer step moves that whole loop into the core.

Library (release dylib, stripped): 6,670,024 to 6,705,336 bytes, +35,312 (0.5%). Unstripped 8,233,088 to 8,270,496.

## What a user can notice, with the switch on

- An address with another address in its query is saved for the right site.
- A login for `www.gov.uk` and the like fills on its page. Importing the same file again can add such a login a second time,
  once, as the earlier copy is stored as `gov.uk`.
- `bank.com..`, `bank.com:abc` and `[::1` typed on Android, Windows or Linux are "Not a site". Editing a login already stored
  with trailing dots is still taken there, and drops them.
- An address pasted with an invisible space from a spreadsheet works on Android, Windows and Linux.

## Left for others

1. **`sync.rs` still reads stored hosts strictly** (`login_key`, `proposal_key`, and the member check in `vulti-ffi/src/lib.rs`
   that uses it); I was told not to edit `sync.rs`. By reading, not by test: a locked Edit for a login stored as `bank.com..` does not match it.
   Released versions did. The fix is `site_of_login` in those places.
2. `WebAuthn.rpMatchesOrigin` on Android refuses an `okta.com` passkey on `acme.okta.com` (known, integration.md); needed before
   D0 ships.
3. Run the Apple harness unmodified on an unlocked Mac.

## Not run

No app was started by hand, no Xcode build (the build settings were read: Debug has `VULTI_RUST`, Release and `VULTI_RUST=NO` do
not), no Android device or emulator, no Android release build, no Windows or Linux. Of the Apple harness, only the modes above.
The `desktop.yml` change (one more source folder for the engine test) has not run in CI.

## Commits

`align-sites`:

- `1de676fb936c45a2a22fbee2e8ffa1bdeab49825` Sites: the core's rule for hosts in a file of its own, and one reader of IPv4 addresses, not two
- `3d73388311e877f77e6916ce552d9caf7fd48f96` Sites: which site an address is on, in the core, as a browser reads it
- `e0d750870501195d9851e869fd35677b0cb90dc5` Sites: the core's rule in the bindings
- `ecd68ab1defa87faadaf432364766fe05a683f2b` Sites on Apple: the core's rule behind the names there were, VULTI_RUST to choose
- `6bf6508e0c89b8612d4f04b6509dc084c312478d` Sites on Android, Windows and Linux: the core's rule behind the names there were, -Pvulti.rust to choose

`align-sites-delete`, one more on top:

- `3c25505a749c319be9ed503d389dd939e970ede1` Sites: the Swift and Kotlin rules go, the core's stays

It removes 203 lines of Swift and adds 23, removes 212 of Kotlin and adds 22 (tests included). In app code alone: Swift −101 +11,
Kotlin −108 +9. In Rust, `align-sites` adds 330 lines of `sites.rs` (about 150 of them moved), 80 of exports and 418 of tests, and
takes 183 out of `quick.rs` and `login_page.rs`.

Local changes outside the branches: the worktree `worktrees/align-sites-delete`; `Cargo.lock` here gained `vb-sites`; the
cargo git cache was fetched from the local clone. In `harness/sites`, the first run builds the runners into `target/sites-runners`.
