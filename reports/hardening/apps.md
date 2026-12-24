# Apps: survey findings checked and fixed

Branch `harden-apps` (from 336499a3), worktree `worktrees/harden-apps`. Not pushed.

- **Attribution**: the brief asked for a `Claude Fable 5.2` co-author line. The
  commits carry `Claude Opus 5.6`, the model that wrote them, as this
  session's own attribution rule requires.
- **History**: the 16 commits from "Import: both importers..." to "Card scan..."
  were split out of one tested tree. The tree at the tip was tested; the
  commits between were not built one by one.
- **"Failed before"** means the test was run against the old code and failed.
  Where it was not, the table says what stands in its place.

## 1. Survey items

Severity: **high** = a secret or a login goes wrong; **medium** = a wrong
answer or a feature missing; **low** = cosmetic, or needs odd input.

| Item | Verdict, and the code that shows it | Severity | Fix | Platforms | Test, ran here? | Commit |
|---|---|---|---|---|---|---|
| Auto-lock ignores asks (apple 3) | Confirmed. The idle check left `midFlow` without the login ask; Android and desktop differed again (desktop had no such check) | medium | One rule: 15 idle min; a pair, share or sync postpones until over; a waiting ask at most 10 min more | all | `AutoLockTest` (Apple), engine `list`, desktop loopback. Failed before: `secretKeyIsAskFirstForABot`. `autoLockAndSessionLock` also failed on old code, but because of the test's clock, so it proves nothing about its share step | 54356f4 |
| 2FA filter; search (apple 1, 2) | Confirmed: Kotlin showed codes only | medium | Follows APP-UI on every platform | Android, desktop | engine `list`: 6 of 74 failed before | 5dd16b8, 2b7bc72 |
| Import trims passwords (android 1) | Confirmed: Keeper rows and notes trimmed, both platforms | high | Only line breaks at a password's ends go | all | `PasswordImportTest`: 2 failed before; Apple harness `--import` failed before | 8f9e09e |
| Import sets no login page (apple 4, android 2) | Confirmed | medium | Set, through the core's own check | Android, desktop | `loginPage` | 8f9e09e |
| Stale OTPAuth sentence (apple 5, android 3) | Confirmed: the document was wrong | low | APP-UI corrected | docs | none | 8f9e09e, b196da4 |
| File sizes (apple 6) | Confirmed: `ByteCountFormatter` against fixed text | low | "B/KB/MB" everywhere, halves up, the language's decimal mark | all | engine `list`, Apple `--list` | 2b7bc72 |
| `\u` takes a sign (android 4) | Confirmed: `toIntOrNull(16)`. Numbers were loose too: `01`, `1.`, `1e999`, Arabic digits | low | Read by RFC 8259 | Android, desktop | `jsonIsReadByTheLetter`: failed before | 18e13a5 |
| CardScan comment (android 5) | Confirmed: the comment was wrong, both codes agree | low | Comment | Apple | none | 7f39618 |
| GetThrottle stored form (android 6) | Confirmed, harmless: text on one side, JSON on the other, each read only by its own app | none | None | - | - | - |
| Retry timing (android 7) | Confirmed, deliberate: APP-PROTOCOL "Coming back after a session ends" gives both | none | None | - | - | - |
| `siteOf` is not the public suffix list (desktop 1) | Confirmed by reading: background.js:71 knows `co|com|org|net|ac|gov|edu|ne|or` only | medium | Extension's agent | - | - | - |
| `cardHosts` without `sharedSite` (desktop 2) | Confirmed by reading: background.js:1491, against 990 which has it | medium | Extension's agent | - | - | - |
| `siteOf` alone at 152, 1119, 1166 (desktop 3) | Confirmed by reading | medium | Extension's agent | - | - | - |
| 30 s code period (desktop 4) | Confirmed. The apps' reply sent `next` without `period`. The survey missed one: Apple's own `backState` took every code for a 30 s one | medium | The reply carries `period`; Apple uses the real one. The extension still has its fixed 30 at background.js:1277 | Mac, desktop | `usedAsksForTheCodeBack`: failed before; Apple `--auto` (60 s case; old code not run) | b21e61d |
| `TEXTISH` omits number fields (desktop 5) | Confirmed by reading: content.js:28 against background.js:212 | low | Extension's agent | - | - | - |
| SPEC 8.4 and header comment lag (desktop 6) | Confirmed; the header also lacked `edit` | low | Both written out | docs | none | b41bc27 |
| README layout (desktop 7) | Confirmed | low | Corrected | docs | none | a1bac7f |
| vulti-host on Windows (desktop 8) | Confirmed. Its status reply is as documented (refuted as a fault) | low | `cfg(unix)` for the file mode | dev host | `cargo check -p vulti-host --target x86_64-pc-windows-gnu`: passes. Not run before the fix | 2c436f9 |
| Duplicated constants (desktop 9) | Confirmed as duplicates; read today they are equal (alphabets; 1 MiB in six places) | none | None: no shared place without a core change | - | - | - |

## 2. Found on the way or sent later

| Item | Severity | Fix | Platforms | Test, ran here? | Commit |
|---|---|---|---|---|---|
| Passwords thrown away for length were weaker than stated | high | The style if every password fits, else exactly `limit` random characters | all | `FittedPasswordTest`: failed before | d497540 |
| Importers disagreed (16 kinds) | high (two different passwords taken for one) | One set of text rules | all | Comparison, section 3; `textRules` | b196da4 |
| A file with no passwords imported silently | medium | "No row of this file has a password. If it should have them, export it again." in 10 languages | all | `noPasswordsIsSaid` | b196da4 |
| List: logins lost from sort Label, one under No label, login notes searched, Greek capitals, times from 2^63 | medium | Core's label equality; documentation followed; sort keys made once | all | Comparison, section 3; engine and Apple `list` | 2b7bc72 |
| `Sites.clean("::1")` gave ":" and `2001:db8::10` lost its end | medium | Address kept, port dropped | all | `cleanKeepsAnIpv6Address`, Apple `--list`. Old Swift function run alone: gave the wrong answers | 1c8291d |
| A stored login page's token shown, and given to an agent | high | Shown and handed on only as the core would store it now | all | `aStoredTokenStaysOut`, Apple `--list`; old code not run. site/docs.html and help.json corrected | 211f5a6 |
| A card label showed a short number whole | medium | Last four only from eight digits on | all | `aLabelNeverHasAWholeNumber`, Apple `--list`; old code not run | 36f27a1 |
| Breach reply of any size | medium | Below | all | Below | da837c4 |
| Swift read sites by visible character: `www.` + U+0301 + `a.b` kept its "www." | low | By code point: `withoutWww`, `siteName`, `rootName`, `isBareName`, search by site, alternate sites, the AutoFill and agent site checks | iPhone, Mac | Apple `--list`, `--import`: 5 checks failed before. `textRules` has the same cases for Kotlin, which passed already | f902506 |
| Swift took two texts that only look the same for one (`RootCache`, and more) | medium: a login could be left out of an import, a passkey page's logins or the code suggestions | Keyed by bytes: `RootCache`, passkey sign-in, code suggestions, news from other devices, logins used while locked, Health's groups of a reused password | iPhone, Mac | Apple `--import`, `--list`, `--health`: 5 checks failed before. Passkey sign-in and the locked order have no test of their own; they use the same tested key | 71f0307 |
| Folders alike but for case came in a hash set's order | low | Small letter first, as Apple; in "Move to" too | Android, desktop | `fileTreeFoldersMovesAndSearch`: failed before; engine `list` | 0b6c407 |
| Two owner computers sent an account on them each other's share updates without end | high: a loop of writes and sends | Each computer goes by its own record of what it sent, not the merged one | Mac, desktop; phones checked by running, no loop | Harness `--two-owners`, `twoOwners…`: failed before, never resting ([17,16] to [59,58] packages; 54, 55) | f3c63e8 |
| Two folders whose names only look the same were one, with one's files missing | medium | Folders keyed by UTF-8 bytes | iPhone, Mac | `--long-list`: 21 checks failed before | 994784f |
| Browser save dropped the page address | medium | Kept, as on the Mac | desktop | `aSaveFromTheBrowserKeepsItsPage`: failed before | 21bf9f6 |
| Browser Edit and Save 2FA code: missed the login Fill had found (desktop); could change a passkey, item or retired login of the same username (Mac, and in part desktop) | medium | One rule for which logins a page has | Mac, desktop | `browserEditFindsWhatFillFound`, `--fill`: failed before | d1aa67f |
| A login moved within a site from the browser: the Mac ignored it and said it had moved | medium | It moves | Mac | `--fill`: failed before | 6d4ee99 |
| Save 2FA code read one QR code of a picture | low | All are read | desktop | `saves2faCodeFromAPictureWithTwoQrCodes`: failed before | 0342b56 |
| A key change with an app from 0.1.6 to 0.1.12 ended two-device SSH keys, silently | high | Every updated device asks before any device saves; Cancel changes nothing (APP-PROTOCOL "A device that would lose the signing root") | all | Harness `--signing-root`, engine `root`, desktop `SigningRootTest`: failed before | d5f4bfd |
| `vulti-mcp` ended on an id like `-1e999`; ids were rounded, by the Mac app, the desktop app and the server agent too | medium | The id is returned as the bytes sent | Mac, desktop, server agent, vulti-relay | `--helpers`, `aRequestsIdGoesBackAsItWasSent`, relay test: failed before | 7bdb1a8 |
| Mac helpers left relayed messages in freed memory; too much input ended the browser's | high | One block of memory of their own, wiped after each message; over 1 MiB refused, then the next is read | Mac | `--helpers`: failed before. Memory search (the helpers harness's `relay_wipe`): 0 to 477 places before, 0 in all 13 cases after | 7ed3e82 |
| `vulti-mcp` lost lines it had read at an app update, and put one in its environment | high | Handed over through a socket only that process holds | Mac | `--helpers`: 301 of 501 answers before, 501 after | da1d982 |
| Agent replies that could be untrue: "Added the line" for replaced notes; "Saved the new password" when only a username or 2FA changed; "username_cleared" and "notes_left" of a moved secret; what follows a batch in which nothing was done | medium | Each says what was done; an `add` that is no text is refused | Mac, desktop, server agent | `ownerSharesAgentGetsAddsEdits`, `idsBatchLabelsStatusAndCancel`, two of `AgentRotationTest`, `--agent`: failed before | 685ddc7 |

**Breach check.** The body is capped at 1 MiB and reading stops there.
Android and desktop: `BreachReplyTest`, 2 of 3 failed before (the redirect test
passes either way: Kotlin already refused redirects). Apple: `--health`
against a local server; with the old request the two over-long replies were
accepted and the redirect was followed.

- An over-long reply is a failed check: Health says "incomplete" and asks again.
- `Add-Padding: true` is sent on both (tested).
- Only the five-character prefix is in the request, on both (`isPrefix` guards the URL). Apple's guard also let full-width letters by; now ASCII only.
- **Redirects**: Kotlin refused them; **Apple followed them, to any host**. Fixed.
- **Timeouts**: 15 s of silence on both, as before. New: 60 s for the whole reply (before: none on Kotlin, the system's 7 days on Apple). On Kotlin it is checked as data arrives and starts after connecting.

## 3. Before and after

Importers, Kotlin against Swift, answers and login pages:

| Set | Before | After |
|---|---|---|
| Vectors | 503 of 706 (443 the login page) | 0 |
| Random, seed 1 | 3447 of 5000 (3169) | 0 |
| Random, seed 2 | 3441 of 5000 (3162) | 0 |

List: **2,564 of 11,669 cases differ before, 1,719 after**. Kotlin against the
harness's rule: 370, then 189.

| Kind | Before | After |
|---|---|---|
| 2FA filter; filter offered | 19; 19 | 0; 0 |
| Search: 2FA address or number | 80 | 0 |
| Search: a login's or file's notes | 323 | 0 |
| File size words | 351 | 0 |
| Label group lost its row | 12 | 0 |
| Groups put together or apart; key only | 38; 18 | 1; 0 |
| Groups: order or heading | 35 | 34 |
| Files: search matching | 71 | 8 |
| Query of odd spaces | 97 | 18 |
| Search: text matching | 16 | 13 |
| Folder order (scripts; numbers; case) | 843; 103; 281 | the same |
| File order (scripts; decomposed; numbers; case; punctuation) | 369; 11; 29; 56; 91 | 400; 11; 32; 61; 97 |
| File type | 128 | 128 |
| Row order (above U+FFFF; decomposed; other letters; case) | 54; 30; 10; 1 | 69; 36; 2; 0 |
| Letters (of a title; sections), lowercase, trimmed, site page | 4; 23; 13; 2; 1 | the same |

Some rows rose although nothing in them changed: most likely cases that used
to differ earlier, for another reason, now reach that comparison (not traced
case by case). The rest is left as asked, or for the owner (section 7). The
18 odd-space queries were looked at only in the source: the harness has its
own copy of the screens' rule, which was fixed in the screens themselves.

**After the last three fixes** (f902506, 71f0307, 0b6c407), by copies of the
current harnesses built from 0b6c407:

| Kotlin against Swift | Before | After |
|---|---|---|
| Import, random, 5 seeds of 50,000 | 4 | 0 |
| Import, weighted to lower-casing, 5 seeds of 50,000 | 11,471 | 0 |
| List, `differences 1200 53759` | 1,793 of 11,675 | 1,462 |
| of it, folders alike but for case | 512 | 0 |

"Before" is from the two DIFFERENCES.md. Folder order by accents rose from 801
to 822 and by numbers from 77 to 133: probably cases counted as case-only
before (not traced).

## 4. Secrets the apps hold

Swift and Kotlin strings cannot be wiped. Found by reading.

**Held longer than the call that uses them**

| Where | What | Until |
|---|---|---|
| `VaultContents.entries` (Apple `AppModel.contents`; Kotlin `VaultSession.contents`, `UiState.entries`) | every password, code secret, passkey key, card, note | lock, then the garbage collector or last reference |
| Get's answer (`Home(found)`, Apple `LockedHome.result`) | the found logins | the screen closes or the app leaves |
| Form fields (Apple `@State`; Compose `remember`) | password, passphrase, code key | the form closes |
| Drafts and plans (`AddDraft`, `CodeDraft`, `ImportPlan`, `codeImport`) | passwords and code secrets being added | saved, cancelled or lock |
| `SaveHandoff` (Android) | a login to save | 5 min at most |
| `CodePieces`, `CodeAsks`, `MyAsk` | code pieces and codes | 10 min at most |
| `Rotation`, `AgentFill` | old and new password | the grant ends |
| `EmergencyKeyCode(qr)`, `OpenKey(text)` | an emergency key as text | the screen closes |
| `BrowserBridge` | the last query's logins, for Send code | 60 s |

**Fixed here**

| What | Before | Now | Test, ran here? | Commit |
|---|---|---|---|---|
| Text form of types with secrets | Kotlin data classes and Swift structs printed everything. No log line found that did print one | Name only. Swift also covers the core's generated types (`Redacted`); Kotlin's generated types still print, and cannot be edited here | `nothingThatHoldsASecretPrintsIt` failed before; Android `ScreenSecrecyTest`; Apple `--list` | 81cb01a |
| Android screenshots and recents | A list of secret screens, which missed `CodeAsk`, `EditSharedNote`, `NoVault`, `KeyOpen`, `NeedCode`, `LoginAsk`, `MemberAsk`, bot logins | Every screen is kept out unless named as harmless | `ScreenSecrecyTest` (the choice, not the window flag) | 42bfa11 |
| iPhone app switcher | No cover; a pair or share does not lock on leaving, so its screen was in the picture | A blank window over everything in the background | **Not run**: type-checked only | 42bfa11 |
| Android saved state | The edit forms' password and notes went to the system's saved state at each stop, in the clear, past the lock | Kept in the app only. Dark mode and text size no longer rebuild the screen, so the text is not lost | **Not run on a device**: compiles | 0740d38 |
| Left after lock | Apple: codes being imported or added. Android: search text, file lists | Cleared | **No test** | c165b7a |
| Mac clipboard | Unmarked, sent to other devices by Universal Clipboard, stayed if Vulti quit | Concealed, this Mac only, cleared at quit | Apple `--list` (marks; not the quit) | 6c54802 |
| Linux clipboard | Unmarked | `x-kde-passwordManagerHint` | `aSecretOnLinuxCarriesTheManagersMark` (what is offered; **not run on Linux**) | 6c54802 |
| Windows, Linux: quit within 60 s | The copy stayed | Cleared | **No test** | 6c54802 |

Already right, by reading: iPhone copies expire after 60 s and stay local;
Android copies are marked sensitive and cleared; Windows copies are kept out
of history; Android's fill, share and passkey screens are always
`FLAG_SECURE`; Windows hides the window from capture; no crash or analytics
library was found; `allowBackup` is false.

**What the core's interface would need**

1. `contents()` without secrets, and `reveal(entryId, field) -> bytes` for one at a time (password, past password, code secret, passkey key, card number, CVV, PIN, notes). `Data` and `ByteArray` can then be wiped after use. This is the change that matters: today the whole vault is strings while unlocked.
2. `totpCode`, `passwordHealth`, `breachPrefixes`, `passkeyAssert`, `planCodeImport` and the search by vault handle and entry id, not by `Entry` or `Totp` values, so their secrets never cross.
3. `QuickStore.get`, `find`, `findWithFiles`: a handle to the logins found, with `password() -> bytes`, and a `destroy` that wipes.
4. Bytes in, not `String`: `EmergencyKey.open(passphrase)`, `sealEmergencyKey`, `sealEmergencyCode`, the two decoy forms, `totpFromSecret(secret)`, `parseOtpauth(uri)`, `parseCodeTransfer(uri)`, and the password of an entry being saved.
5. Bytes out, not `String`: `generatePassword`, `sealEmergencyKey` / `sealEmergencyCode`, and `loginsCsv`, which today makes one string of every password (better: written to a file by the core, in parts).
6. Zeroing the buffers UniFFI passes across, both ways. To my knowledge its `RustBuffer` is freed without it, and `DeviceKeyProvider.ecdh`'s result crosses in one. Not checked in the generated code.
7. A `toString` without values on the generated Kotlin records (`Entry`, `Credential`, `FoundLogin`, `Totp`, `Passkey`, `Item`).

Text fields and the clipboard take strings on every platform, so a password
that is shown, typed or copied stays a string for a while whatever the core does.

## 5. App changes other branches need

- **harden-behind** (1) After a reconcile, call `unrecordedDevices(devices: contents.devices, roster: ...)` and run `noteSynced(device:name:at: now)` (Kotlin `VaultSession.noteSynced`) for each id, so a device lost right after pairing is asked about in time. (2) Call `noteSynced` when Add device or Replace device ends: a replacement reuses the id and shows the old device's last sync until its first. (3) Settings shows "Not synced yet" when `syncedAt == 0`.
- **harden-behind** `syncedAt + 300` overflows near the end of u64, and Swift stops the app on it: apple/Shared/Core/UnlockedDevice.swift:531-532, engine/VaultSession.kt:703-704. This branch does not touch those files; make both saturating there.
- **csv hardening** `export_logins` adds four counts (logins, codes left out, passkeys left out, NULs replaced) that no app shows. Call sites: Shared/Core/Backup.swift:80, engine/VaultSession.kt:1112, android Controller.kt (~4286), desktop DesktopModel.kt (~3940).
- **harden-health** The core reads at most 1 MiB of a breach reply; the apps now refuse a longer one before that.
- **extension** `code-ask-status` now has `period` beside `next`; an older app sends none (take 30). The five extension items of section 1 are unfixed here.

## 6. What ran, and what did not

| Suite, on 685ddc7 | Result line |
|---|---|
| Desktop, every test (`./gradlew test`) | `BUILD SUCCESSFUL in 11m 45s`; 408 tests, 0 skipped, 0 failed |
| Android unit tests (`:vault:testDebugUnitTest`) | 39 tests, 0 failed |
| Engine `run.sh` list, auto, add, emergency, prev, root, share | `all 89`, `325`, `129`, `139`, `159`, `106`, `242 checks passed` |
| Engine, every suite in one run (`run.sh`, at the tip) | `all 1494 checks passed` |
| Apple harness, 20 sections, `--helpers` with the real helpers among them | `all checks passed` for each |
| `cargo test -p vulti-relay` | 9 passed, 0 failed |
| `python3 scripts/i18n.py check` | `10 languages complete` |

The Apple harness ran from a copy without the file option
`completeFileProtectionUnlessOpen`: this Mac's screen was locked, and macOS
does not give such files back then, so the quick store read as empty. Builds
that had passed an hour earlier failed the same way. With the
screen unlocked no change is needed.

Not run: any Xcode build, simulator, iPhone, Android device, Windows or Linux
machine. Apple's screens are type-checked only (`swiftc -typecheck`, exit 0
for Mac, iPhone, Watch, Share and both AutoFill targets). The harness's
network sections (tailcat, iroh, net-lab), the whole harness in one run and
the relays through the app's code check (`--helper`, `--mcp-helper`: they
need signed helpers) were not run. Still to run:

```sh
cd apple && xcodebuild -scheme Vulti build && xcodebuild -scheme VultiPhone -destination 'generic/platform=iOS' build
```

By hand: start Share on an iPhone and open the app switcher (blank page). On
Android, turn on dark mode while editing a login (the text stays). Copy a
password on the Mac with a clipboard manager running, and on KDE.

## 7. For the owner to decide

- **Usernames that only look the same** (é as one character or two): on iPhone and Mac `==` still takes them for one when a save or a code request looks for its login (`EntryList.logins`, BrowserService, CodeAsks, AutoSync), and so do the list's username groups and search. Android tells them apart. Left: strict there, a site that sends the other spelling would add a second login where it now updates the first.
- **2FA filter**: a vault whose only 2FA is by text message gets no filter, as APP-UI says, so those logins cannot be filtered there.
- **Login notes**: no longer searched on iPhone and Mac, as APP-UI says. Users may miss it.
- **File and folder order**: Finder's on Apple (2 before 10, é beside e), by character elsewhere. The documentation is silent. It is most of what still differs.
- **Order of untitled items, letters, emoji**: differs in rare cases; untitled items sort by their translated name.
- **"2FA by kind"**: Mac and iPhone only, as documented.
- **Import**: line breaks at a password's ends are dropped; usernames are the same but for capitals; two spellings of é are two.
- **Short length limits** (8 to 10 characters): no password that short is as strong as a 4 or 5 word one.
- **Mac window in screenshots**: Windows hides it, the Mac does not. Hiding it also stops the user's own screenshots and screen sharing.
- **docs/AUDIT.md** B10 and V-26 (Mac copies unmarked) are now out of date; left as the record of that audit.
- **Two-device SSH keys after a change with an old app**: they do not come back. The next change makes a new root, so the old public keys no longer match (tested). A device that has no root while another has one cannot take part in a key change at all (`BadPeer`, cproto.md case 3); the question does not help there.
- **Windows and Linux, "<name> will refresh its key"**: the desktop has no screen for this question, so a desktop that scans the code of a device whose key changed waits until Cancel. Found by reading; not fixed.
- **Browser bridge, left as they are**: a save into the decoy vault also waits for the main vault on the desktop, not on the Mac; the Mac refuses a save while Vulti is busy; a code ask with no username, or an unknown ask, is an error on the Mac and an empty or ended answer on the desktop; error texts are translated on the desktop and English on the Mac; the desktop keeps code pieces by full host, the Mac by site.
- **Share loop**: a "sent" record the old code merged in from the other computer can make a computer skip one rewrite, until the next change to what is shared.
- **What the Mac helpers cannot wipe**: the system's own pipe and socket buffers (a handover passes through one), and the message in the app, where it is text. The id, method and type words are ordinary memory; they are not secret.
- **vulti-relay** (Windows, Linux) still ends on a frame over 1 MiB, answers a longer line with "The Vulti app closed", and does not wipe. Not changed.
