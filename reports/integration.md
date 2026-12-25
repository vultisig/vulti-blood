# Integration of the hardening branches: notes for review

**Branch `integrate-hardening`** (the coordinator published it up to `5e81b86`; the
later commits are local), worktree
`/Users/dev/Dev/Vulti/worktrees/integrate-hardening`, from `336499a`.
Tip: `9f7e2b60c1c1e0a1c41a1edff0bb1edc094ba4be`.

It holds all 22 hardening branches: 255 commits, each kept as it was, 26 merge
commits, and 15 commits of mine or applied by me that make them fit together.
The last merges brought harden-apps to `17f022f` and harden-sync to
`7ff5c92`, their final tips.

- **The fault that could delete a login from every device is fixed** (R1). So
  is a smaller one (R2). What remains of it needs a new field: your decision, D11.
- **Tests:** the core has 704 passed, 0 failed, 8 ignored (391, 0 and 4 before).
  Desktop 409 of 409, Android 39 of 39, extension 172 of 172. The Apple checks
  pass, with one reservation ("State of the tree").
- **Your decisions:** twelve, D0 to D11.
- **A security fix users need soon:** the browser extension could give a login
  to another owner's frame (L3). It needs a release of both app and extension.

## Old and new devices together

### R1. A login could vanish from every device: fixed

**What it was.** Since `21e8f26`, an old and a new device could each delete the
other's copy of a login that was saved while locked and added again unlocked.
After a sync both copies were gone, with the password. Seed 833 in
`reports/hardening/quick.md` was this too.

**The fix**, by harden-sync's author: `abbce4e` and the patch `b80e0e4`. Of several
entries for one login, every device now keeps the one the old app would keep.
My own earlier candidate is dropped: by the author's account it lost the
deleted copy's history. Three
more commits came with it:

- `df17d0d`: the deletion of such a copy is dated by the copy, not by the
  clock. An old device still accepts it. When both have deleted the copy, the
  later date stands, and the copy is gone either way.
- `5613a63`: the copy's earlier passwords go into the login's history, where
  there is room for them.
- `13ec46e`: a waiting save no longer names a login that is gone.

**What I checked.** I read the commits and the patch. The order of what stays is
the same on every device for every pair, so no two can delete crosswise. No
stored or sent format changed. The 8 short cases all keep the login; before,
the 2 with an old and a new device on `bank.com` lost it.

I also wrote a wider model: 26 random steps on two or three devices, with saves,
edits and deletions, locked and unlocked, reviews, and clocks that differ. It
runs the real old and new cores, 2,000 runs for each mix. All runs settle and
end the same. "Login gone" means that nobody deleted it and no entry for its
site and username is left:

| Devices | Login gone: before | now | Unlocked password nowhere: before | now | Locked password nowhere: before | now |
|---|---|---|---|---|---|---|
| three old | 0 | **0** | 306 | 306 | 229 | 229 |
| three new | 0 | **0** | 6 | 0 | 19 | 0 |
| old + new | 57 | **0** | 85 | 61 | 226 | 108 |
| old + old + new | 63 | **0** | 147 | 121 | 250 | 139 |
| old + new + old | 63 | **0** | 135 | 113 | 242 | 123 |
| new + old + old | 57 | **0** | 155 | 132 | 236 | 128 |
| old + new + new | 56 | **0** | 91 | 69 | 210 | 93 |
| new + old + new | 68 | **0** | 108 | 78 | 233 | 92 |
| new + new + old | 59 | **0** | 99 | 65 | 207 | 87 |

"Before" is `cbe4a5b`, without the fixes for R1 and R2; "now" is the tip.

My first model, 2,000 runs for each of four mixes: all settle, none differ, no
password lost, seed 833 included.

**What remains, for the release notes:** *"Update all your devices. Until
then, a password can in rare cases be lost when one login was saved or changed
on two devices before they synced, as can happen today."* The old app folds copies its own way, and a
new device cannot tell that deletion from the user's. With old and new devices
mixed, the author counts 57 to 198 lost unlocked passwords in 16,200 runs of each mix. My
model is harsher and counts more, but fewer than with old devices only, in
every mix.

### R2. Joining two logins could drop an edit made meanwhile: fixed

**What it was.** Two logins of one site get the same password on one device,
which joins them and deletes one. Meanwhile that one got a new password on
another device. The deletion was dated by the newer of the two logins, so it was
newer than that password, which went with no review.

**The fix** (`fd6f0f7`) dates the deletion one second after the login it deletes.
My model lost a password in 3 of 2,000 runs with new devices only, and now in
none. harden-sync's author found three more cases:

- `8449246`: a password that waits for review after a fold is not dropped by that
  fold's own deletion once the login is renamed.
- `7232027`: several saves for a login renamed since all leave their passwords.
- `7ff5c92`: the same as the first, for a join.

**Look at `7ff5c92`: it guesses.** A deletion does not say why it was made. One
dated exactly one second after the version it beat is taken for a join. The
apps date the user's own deletion "now, or one second after the login if that
is later". So the guess is wrong whenever the clock of the deleting device is
behind the login's last change, not only in the same second, as its comment
says. I tried it: a password change is waiting for review, and the user deletes
the login on such a device. The login **comes back, with the waiting
password, on every device**. Before `7ff5c92` it stayed deleted.

It is safe in this sense: nothing is lost, all devices agree, and the old app
brings the login back in this case whatever the clock says. In
my nine mixes the guess changed no count, for better or worse. But a user can
see a login they deleted again. D11 would end the guessing.

**What remains.** With new devices only, the author still counts 22 of 16,200
runs that lose an unlocked password, and 3 a locked one. An edit older than a
login that was joined away arrives late, and the deletion does not say where the
login went. My model had no such run. This needs D11.

## How to review this

Each commit in the last section has a class and a risk mark: **decide** (11),
**look** (60), or low (184). Read the marked ones; sample the rest.

| Sitting (about an hour) | What | Where |
|---|---|---|
| 1 | R1, R2 and decisions D0 to D11, then the reconciliation commits | this file |
| 2 | Who gets a login: extension, login page, host reader | L3, L9; harden-extension-site, harden-login_page |
| 3 | Sync, first half: merging versions | D1; harden-merge, `6bbf6cc` |
| 4 | Sync, second half: the log, deletions, batches, old and new devices | R1, R2, D0, D11, L4; harden-sync, `b9f046a`, `b80e0e4` |
| 5 | Code near the cryptography, with a cryptographer if you can | L1, L2, D5, D9; harden-cproto, harden-hashes, `dfab87e`, `2e56ceb` |
| 6 | One-time codes, importing, CSV | D4, L8, L11; harden-totp, harden-code_import, harden-csv, `ecc3a44` |
| 7 | Password health, generated passwords, use history, lost devices | L7, L10, L12, D7 |
| 8 | Scan ID and items | D2, D3; harden-idscan, harden-item |
| 9 | The apps | D8, L5, L13 to L15; harden-apps, `4231524` |
| 10 | Quick tier, passkeys, SSH, backups | D0, D10; harden-quick |
| 11 | Picture key, then wipes (sample) | D6, L6; harden-picture*, harden-cvault, harden-small3 |

**What I read.** The core source changes of every branch, mostly as one diff
per branch, and the app changes of harden-apps. I skimmed the new tests, the
documents and the app parts of other branches. For numbers marked "by its
author" I rely on the branch's report.

## Decide

### D0. Each customer of a shared domain is a site of its own (`f6c5906`, with `b9f046a`)

`acme.okta.com` and `evil.okta.com` were one site, so one company's login was
offered on another's page. Under twelve such domains every host is now its own
site. Old devices still say `okta.com`; `b9f046a` is the companion patch that
understands them.

- **The two must stay together.** Without the patch 171 of 300 modelled pairs of
  an old and a new device never settled (by its author). With it, on this
  branch: 4,000 runs of old and new devices in four mixes, all
  settle and end the same.
- **Nothing stored or sent changes its format.** The patch only decides which
  login an old device's locked Edit belongs to. A password change still waits
  for review.
- **One gap I found.** When a vault has the same username at two customers, the
  old device's Edit names neither. It is put under the **newest** login, perhaps
  the wrong one, and the review offers only that. An Edit that sets only a label
  is applied to it at once, with no review. The old code was ambiguous too: it
  listed every match. Tested: two such logins, both effects seen.
- **What else do old devices send by the shared name?** Locked Edits and Retires
  go the same way through the patch. A member's Edit is allowed only if every
  login it could mean is shared, which is the strict side. Requests for a 2FA
  code carry the login's own host, as far as I read the apps; not tested between
  versions.
- **What people notice:** one login for several names of a company needs
  Alternate sites. Mixed fleets can end with a login only on a sibling's host
  until all are updated (about 1 run in 9 in the model, and in the old code too,
  less often).
- **Android** will refuse a passkey for `okta.com` on `acme.okta.com`, which
  browsers allow: `rpMatchesOrigin` in `WebAuthn.kt` requires the same site. By
  reading only. It needs a fix in the app before this rule ships.
- **The extension** can drop its own `SHARED_SITES` list once the app has this
  rule. Not done.
- **Question:** accept the twelve domains? Who owns names under each is from the
  author's memory.
- **Reverting** means both commits, `b9f046a` first (clean).

### D1. How two versions of one login become one (`5fe7173`, `db2cf8c`, `23bc190`, `f20e784`)

A merged version is dated two seconds after the newest it came from. Equal
times are settled by value, so the order of syncing does not matter.

- **Question 1:** is "newest + 2" acceptable? A change made on another device
  within those two seconds loses to the merge. The one it beats stays in the
  login's earlier passwords.
- **Question 2:** a deletion that falls between two edits can still give a
  different content depending on who met first (1,473 of 100,000 modelled
  cases, by its author). All devices still end the same.
- **Question 3:** members that a later version adds are dropped when an older
  app edits the login. Keeping them needs a change now, to help later
  releases. `blood/merge/HARDENING.md` has the proposal.
- **Evidence:** by the sync report, with all branches merged no password was
  lost and no devices differed in the runs tried. In the code before, 418 of
  17,220 runs lost one.
- **Reverting** brings back lost passwords, and `5fe7173` does not revert
  cleanly: later commits build on it.

### D2. Passports and ID cards need every check digit (`44bd131`, `a86f77d`)

A document with one wrong check digit is no longer read; the user types it in.

- **Question:** accept that some real documents are refused? Likely ones: old
  French identity cards, countries that fill the last digits their own way, a
  birth date that is partly unknown, and a zone with its end cut off.
- **Evidence:** the digit positions agree with ICAO 9303 as I remember it. The
  specification was not read, by the author or by me. How a two-digit year
  gets its century is our own rule.
- **Reverting** `44bd131` conflicts in `idscan.rs` and needs handwork; wrong
  digits would be read again. Letting known issuers through is the smaller step.

Android's comment in `IdScan.kt` still says only two digits are checked.

### D3. Card numbers starting 81 and 3095 (`a912711`): unverified

UnionPay 8100 to 8171 and Diners Club 3095 were added from memory. I found no
authoritative table on this machine.

- **Question:** check them against an issuer list, or revert?
- **If wrong:** a card without a title shows the wrong network's name. Nothing
  else depends on it.
- **Reverting** it is clean.

### D4. Steam codes (`b655b0a`, `52b1c2a`, `6fa515b`)

Vulti cannot make Steam's codes. It used to save the link and show codes that
never worked; now it refuses.

- **Question:** the apps say only that the code "can't be read". Do you want a
  message that names Steam? It needs new text in every language.
- Codes already saved stay, and still do not work.
- **Reverting** conflicts in `totp.rs` and `error.rs`, and saves dead codes again.

### D5. New hash crates (`917fc4e`)

sha1 0.11.0, sha2 0.11.3, hkdf 0.13.0, hmac 0.13.0. Two of them (sha1, hkdf)
were not in the lock file before; the branch's author downloaded them.

- **Question 1:** accept the two new versions?
- **Question 2:** run `scripts/build-licences.py`, which downloads. Until then
  `site/licences.txt` is out of date and the release check refuses.
- **Evidence:** they build offline. The 9 tests that pin 71 outputs pass on the
  old crates (by its author) and on the merged tree (my run). No output
  changed. The code changes are renamed calls only.
- **Reverting** costs speed (4 to 6 times on this Mac, by its author) and the
  wiping of hash states, and conflicts in `totp.rs`. Keep `a88fdc7`: its pins
  are useful either way.

### D6. Five gallery pictures look different (`86df0fd`; also `f5ac6a3`, `07cc7e6`)

In pictures 8, 18, 20, 32 and 44 trees stand elsewhere, so that the picture
matches its thumbnail. In all pictures the noise changed slightly.

- **Question:** look at the five. Are they good enough?
- Nothing stored refers to a gallery picture: a picture with a key in it is
  kept whole. Old ones still read.
- **Reverting** `86df0fd` is clean; thumbnails then differ again.

### D7. Devices that never synced (`3cbbc3b`)

The core can now name devices without a record, so their month can start. No
app calls `unrecorded_devices` yet, so users see no change.

- **Question:** may the apps write such a record? It is a new record that all
  devices see. It uses the format there is.
- **Reverting** it is clean, but the bindings must be made again.

### D8. Login notes are no longer searched on iPhone and Mac (`2b7bc72`)

They were searched there and not on Android, Windows or Linux. The document
APP-UI says they are not, so the Apple apps were changed.

- **Question:** is that the side you want? Some people will miss it.
- The same commit fixes logins that vanished from sort Label. To bring the
  search back, change the search in `EntryList.swift`: a revert conflicts.

### D9. The quick store's size is padded (`2e56ceb`)

A store is filled with random slots up to a multiple of 16, so the count no
longer gives the number of sites. I read it: same slots, same format, up to 15
more of them. It is still a change to how something is hidden.

- **Question, for you and a cryptographer:** is the padding right as it is? Two
  copies of the file still show which slots are real (by its author).
- **Reverting** conflicts in the tests, and needs `09c1f2b` reverted too.

### D10. SSH names with invisible characters are refused (`5a2ad6d`)

A user name or namespace with characters nobody sees, or that turn the text
around, is no longer signed. If one device of the pair is old, the new one
refuses. **Question:** accept that such a name stops working?

### D11. A new field that says where a joined login went (not done)

harden-sync's author proposes `joined_into` on the deletion of a login that was
joined or folded into another. An edit that arrives late could then go into that
login's history, and the guess of `7ff5c92` could go. Old versions ignore the
field. It changes the stored format, so nobody did it. **Question:** add it?

## Look

**What reverting would cost.** I tried it in memory on the merged tree. Clean:
`31341e3`, `42bfa11`, `dfab87e`. In conflict, so by hand: `16619f3`, `2d2de44`,
`631efc7`, `b0041a4`, `b31919a`, `cc691b4`, `db71a0b`, `e183634`, `f514cb2`.
I did not try the others. A clean revert is not a tested one.

### L1. Limits and wipes next to the cryptography (harden-cproto)

`de0968f` and `17abc29` refuse at the last counter and the last epoch, where
the code wrapped to 0. I read both: no message that was accepted below the
limit is refused, and no byte sent changes. `c4aca67`, `f526246`, `8f78a0f`
and `70bf368` wrap values so that they are wiped; the calculations are the same.

**Question:** none that I see. The report's 14 points under "Needs the owner
and a cryptographer" are open and unchanged.

### L2. Overwriting the stack (`dfab87e`)

After opening the vault or a login, a function that is never inlined writes
over the stack below it.

- **Sound?** Yes: safe Rust, it writes only to its own array. It computes
  nothing cryptographic; it wraps the calls. It does not run after a panic,
  and nothing guarantees that a compiler leaves no other copy.
- **Cost, measured now:** opening took 569 and 595 µs (median of two runs)
  before, 607 and 540 µs after: no difference beyond the noise.
- The report says 64 KiB; the code writes 96 KiB. Check that every thread that
  opens a vault has that much stack left. Tested on arm64 only.

### L3. The extension gave logins to other owners' frames (harden-extension-site)

The extension used its own short rule for "same site". A frame of another
owner under a shared domain could be offered a login. It now asks the app, and
sandboxed pages, nested payment frames and hidden card boxes get nothing.

- **Confirmed:** I read the fix. `frames.mjs`, which tries the leaks in a real
  browser, passes: 25 checks with the new app, 24 with an old one.
- **Release note, suggested:** "The browser extension could offer a login to a
  part of a page that belongs to someone else. Update both Vulti and the
  extension." Until the extension updates, users of 26.6 stay exposed. Its
  manifest still says 26.6, so raise the version at the release. With a
  new extension and an old app, frames of another host get nothing.

### L4. What syncs (harden-sync 2, 7, 9, 14, 15, 16)

- **`cc691b4`: several signed retirement batches where there was one.**
  Confirmed by reading: the signed message is the same function of the list of
  ids, and a batch's id is the same hash. Only the list is cut at 1,024.
- **`16619f3`:** a damaged record leaves the log and is fetched again. Before,
  it deleted that login on every device.
- **`b31919a`:** a login this version cannot parse stays if its author's tag
  verifies. Any later format needs this released first.
- **`2d2de44`:** deletion markers are rewritten once, without the 2FA secret,
  passkey and label they kept, dated one second later. An edit made in exactly
  that second now ties with the deletion.
- **`f3c63e8` (harden-apps):** the endless resending of shares is fixed. Each
  computer now judges by its own record of what it sent. Old ones may still
  resend until updated.
- **`09b5be2`, `a0bde25`:** an edit no newer than a deletion does not bring the
  login back. One exception: the guess of `7ff5c92` (R2).

**Question:** still open is a locked edit that arrives after the deletion. It
becomes a login again (765 of 17,220 modelled runs). The fix is a format
change, proposed in `reports/hardening/sync.md`.

**Reverting:** harden-sync and `44c8ea5` of harden-merge belong together.

### L5. App behaviour people will notice (harden-apps)

- `42bfa11`: Android refuses screenshots of every screen but a named few. I
  checked the list: no screen that was secret before is on it.
- `54356f4`: a request on screen holds off auto-lock for a limited time, however
  often it is asked again. A pairing, a share or a sync moving data holds it
  off **without a limit**. Is that what you want for one that hangs?
- `d497540`: a password for a site's length limit is built to fit, where long
  ones were thrown away until one fitted.
- `6c54802`: a copied password no longer reaches your other Apple devices
  through the shared clipboard, and goes when Vulti quits. **The Linux part has
  not run on Linux.**

### L6. Picture key limits (`7fb0717`, `65a5ec6`, `e183634`)

Reading refuses a picture whose short side is under 103 pixels. Hiding refuses
one longer than about 7.7 to 1, or over 2^26 pixels. Reading gives up after a
fixed amount of work.

**Question:** is a picture that was slow but did read now given up on? The
author's tests found none; I did not search further.

### L7. Password health is stricter (`b0041a4`)

Eight sample passwords that only look strong were not called weak before, and
all are now. Of 200,000 generated passwords each, 186 of three bare words and
118 of two words with digits and a sign are called weak; none in the default
style.

Most fixes of this branch had no recorded failing run before. **I have now
made them:** `719958e` (2 tests), `3e2d1cd`, `01e27de` and `d623a18` (1 each)
fail on the commit before and pass after. For the rest:

| Commit | Before | After |
|---|---|---|
| `5d8ba54` | 20,000 characters: 1.67 s | 0.9 ms |
| `8b9bcd9` | a count beyond 64 bits hides a leak | found |
| `87a9c08` | `password!7`: "16 seconds" | "17 seconds" |
| `a776d35` | its memory test fails | passes |

### L8. Setup keys of odd length (`31341e3`, `8d68ec6`)

Taken as Google Authenticator takes them, by its author's account: what makes
no whole byte at the end is dropped. A mistyped key is therefore found out only
by its first code. Google's type 0 read as time-based is from memory.

### L9. Login pages (`f9a8c7e`, `683f4de`, `631efc7`)

- A long random part of a path (22 characters or more) cuts the address
  before it. Some real pages lose their end; the form shows what is kept.
- **The example pages in the tests are from memory**, not checked against the
  sites.
- A token already stored stays until that login is saved through the form.

### L10. Use history keeps days yet to come (`db71a0b`, `3c1d278`)

A clock that was wrong leaves days in the future. They are not deleted, because
a device cannot tell them from its own clock being behind; they go first when a
record is over 20,000 cells.

**Question:** leave it so? The alternative needs a time the vault vouches for.

### L11. CSV export (`f514cb2`, `d55e57c`, `25b552c`)

Every field with text is quoted. Codes and passkeys that cannot be exported
are counted, but **the counts reach no app**: `logins_csv` returns only the
text. A spreadsheet still runs a password that starts with `=`; the apps should
warn. Both need new text in every language.

### L12. Lost devices (`b78b416`, `f6bf460`)

A device's record may carry a new optional member, `s`. Old apps ignore it, and
drop it when they write the record. A damaged watermark counts as unknown.
"Not synced yet" is shown for a device without a time.

### L13. Which login a change from the browser reaches (`d1aa67f`, `6d4ee99`)

Edit and Save 2FA code now change a login of the page's own site, the one
saved for this very host first. On the Mac, Edit can also move a login to
another host of the same site; before, it said "saved" and did not move it.

- **Beside the shared domains of D0: they agree.** Both apps ask the core what a
  site is, so the new rule holds here too. Tried in Swift and Kotlin with one
  username at `acme.okta.com` and `evil.okta.com`: each page finds only its own
  login, and `third.okta.com` and `okta.com` find none.
- **A login moves only when the user types another site** in the form, with the
  vault unlocked and after the user check. An unchanged form never moves it.
- **One thing to look at:** that check says "Save acme.okta.com", the *old*
  site. It does not say where the login goes. This was so before for a move to
  a different domain. **Question:** should it name the new site too? It needs
  new text in every language.
- **Two logins with one username on one site**, `bank.com` and
  `login.bank.com`: on `www.bank.com` neither is preferred, so the first in the
  vault is changed. The user is not asked which. Seen in both languages.
- An agent with access to a login can also move it, to any site
  (`vulti_set_site`), with no further question. That is as documented and not
  new.
- **Reverting:** `6d4ee99` is clean; `d1aa67f` conflicts.

### L14. A question before two-device SSH keys stop working (`d5f4bfd`)

If a device with an old app takes part in adding a device or making an
emergency key, the vault loses its signing root. Each updated device that would
lose it now asks, before any device has saved. Cancel on one leaves all as they
were.

- I read the order in the Swift and Kotlin code: a guest asks before its
  "ready", the host after every "ready" and before it lets anyone save. Nothing
  sent has changed, and no cryptographic code.
- If only the old app's user is at hand, nobody is asked there: it cannot.
- "Refresh its key" has no such question on Windows and Linux, and no screen at
  all (by its author, not fixed).
- **Question:** is the text right? "SSH keys that two devices sign with stop
  working for good." It is in 10 languages; I did not check the translations.
- **Reverting** is clean, and the keys are then lost without a word.

### L15. The helpers between browser, agents and the Mac app (`7ed3e82`, `da1d982`)

`vulti-native-host` and `vulti-mcp` were largely rewritten. They pass messages
with passwords through memory that is wiped after each, and refuse one over
1 MiB without stopping.

- `da1d982`: after an update, the old helper hands its unanswered requests to
  the new one through a socket only they hold. Before, one request went through
  an environment variable, which the user's other programs can read. The new
  helper still accepts that from an older one, and wipes it.
- **A request may run twice**, if the app carried it out and closed before it
  answered. By reading; it was so before.
- **Not tried with signed helpers inside the real app.** The tests use an app
  that the harness plays. Windows and Linux have none of the wiping.
- **Reverting:** `da1d982` is clean; `7ed3e82` conflicts.

## Conflicts and how they were resolved

| Merge | Where | Both sides | Resolution |
|---|---|---|---|
| health onto login_page | SPEC.md 6.14 | The same rule in two wordings | health's, the fuller |
| hashes onto picture_key | picture `tests.rs` | Each added tests | Both kept |
| hashes onto totp | `totp.rs` | New crate names; wiped copies | Both: the new names in totp's code |
| apps onto extension-site | SPEC.md 8.4 | Each changed other rows | Row by row, the side that changed it |
| apps, last part (`cbe4a5b`); sync, last part (`85fbf7a`) | none | | |
| sync, joins (`2a0dfbf`) | `sync.rs`, two lines of the join | The deletion dated without overflow; dated by the login it deletes | Both, as the author says: `later(0, e.updated_at)` |

## Reconciliation commits

These fix what merged without a conflict but did not fit.

| | Commit | What |
|---|---|---|
| S1 | `a47449b` | Steam: totp and code_import refused it with different errors; now one |
| S2 | `73bd696` | small3's test did not build with harden-item |
| S3 | `5c1ccdb` | harden-merge's test did not build with harden-item |
| S4 | `c8f256b` | Two copies of the host reader; health uses login_page's |
| S5 | `6bbf6cc` | behind counts deletions as "newest + 1", which overflowed for a date merge now allows. A test failed before and passes after |
| S6 | `4231524` | Bindings made again by script |
| S7 | `ecc3a44` | **A real fault between two branches:** totp stores a key in one spelling, and the importers compared spellings, so a code kept as typed was imported twice. Failed before and passes after, in the Apple harness and on the desktop |
| S8 | `2f65fd6` | PQ-HYBRID.md, "Merging batches" |
| S9 | `4cbfba8` | Two lost-device tests expected dates that harden-merge (+2) and harden-sync (marker +1) now write otherwise. The counts they check are the same. Effect: a device can show one change missing until its next sync, when the newest change was a deletion |
| S10 | `b9f046a` | The companion patch for harden-quick, as its author wrote it (D0) |
| S11 | `09c1f2b` | The bindings' own checks expected the unpadded slot count |
| S12 | `a7ca1a9` | **Five pinned outputs of harden-hashes changed when harden-quick came in.** Cause: the padding draws more of the test's fixed random bytes, which moves everything after it. Shown by building the store with the old number of decoys: all pins hold, unchanged. No key, seal or hash differs |
| S13 | `b80e0e4` | The patch for harden-sync beside harden-quick, as its author wrote it (R1). harden-quick made each customer of a shared domain a site of its own; which copy an old device deletes is now read by the site that the old device sees |
| S14 | `5e81b86` | **A fault that a merge brought in:** harden-merge keeps every password a losing version had. The decoy vault's copies are versions too, so each password you replaced went into the history of the decoy's copy, which the code promises never to do. The newest copy now wins whole. The engine test for this failed and passes again; a new core test covers two devices. **Look at this one:** I wrote it |
| S15 | `9f7e2b6` | harden-sync's author reviewed S14 and found a hole: a decoy opened by its own password after a sync put the replaced password into the copy's history, and it stayed. The next real unlock now takes it out. Until then, whoever has the decoy's password can read that one old password. The patch is the author's; I saw its test fail before and pass after |

## Decisions resolved during the merge

- **Odd-length keys** are accepted: later commits of both branches replace
  their own earlier refusals.
- **Host reader:** login_page's was kept. It takes `a.0xfffffffff` for a name,
  which browsers refuse. `quick.rs` now has a better one, so there are two:
  let `login_page.rs` use that. Not done.
- **Setup key spelling** in imports: compared in the core's form (S7).
- **Slot count**: harden-quick's padding holds; the older checks follow it.

## Bindings

`scripts/build-bindings.sh` ran offline and exited with 0; its Swift and Kotlin
checks passed. The bindings edited by hand in harden-genpass had an old
checksum, so **an app built with them would have refused to start**. New since
then: `unrecorded_devices` and `DeviceBehind.unknown`. Generated again after
harden-sync and after harden-quick: no difference in the bindings.

## State of the tree

At the tip `9f7e2b6`, unless a line says otherwise.

| What | Result |
|---|---|
| Core, before (`336499a`) | 37 result lines, 391 passed, 0 failed, 4 ignored; no warnings |
| Core, after (`9f7e2b6`) | 69 result lines, 704 passed, 0 failed, 8 ignored; no warnings. The test `a_picture_made_to_be_slow_is_given_up_on` measures time: beside other work it once took 8.5 s, and may take 8. Alone it passes |
| Desktop | 409 tests, 0 skipped, 0 failures, 0 errors |
| Android unit tests | 39 tests, 0 skipped, 0 failures, 0 errors; without the step that checks for the phone's native libraries, which are not built in this worktree |
| Extension `sites.mjs` | 172 passed, 0 failed, 0 known gaps. The 5 that failed in the branch's report passed here three times, so machine load is the likely cause |
| Extension `frames.mjs` | 25 checks pass with the new app, 24 with the old |
| Extension `extension.mjs`, flow tests, i18n | all checks passed; 18 tests OK; 10 languages complete |
| Swift type checks | Mac, Phone, AutoFill, Share, MacAutoFill, Watch: 0 errors; 36, 40, 12, 10, 14 and 0 warnings |
| Apple harness | 31 sections, 2,436 checks, all pass, **see below** |
| Mac helpers | both build (release and debug); the harness's 10 checks on them pass |
| Engine suites | list 89, auto 325, add 129, emergency 139, prev 159, root 106, share 242 checks passed; whole run: all 1494 checks passed |
| Bindings script | at `09c1f2b`: exit 0, "all checks passed" for Swift and Kotlin. The later commits add nothing to what the bindings are made from |

**The Apple harness still needs an unlocked Mac.** It ran from a copy without
the file option "protected unless open". The Mac was locked, and macOS then
refuses to read such a file back; a two-line program shows the same. The
unchanged harness last passed at `3600228`, before harden-quick. Run it once
with the Mac unlocked.

The sections: import 111, list 121, fitted 7, auto-lock 4, auto 474, health 31,
fill 56, signing-root 17, share 220, key-change 64, add-device 5, emergency
118, agent 187, records 90, relay 44, items 70, files 83, locked-inbox 69,
locked-drop 58, backup 81, behind 4, join-steps 11, two-device 128, one-device
51, rename 20, refresh 20, cosigner 90, codes 121, login-asks 56, decoy-retired
15, helpers 10.

Core suites whose number changed (23 others are the same):

| Suite | Before | After | Ignored after |
|---|---|---|---|
| vulti-core src/lib.rs | 95 | 219 | 3 |
| vulti-core tests/activity_hardening.rs | new | 5 | 0 |
| vulti-core tests/backup.rs | 5 | 5 | 1 |
| vulti-core tests/code_import.rs | 12 | 29 | 0 |
| vulti-core tests/code_import_wipe.rs | new | 1 | 0 |
| vulti-core tests/csv_wipe.rs | new | 1 | 0 |
| vulti-core tests/deletions.rs | new | 1 | 0 |
| vulti-core tests/device.rs | 6 | 9 | 0 |
| vulti-core tests/flow.rs | 9 | 10 | 0 |
| vulti-core tests/folders.rs | 2 | 3 | 0 |
| vulti-core tests/fuzz.rs | new | 4 | 0 |
| vulti-core tests/gallery_memory.rs | new | 1 | 0 |
| vulti-core tests/genpass_memory.rs | new | 2 | 0 |
| vulti-core tests/hash_pins.rs | new | 9 | 0 |
| vulti-core tests/health_memory.rs | new | 2 | 0 |
| vulti-core tests/hosts.rs | new | 2 | 1 |
| vulti-core tests/idscan_wipe.rs | new | 2 | 0 |
| vulti-core tests/item_wipe.rs | new | 1 | 0 |
| vulti-core tests/merge.rs | new | 9 | 0 |
| vulti-core tests/merge_fleet.rs | new | 5 | 0 |
| vulti-core tests/merge_wipe.rs | new | 1 | 0 |
| vulti-core tests/pairing.rs | 10 | 11 | 0 |
| vulti-core tests/passkeys.rs | 6 | 10 | 0 |
| vulti-core tests/picture_key_quiet.rs | new | 1 | 1 |
| vulti-core tests/picture_key_wipe.rs | new | 1 | 0 |
| vulti-core tests/protocol_fuzz.rs | new | 9 | 0 |
| vulti-core tests/protocol_model.rs | new | 4 | 0 |
| vulti-core tests/protocol_wipes.rs | new | 6 | 1 |
| vulti-core tests/quick.rs | 11 | 18 | 0 |
| vulti-core tests/quick_wipe.rs | new | 1 | 0 |
| vulti-core tests/released_sites.rs | new | 2 | 0 |
| vulti-core tests/secret_debug.rs | new | 2 | 0 |
| vulti-core tests/share.rs | 5 | 6 | 0 |
| vulti-core tests/shared_hosting.rs | new | 8 | 0 |
| vulti-core tests/small_wipe.rs | new | 3 | 0 |
| vulti-core tests/stack_wipe.rs | new | 4 | 0 |
| vulti-core tests/sync.rs | 20 | 21 | 0 |
| vulti-core tests/sync_fuzz.rs | new | 4 | 0 |
| vulti-core tests/sync_hardening.rs | new | 30 | 0 |
| vulti-core tests/sync_released.rs | new | 4 | 0 |
| vulti-core tests/totp_wipe.rs | new | 1 | 0 |
| vulti-core tests/vault_wipe.rs | new | 7 | 0 |
| vulti-ffi src/lib.rs | 69 | 86 | 0 |
| vulti-ffi tests/picture_size.rs | new | 1 | 0 |
| vulti-host src/main.rs | 0 | 1 | 0 |
| vulti-relay src/main.rs | 8 | 9 | 0 |

### Not run, or not done

- **A full test run after every merge.** Every merge was checked to compile with
  its tests and without warnings, and the tests near it were run. The full suite
  ran only after harden-usage (400 passed), harden-login_page (410),
  harden-cproto (466) and harden-code_import (506), then near the end. So a
  commit in between may fail alone: known are two lost-device tests of
  vulti-ffi until `4cbfba8`, the hash pins from `e29478e` to `a7ca1a9`, and the engine test on
  the decoy's history, presumably from the merge of harden-merge, to `5e81b86`.
- No app, simulator, emulator or phone was started. The Linux clipboard code has
  not run on Linux, nor anything on Windows.
- `scripts/build-licences.py`: it downloads. `site/licences.txt` is out of date.
- The transports (tailcat, iroh) were replaced by stand-ins in the harness.
- The harness sections for tailcat, iroh, the network lab and the interop test,
  and the relays through signed helpers. No Xcode build of any app.
- The three-device model of harden-sync on this branch; only the fleet model of
  harden-quick was run here.

## Still wrong, and fixed by no branch

**Can lose or expose something**

- **What remains of R1 and R2**: a password in rare cases, until every device is
  updated, and rarer still after that (D11).
- **A device record from a later version is overwritten** by an older app's
  use history (`uses_entry` in vulti-ffi takes "cannot read" for "none").
- **A reshare** with a participant that lacks the signing root makes shares
  without it (`finalize_reshare`). Fixing it in the core would break vaults
  that have a device from before 0.1.13, so harden-apps adds a warning instead
  (`d5f4bfd`, L14). A device without the root still cannot take part in a
  key change where another has it (by the cproto report, case 3).
- **`updatedAt + 1` and `syncedAt + 300`** in the apps overflow for a date at
  the end of the range. Swift stops the app.
- **A stored token** in a login page is cleaned only by the form.

**Shows the wrong thing**

- The extension assumes 30 seconds for a code from another device
  (`background.js`, near line 1347), though the app now sends the length.
- `DeviceEntryNote` in vulti-ffi lacks `alt_hosts`.
- `missing_parts` of a Google export and the CSV counts reach no app.
- Two use records with one device id are both counted.

**Tidying**

- `sync.rs` has its own wipe for a login beside the one in `vault.rs`.
- `docs/AUDIT.md` B10 and V-26 are out of date.
- Vault contents are ordinary strings in the apps and cannot be wiped
  (`reports/hardening/apps.md`, section 4).
- `reports/hardening/apps.md`, section 7, lists small differences between the
  apps that are left as they are.

**Needs the owner and a cryptographer** (nothing was changed): points 1 to 14
in `reports/hardening/cproto.md`; 1 to 6 in `cvault.md`, among them the PBKDF2
rounds and that the signing root reveals a decoy vault; in `quick.md`, that
decoys can be told from real slots by comparing two copies of the file.

**Also for the cryptographer: someone who has the decoy's password can tell from
its raw records that it is a decoy** (by its author's report, not checked by
me). Copies carry no dates for single fields, as merged logins of a real vault
do. On screen nothing shows it, and without the decoy's password nothing
differs. More under "Can merging tell a decoy from a real vault?" in
`reports/hardening/sync.md`.

## Still to merge

No hardening branch is left. `patches/stored-hosts.patch` of harden-sync is not
applied here: it needs the site rule of `align-core`.

## Every commit

**harden-usage**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `a5e32f9` | Use history: a damaged number in a record is left out alone, never read as a smaller one | usage.rs, SPEC.md | parsing | low |  |
| `ce5aa57` | Use history: a day listed twice in a record is one day with both counts | usage.rs | parsing | low |  |
| `3c1d278` | Use history: an entry used while the clock was ahead is counted again once the clock is right | usage.rs, SPEC.md | behaviour | low |  |
| `db71a0b` | Use history: a full record loses only what is over, and days that never come before days counted | usage.rs, SPEC.md | behaviour | **look** | A record over 20,000 cells now drops days yet to come first; under that they stay (L10) |
| `52d58d5` | Use history: a use whose day left a full record is not counted a second time | usage.rs, SPEC.md | behaviour | low |  |
| `f0535dd` | Use history: the summary health reads is in the order of the ids, the same on every run | usage.rs | behaviour | low |  |
| `f4d743b` | Use history: a record whose start could not be read gets one again at its next use | usage.rs, SPEC.md | parsing | low |  |

**harden-login_page**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `8f2968d` | Login page: a mail address or a mailto: link is no longer taken for a sign-in address | login_page.rs, SPEC.md | parsing | low |  |
| `f9a8c7e` | Login page: only a host a browser takes is stored or opened, with an IPv6 address in its brackets | login_page.rs, SPEC.md | parsing | **look** | Hosts a browser refuses are no longer stored (L9) |
| `683f4de` | Login page: an IP address in disguise is shown as what it is, and is never a site's name | login_page.rs, SPEC.md | parsing | **look** | Its IPv4 reader is now the one health uses too (R2) |
| `28acbab` | Login page: an address near the length limit that was saved and then never opened opens again | login_page.rs, SPEC.md | parsing | low |  |
| `631efc7` | Login page: a session or token in an address's path or page parameters is no longer stored | lib.rs, login_page.rs, vault.rs, SPEC.md | behaviour | **look** | Long random parts of a path are cut; its example pages are from memory (L9) |
| `435892a` | Login page: tests that no credentials, backslash or control character gets past it | login_page.rs | tests, docs | low |  |
| `8b8302a` | Login page: what is dropped from an address leaves no copy in memory | login_page.rs | wipe, Debug | low |  |
| `c9d8299` | The spec says what a login page's site must be, and that Windows and Linux show it | SPEC.md | tests, docs | low |  |

**harden-genpass**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `7f55431` | Password strength: a time that rounds up to a full minute, hour, day or year says so | genpass.rs | behaviour | low |  |
| `4713bcc` | Generated passwords: the word list is split once, by the compiler | genpass.rs, genpass_memory.rs | panic, limits | low | Speed only; same words |
| `0be4f9c` | Generated passwords: no part of one stays behind in memory | genpass.rs, rng.rs, genpass_memory.rs | wipe, Debug | low |  |
| `332da6d` | Generated passwords: a test that every word, number and character is equally likely | genpass.rs | tests, docs | low |  |
| `65ca4bd` | AI agents: a new password of 6 to 10 words is made, as the agent's tools offer | vulti_ffi.kt, vulti_ffi.swift, genpass.rs, lib.rs | behaviour | low | Its hand-edited bindings were wrong; regenerated (see Bindings) |

**harden-csv**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `f514cb2` | CSV export: every field with text is quoted, so spaces of any kind, control characters and signs like = come back exactly | csv.rs, APP-UI.md, SPEC.md | behaviour | **look** | Every field with text is quoted (L11) |
| `d55e57c` | CSV export: a one-time code that makes no code on its own is left out, and the export says how many were | csv.rs, APP-UI.md, SPEC.md | behaviour | **look** | A code piece is left out; the count reaches no app yet (L11) |
| `898b5f7` | CSV export: a NUL in a field no longer ends the file early in another app | csv.rs, SPEC.md | parsing | low | NUL is dropped from a field |
| `689eb79` | CSV export: a code with an odd number of digits or no period gives the same codes in the other app | csv.rs | behaviour | low |  |
| `4c4db3a` | CSV export: a code whose issuer or account has a colon in it reads back with the same names | csv.rs | behaviour | low |  |
| `25b552c` | CSV export: the export says how many passkeys it left out | csv.rs, APP-UI.md, SPEC.md | behaviour | low | Count reaches no app yet |
| `856c831` | CSV export: the copies of the passwords made while the file is put together are wiped | csv.rs, csv_wipe.rs, SPEC.md | wipe, Debug | low |  |
| `3a7e3be` | CSV export: the documents say that retired logins are in the file | csv.rs, APP-PROTOCOL.md, APP-UI.md, SPEC.md | tests, docs | low |  |

**harden-idscan**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `722c67d` | Scan ID: a licence barcode with a letter such as Ñ in its first field no longer crashes | idscan.rs | panic, limits | low |  |
| `9da8034` | Scan ID: a date that is not in the calendar (31 February) is no longer read | idscan.rs | parsing | low |  |
| `4d003af` | Scan ID: a birth year's century no longer turns some hours before or after New Year | idscan.rs | behaviour | low |  |
| `a86f77d` | Scan ID: a passport that ran out last century, and a birth date later this year, read in the right century | idscan.rs, SPEC.md | behaviour | **look** | The century rule is ours, not ICAO's (D2) |
| `44bd131` | Scan ID: a passport or ID card is read only when every one of its check digits passes | idscan.rs, APP-UI.md, SPEC.md | parsing | **decide** | Every check digit must pass (D2) |
| `865cbcf` | Scan ID: a licence whose name has the letters of a marker, or one name only, reads right | idscan.rs | parsing | low |  |
| `81a6068` | Scan ID: a licence's issue date is no longer taken for the date of birth | idscan.rs, APP-UI.md | behaviour | low |  |
| `689c582` | Scan ID: a card's printed text is read without copying it for each label | idscan.rs | panic, limits | low | Speed; same answers on 5,954,464 inputs by its author |
| `76ab7ea` | Scan ID: the copies made while reading an ID are wiped | idscan.rs, idscan_wipe.rs | wipe, Debug | low |  |

**harden-cproto**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `ebd236d` | A pairing code's secret no longer shows when an offer is printed | pairing.rs | wipe, Debug | low |  |
| `c4aca67` | Pairing no longer leaves copies of a code's secret in freed memory | pairing.rs, protocol_wipes.rs | wipe, Debug | **look** | Wipes in crypto-bearing code; result unchanged (L1) |
| `25c96f1` | A pairing code's secret is wiped when its handshake ends | pairing.rs, protocol_wipes.rs | wipe, Debug | low |  |
| `f526246` | Dealing the Shamir key k no longer leaves a copy of k in freed memory | pq_share.rs, protocol_wipes.rs | wipe, Debug | **look** | Wipe in secret sharing; arithmetic unchanged (L1) |
| `8f78a0f` | A reshare no longer leaves a copy of a device's weighted share in freed memory | sharing.rs, protocol_wipes.rs | wipe, Debug | **look** | Wipe in secret sharing; arithmetic unchanged (L1) |
| `70bf368` | Sealing a co-signer's enrollment part no longer leaves the part in freed memory | cosign.rs, protocol_wipes.rs | wipe, Debug | **look** | Wipe in co-signing; bytes unchanged (L1) |
| `de0968f` | A session's receive counter no longer wraps around to its first message | pairing.rs, SPEC.md | panic, limits | **look** | Refuses at the last counter instead of wrapping (L1) |
| `17abc29` | A reshare from shares claiming the last epoch is refused instead of starting over at 0 | sharing.rs, flow.rs | panic, limits | **look** | Refuses at the last epoch instead of wrapping (L1) |
| `1f75b71` | Test: a FROST commitment leaves the signing share in freed memory (ignored, upstream) | protocol_wipes.rs | tests, docs | low | Ignored test of an upstream leak |
| `2e39c9e` | Test every order of delivery for two pairings, a session and two-device signing | protocol_model.rs | tests, docs | low |  |
| `1075ec8` | Test damaged and made-up messages against every pairing, sharing and signing parser | protocol_fuzz.rs | tests, docs | low |  |

**harden-small3**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `a3bfdab` | Device package: a card without a number is not sent | device.rs | behaviour | low |  |
| `2bacee1` | Device package: an entry with an item and a file keeps both | device.rs | behaviour | low |  |
| `122c800` | Device package: a file's folder is left out | device.rs | behaviour | low |  |
| `334aefc` | Files: a printed file reference no longer shows the file's key | blob.rs, folders.rs | wipe, Debug | low |  |
| `77e6396` | Files: one whose length is not the entry's is refused before it is decrypted | blob.rs, small_wipe.rs | panic, limits | low |  |
| `281bf05` | Saved changes: a printed note no longer shows its site, username or device | share.rs | wipe, Debug | low |  |
| `11be368` | Saved changes: a note's text is wiped after it is sealed or opened | share.rs, small_wipe.rs | wipe, Debug | low |  |

**harden-totp**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `b655b0a` | A one-time-code link for a kind of code Vulti does not make is refused, where it was saved as another kind and gave wrong codes | error.rs, totp.rs | parsing | **decide** | Steam links refused (D4) |
| `ec2f09f` | A one-time-code link that gives its key twice is refused, where the last one was taken without a word | totp.rs | parsing | low |  |
| `a3e7365` | A setup key with letters missing or mistyped at its end is refused, where it was saved and gave wrong codes | totp.rs | parsing | low | Replaced by 31341e3 |
| `3eae6e0` | A new code's setup key is stored in one form however it was typed or scanned; codes already stored stay as they are | totp.rs | format, sync | **look** | New keys stored in one spelling; needed a fix in the importers (S7) |
| `6dd57ab` | A one-time code's secret is wiped from the memory totp uses on the way, where copies of it were left behind | totp.rs, totp_wipe.rs | wipe, Debug | low |  |
| `f75b880` | A one-time code no longer shows its secret in a log or a debug line | totp.rs | wipe, Debug | low |  |
| `08cd442` | A shared login's one-time code that is with its owner says so, where it read as a damaged one | error.rs, totp.rs | behaviour | low |  |
| `8ba3434` | A one-time-code link in capitals, as some QR codes hold it, is read | totp.rs | parsing | low |  |
| `a851900` | A card's CVV piece and a one-time code's piece no longer join to a wrong value | totp.rs | panic, limits | low |  |
| `00854aa` | The spec says exactly what one device's piece of a code gives away | totp.rs, SPEC.md | tests, docs | low |  |
| `31341e3` | A setup key of an odd length, as some sites give, is taken and gives the codes other authenticators do; dashes are passed over | totp.rs, totp_wipe.rs | parsing | **look** | Odd-length keys accepted (L8) |
| `5c9db35` | An exported one-time code reads back with the issuer it had, spaces and all | totp.rs | behaviour | low |  |

**harden-code_import**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `5c8d061` | Importing codes: a link is read whatever case its scheme and type are in, by the same rules as every other export, and the secrets read on the way are wiped | code_import.rs, code_import_wipe.rs | parsing | low |  |
| `c651f77` | Importing codes: a code that is not 6 to 8 digits long is skipped, where it was saved with another length and gave wrong codes | code_import.rs | parsing | low |  |
| `e6f9c53` | Importing codes: a code whose digits, period, type or algorithm do not read is skipped, where the usual ones were taken and gave wrong codes | code_import.rs | parsing | low |  |
| `713a8d3` | Importing codes: only the names apps write for SHA-1, SHA-256 and SHA-512 are taken for them | code_import.rs | parsing | low |  |
| `52b1c2a` | Importing codes: a code from Google Authenticator that is not time-based, and a Steam code in a time-based link, are skipped | code_import.rs | parsing | **look** | Google type 0 taken as time-based is from memory (L8) |
| `eb03cc3` | Importing codes: a code whose secret has letters missing or wrong at its end is skipped, and a secret is saved in one form | code_import.rs | parsing | low | Replaced by 8d68ec6 |
| `617e0ae` | Importing codes: a Google transfer code with anything wrong in its base64 is refused, where the rest of it was ignored | code_import.rs | parsing | low |  |
| `9428d9a` | Importing codes: a damaged Google transfer code in a file no longer keeps the others out | code_import.rs, APP-UI.md | behaviour | low |  |
| `2c7289d` | Importing codes: a file with some of a Google export's transfer codes says how many are missing | code_import.rs | behaviour | low | The count reaches no app yet |
| `2f07ffa` | Importing codes: an encrypted export is said to be encrypted, never read as one with no codes or with some of them | code_import.rs | parsing | low |  |
| `7147a18` | Importing codes: a code that is in a file twice is imported once | code_import.rs | behaviour | low |  |
| `ddf72eb` | Importing codes: placing many codes in a large vault no longer takes seconds | code_import.rs, code_import_wipe.rs | panic, limits | low |  |
| `ad699a5` | Importing codes: a code with the secret of one in the vault but another length, period or algorithm is no longer taken for the same | code_import.rs | behaviour | low |  |
| `415b5c7` | Importing codes: a file far larger or stranger than any app writes is refused at once | code_import.rs, code_import_wipe.rs | panic, limits | low |  |
| `22a7a46` | Importing codes: a secret in a damaged link is never shown in the list of codes left out, nor any secret in a log | code_import.rs, code_import_wipe.rs | wipe, Debug | low |  |
| `6269ed6` | Importing codes: a file of thousands of long or repeated codes no longer takes seconds | code_import.rs | panic, limits | low |  |
| `3b61164` | Importing codes: the test of a large vault fails if a login's site is worked out for every code again | code_import.rs | tests, docs | low |  |
| `8d68ec6` | Importing codes: a code whose secret has an odd length, as some sites give, is imported and gives the codes the other app does | code_import.rs, code_import_wipe.rs | parsing | **look** | Odd-length keys accepted (L8) |
| `6fa515b` | A Steam code link is refused | totp.rs, code_import.rs | tests, docs | low |  |

**harden-item**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `cbbbda1` | Items: a log or a panic can no longer show a card number, a password or a key | item.rs | wipe, Debug | low |  |
| `a0823fe` | Wi-Fi codes: every network name and password is read as it was written | item.rs | parsing | **look** | Wi-Fi codes escape rules |
| `b5f827c` | Cards: a title never shows a whole number | item.rs | behaviour | low |  |
| `a912711` | Cards: UnionPay numbers starting 81 and Diners Club numbers starting 3095 are recognised | item.rs | behaviour | **decide** | Ranges from memory, unverified (D3) |
| `c19f001` | SSH and secret keys: a pasted key never becomes the item's name | item.rs | behaviour | low |  |
| `b6691e1` | Search finds a card by its network and a secret key by its type | item.rs | behaviour | low |  |
| `2331d2a` | Items: moved whole out of the core, so that they can be wiped | sync.rs, lib.rs | wipe, Debug | low |  |
| `c051c71` | Items: card numbers, passwords and keys are wiped from memory once an item is no longer used | item.rs, item_wipe.rs, quick_agrees.rs | wipe, Debug | low | Its Drop broke three other branches' tests (S2 to S4) |
| `3af3a54` | Docs: what a locked device and a member see of an item is said as it is | item.rs, APP-PROTOCOL.md, SPEC.md | tests, docs | low |  |
| `778e840` | Items: a damaged item leaves nothing in memory either | item.rs, item_wipe.rs | wipe, Debug | low |  |

**harden-merge**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `5fe7173` | A password changed on two devices before they sync is kept from both, one of them in the login's history | merge.rs, mod.rs, merge_fleet.rs, sync.rs, vault_v3.rs and 1 more | format, sync | **decide** | Merge dates: winner + 2 (D1) |
| `db2cf8c` | The later of two equal changes to a login counts, so an older change that arrives afterwards no longer wins | merge.rs, SPEC.md | format, sync | **look** | (D1) |
| `65620c2` | A login keeps the date it was first added when versions made apart are merged | merge.rs, sync.rs, SPEC.md | format, sync | low | Keeps the earliest added date |
| `23bc190` | Two changes of one field in the same second end the same whichever devices sync first | merge.rs, sync.rs, merge_fleet.rs, SPEC.md | format, sync | **look** | Ties decided by value, not by who synced first (D1) |
| `0b2a8aa` | Putting together no logins gives none instead of ending the app | merge.rs, sync.rs, merge_fleet.rs | panic, limits | low |  |
| `44c8ea5` | Versions of a login dated by a clock at the end of its range merge instead of failing the unlock | merge.rs, sync.rs, merge_fleet.rs | panic, limits | **look** | Belongs with harden-sync 70a7bba (S5) |
| `4e58bf5` | Merging a login's versions leaves no password, note, code secret or card number behind in memory | merge.rs, merge_wipe.rs | wipe, Debug | low |  |
| `f20e784` | Which earlier passwords a login remembers no longer depends on the order its devices sync | merge.rs, merge_fleet.rs, SPEC.md | format, sync | **look** | (D1) |

**harden-health**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `5d8ba54` | Password health: a very long password no longer holds up the report | health.rs, SPEC.md | panic, limits | low | Failing-before now shown |
| `87a9c08` | Password health: every device and every build gives a password the same strength | health.rs, SPEC.md | behaviour | low | Failing-before now shown |
| `719958e` | Change password on site: only a host a browser takes is opened, with an IPv6 address in its brackets | health.rs, SPEC.md | parsing | low | Failing-before now shown |
| `3e2d1cd` | Password health: every device lists the logins in the same order | health.rs, SPEC.md | behaviour | low | Failing-before now shown |
| `8b9bcd9` | Breach check: a reply cannot hide a leaked password or hold up the report | health.rs, SPEC.md | panic, limits | low | Failing-before now shown |
| `b0041a4` | Password health: passwords that only look strong are called weak | health.rs, common.txt, APP-UI.md, SPEC.md | behaviour | **look** | More passwords called weak (L7) |
| `a776d35` | Password health: a test that no password or hash is left in memory or printed | health_memory.rs, SPEC.md | tests, docs | low |  |
| `7c032bc` | Password health: the documentation says why /.well-known/change-password is not opened | health.rs, SPEC.md | tests, docs | low |  |
| `01e27de` | Change password on site: a site with a space inside it gives no address | health.rs | parsing | low | Failing-before now shown |
| `d623a18` | Password health: a generated password with digits in a row is not called weak for them | health.rs | behaviour | low | Failing-before now shown |

**harden-behind**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `af6bbaf` | Lost-device card: every app lists the same devices in the same order, each once | behind.rs | behaviour | low |  |
| `e287640` | Lost-device card: never asks about a co-signer or an emergency key | behind.rs | behaviour | low |  |
| `03e64b5` | Devices that fall behind: the most a count can say is tested | behind.rs | tests, docs | low |  |
| `deb0c38` | Devices that fall behind: a deletion counts as a change | sync.rs, behind.rs, lib.rs, SPEC.md | behaviour | low |  |
| `b78b416` | Devices that fall behind: a damaged watermark counts as unknown, not as up to date | behind.rs, lib.rs, SPEC.md | format, sync | **look** | Watermark text read strictly (L12) |
| `f6bf460` | Lost-device card: a device whose clock was once wrong is no longer hidden by it | behind.rs, lib.rs, SPEC.md | format, sync | **look** | New optional member in a record's notes (L12) |
| `3cbbc3b` | Devices that never synced: the core names them, so their month can start | behind.rs, SPEC.md | format, sync | **decide** | No app calls it yet (D7) |
| `3764974` | Comments on the lost-device card name the spec section it is in | Controller.kt, Model.kt, VaultList.kt, VaultSession.kt, BehindTest.swift and 3 more | tests, docs | low |  |
| `eabe8e0` | Lost-device card: two records of one device that differ only in what is known read the same in any order | behind.rs | behaviour | low |  |

**harden-picture**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `f591ace` | Picture key: a point very far outside a picture reads as outside | image.rs | panic, limits | low |  |
| `50c7385` | Picture key: a picture one pixel wide or high is resized, not a crash | image.rs | panic, limits | low |  |
| `b3c739e` | Picture key: a crop past a picture's edge stops at the edge | image.rs | panic, limits | low |  |
| `654b224` | Picture key: an endless blur and an empty picture have a result | image.rs | panic, limits | low |  |
| `fb468d5` | Picture key: noise of more than 31 octaves scales each one right | image.rs | panic, limits | low |  |
| `4676031` | Picture key: a picture has a largest size, 2^29 pixels | image.rs | panic, limits | low |  |
| `1c57738` | Picture key: a transform of a size it cannot take leaves its input alone | fft.rs | panic, limits | low |  |
| `6b3a4cc` | Picture key: a pixel that is not a number stops before the reader's search | image.rs | panic, limits | low |  |
| `490e679` | Picture key: work on rows of no width does nothing | par.rs | panic, limits | low |  |
| `ba50605` | Picture key: a random place in nothing is 0, not a crash | mod.rs | panic, limits | low |  |
| `6299001` | Picture key: a system that starts no more threads slows it, not stops it | par.rs | panic, limits | low |  |
| `3cb7aae` | Picture key: reading a picture leaves no copy of its key in the decoder | conv.rs | wipe, Debug | low |  |
| `bcfd1b8` | Picture key: a 32-bit watch's largest picture is one it can allocate | image.rs | panic, limits | low |  |

**harden-picture_gallery**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `a5f1214` | Picture key: a gallery picture of no size, or too large, is empty, not a crash | gallery.rs | panic, limits | low |  |
| `9b9ed97` | Picture key: a gallery picture is drawn in an eighth of the memory | gallery.rs, gallery_memory.rs | panic, limits | low | Memory; same picture |
| `f5ac6a3` | Picture key: a gallery picture is the same at any size | gallery.rs | behaviour | **look** | Changed noise (D6) |
| `07cc7e6` | Picture key: a gallery picture is the same whatever the build and system | gallery.rs, SPEC.md | behaviour | **look** | Changed noise in the last place (D6) |
| `86df0fd` | Picture key: the trees of a gallery picture stand where its thumbnail's do | gallery.rs | behaviour | **decide** | Five pictures visibly differ (D6) |
| `2985fa6` | Picture key: a screenshot of a very wide picture shows a line of it | attack.rs | tests, docs | low |  |
| `44cd2bd` | Picture key: a photo of a print from any distance and lean has a result | attack.rs | tests, docs | low |  |
| `b373506` | Picture key: the check photographs a print at the same angle in every build | attack.rs | tests, docs | low |  |

**harden-picture_key**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `7fb0717` | Picture key: a strip or a dot of a picture is refused at once, not after minutes or by a crash | embed.rs, mod.rs, read.rs, tests.rs, SPEC.md | parsing | **look** | Size and shape rules (L6) |
| `65a5ec6` | Picture key: only the whole of a picture is read or marked | embed.rs, mod.rs, read.rs, tests.rs, lib.rs and 1 more | parsing | low |  |
| `494a222` | Picture key: a tile with no area is passed over, not worked out past the end of the numbers | read.rs | panic, limits | low |  |
| `827627a` | Picture key: a shipped app says nothing of where in a picture a key is | read.rs, picture_key_quiet.rs | wipe, Debug | low |  |
| `e183634` | Picture key: a picture made to be slow is given up on, and one on a page of text reads sooner | read.rs, tests.rs, SPEC.md | panic, limits | **look** | Work budget (L6) |
| `b548ef3` | Picture key: the documents say the picture's check finds errors and proves nothing | mod.rs, SPEC.md | tests, docs | low |  |
| `1b34077` | Picture key: hiding and reading leave no copy of the key behind, and none is printed | embed.rs, mod.rs, read.rs, tests.rs, picture_key_wipe.rs | wipe, Debug | low |  |

**harden-hashes**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `a88fdc7` | Tests: pin the bytes of every use of SHA-1, SHA-2, HMAC and HKDF | emergency.rs, tests.rs, hash_pins.rs | tests, docs | low | Read this before 917fc4e |
| `917fc4e` | Hashes: sha1 0.11, sha2 0.11, hkdf 0.13 and hmac 0.13, which use the processor's SHA instructions | Cargo.lock, Cargo.toml, activity.rs, emergency.rs, totp.rs and 2 more | format, sync | **decide** | Two new crate versions; licence page (D5) |

**harden-cvault**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `71d81cb` | Debug output of a login, an earlier password or an unlock contribution no longer shows it | unlock.rs, vault.rs, secret_debug.rs | wipe, Debug | low |  |
| `429319e` | Locking the vault wipes every login it had read, not only the keys | vault.rs, vault_wipe.rs | wipe, Debug | low |  |
| `dafd447` | Opening a login leaves no copy of it in freed memory | vault.rs, vault_wipe.rs | wipe, Debug | low |  |
| `02aa222` | Saving a login leaves no copy of it in freed memory | vault.rs, vault_wipe.rs | wipe, Debug | low |  |
| `d4b66fb` | A card's CVV and PIN and a whole one-time code are wiped once a quick store has its pieces | vault.rs, vault_wipe.rs | wipe, Debug | low |  |
| `64fb6d2` | Changing a password leaves no earlier ones in freed memory | vault.rs, vault_wipe.rs | wipe, Debug | low |  |
| `6818e3a` | Making a one-device emergency code leaves no share in freed memory | emergency.rs, vault_wipe.rs | wipe, Debug | low |  |
| `869da59` | Many custom labels no longer stall the label menu | vault.rs | panic, limits | low |  |
| `dfab87e` | Keys used to open the vault or a login are overwritten on the stack too | emergency.rs, seal3.rs, unlock.rs, vault.rs, vault3.rs and 1 more | wipe, Debug | **look** | Stack overwrite (L2) |

**harden-extension-site**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `b6fb85e` | Extension: the app says which hosts are one site, so a frame of another owner's never gets a page's login or card | BrowserRelayTest.swift, BrowserBridge.swift, quick.rs, main.rs, BrowserBridge.kt and 9 more | behaviour | **look** | Credential leak; release note (L3) |
| `fa5a0a0` | Extension: what a site shows in a sandbox gets none of its logins or cards | SPEC.md, background.js, frames.mjs | behaviour | **look** | (L3) |
| `bf85d1f` | Extension: Fill card no longer fills a payment provider's frame inside another company's frame | SPEC.md, background.js, frames.mjs | behaviour | **look** | (L3) |
| `ee336aa` | Extension: Fill card fills only the card boxes you can see | SPEC.md, background.js, frames.mjs | behaviour | **look** | (L3) |
| `9c9e797` | Extension: a page that moves to another site while the popup is open gets nothing meant for the first | SPEC.md, background.js, popup.js, README.md, extension.mjs and 1 more | behaviour | **look** | (L3) |

**harden-apps**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `8f9e09e` | Import: spaces at the ends of a password or a note are kept, and Android, Windows and Linux keep the login page | PasswordImport.kt, ImportTest.swift, PasswordImport.swift, CoreUnitTest.kt, APP-UI.md and 1 more | behaviour | low |  |
| `5dd16b8` | Android, Windows and Linux: the 2FA filter, the search and the shared segment show what the iPhone and Mac show | Units.kt, VaultList.kt, ListModel.kt, ListTest.swift, EntryList.swift and 2 more | app UI | low | Its notes search was taken out again by 2b7bc72 |
| `d497540` | A password made for a site's length limit is as strong as it says: none is thrown away for being too long | AgentTest.swift, main.swift, AgentRotation.swift, AgentRotations.kt, FittedPasswordTest.kt and 2 more | behaviour | **look** | How fitted passwords are made (L5) |
| `54356f4` | Auto-lock waits for a pair, a share or an ask on every device, and a bot that keeps asking can't hold the vault open | Units.kt, Controller.kt, AutoLock.kt, AutoLockTest.swift, main.swift and 9 more | behaviour | **look** | Auto-lock (L5) |
| `b196da4` | Import: both importers read every file the same way, and one with no passwords in it says so | Controller.kt, Export.kt, Model.kt, ListModel.kt, PasswordImport.kt and 18 more | behaviour | low |  |
| `1c8291d` | A login saved for an IPv6 address keeps the whole address: its last part is not taken for a port | PasswordImport.kt, QuickTier.swift, CoreUnitTest.kt | parsing | low |  |
| `2b7bc72` | The list sorts, searches and names file sizes alike on every platform, no login drops out of sort Label, and a search leaves a login's notes out | Units.kt, ListModel.kt, Words.kt, ListTest.swift, EntryList.swift and 4 more | app UI | **decide** | iPhone and Mac no longer search login notes (D8) |
| `211f5a6` | A sign-in token kept in an old login page is neither shown nor given to an agent | EntryScreens.kt, ListModel.kt, ListTest.swift, AgentRotation.swift, EntryList.swift and 7 more | behaviour | low |  |
| `36f27a1` | A card's label never shows its whole number, however short the number is | CardFill.kt, Screens.kt, Items.kt, CardFillTest.kt, ListTest.swift and 3 more | app UI | low |  |
| `da837c4` | Breach check: a reply over 1 MiB is a failed check, read no further, and no redirect takes a prefix to another server | Health.kt, HealthTest.swift, BreachCheck.swift, BreachReplyTest.kt, SPEC.md | panic, limits | low |  |
| `18e13a5` | Android, Windows and Linux: a malformed number or \u escape in a message is refused, not guessed at | Json.kt, SecrecyTest.kt | parsing | low |  |
| `b21e61d` | The browser is told how long the next code from another device lasts, and the Mac no longer takes every code for a 30-second one | AutoSyncTest.swift, AutoSync.swift, BrowserBridge.swift, CodeAsks.swift, BrowserBridge.kt and 2 more | behaviour | low | Extension still assumes 30 s in one place |
| `81cb01a` | No log line or error can carry a password, a code or a key by accident: what holds one prints only its name | Controller.kt, ShareActivity.kt, Model.kt, AutoSync.kt, CodeImport.kt and 21 more | wipe, Debug | low |  |
| `42bfa11` | Android keeps every screen but a named few out of screenshots, and the iPhone's app switcher shows a blank page, not a code or a key | Controller.kt, MainActivity.kt, ScreenSecrecyTest.kt, VultiPhoneApp.swift | app UI | **look** | Android refuses screenshots of all but named screens (L5) |
| `c165b7a` | Locking also forgets codes being imported, the search and the lists kept to save time | Controller.kt, AppModel.swift | wipe, Debug | low |  |
| `6c54802` | A copied password is marked for Mac and Linux clipboard managers to leave out, stays on this Mac, and goes when Vulti quits | ListTest.swift, VultiMacApp.swift, Clipboard.swift, PLATFORM-TESTING.md, DesktopModel.kt and 4 more | behaviour | **look** | Copied secrets no longer reach other Apple devices; Linux part not run on Linux (L5) |
| `2c436f9` | The dev host compiles on Windows | main.rs | tests, docs | low | Dev tool |
| `a1bac7f` | desktop/README.md: the layout names the remote agent, and where the password import really is | README.md | tests, docs | low |  |
| `b41bc27` | SPEC.md 8.4 and the bridge's own notes list every message and field the browser extension uses | BrowserBridge.swift, BrowserBridge.kt, SPEC.md | tests, docs | low |  |
| `7f39618` | Card scan: the comment says what the code does, a date's label may be on the line before | CardScan.swift | tests, docs | low |  |
| `0740d38` | Android: what is typed in a form stays in Vulti, not in the state the system keeps for its screens | AndroidManifest.xml, MainActivity.kt, EntryScreens.kt, Screens.kt, VaultList.kt | app UI | low |  |
| `f902506` | iPhone and Mac: a site loses its leading www. whatever character follows, as on Android | ImportTest.swift, ListTest.swift, AgentRotation.swift, EntryList.swift, QuickTier.swift and 1 more | parsing | low |  |
| `71f0307` | iPhone and Mac: two sites, usernames or passwords that only look the same are no longer taken for one | HealthTest.swift, ImportTest.swift, ListTest.swift, HealthModel.swift, PasskeyList.swift and 1 more | behaviour | low |  |
| `0b6c407` | Android, Windows and Linux: folders alike but for case keep one order, the one iPhone and Mac show | Units.kt, ListModel.kt, LongListTest.swift, LongListTest.kt, APP-UI.md | app UI | low |  |
| `994784f` | Two folders whose names only look the same are both listed on iPhone and Mac, each with its own files | LongListTest.swift, EntryList.swift, AppModel.swift, VaultViews.swift | behaviour | low |  |
| `f3c63e8` | A computer sends an account on it each change to what is shared once, also when your other computer sent it first | ShareTests.kt, VaultSession.kt, AutoSyncTest.swift, ShareTest.swift, main.swift and 4 more | format, sync | **look** | What one computer records about packages it sent (L4) |
| `21bf9f6` | A login saved from the browser on Windows and Linux keeps the page it was saved on, as on the Mac | Quick.kt, BrowserBridge.kt, DesktopModel.kt, BrowserBridgeTest.kt, DesktopLoopbackTest.kt and 2 more | behaviour | low |  |
| `d1aa67f` | Edit and Save 2FA code from the browser change the login Fill found, never a passkey, note or retired login with the same username | ListModel.kt, FillTest.swift, BrowserService.swift, BrowserBridge.swift, QuickTier.swift and 2 more | behaviour | **look** | Which login an Edit from the browser changes (L13) |
| `6d4ee99` | A login moved to another host of the same site from the browser moves on the Mac too, as the extension says | FillTest.swift, BrowserService.swift, BrowserBridge.swift | behaviour | **look** | "Same site" beside the shared domains of D0 (L13) |
| `0342b56` | Save 2FA code on Windows and Linux finds the setup code beside another QR code in the same picture | BrowserBridge.kt, QrCodes.kt, DesktopLoopbackTest.kt | behaviour | low |  |
| `d5f4bfd` | Adding a device or making an emergency key with an old app asks before two-device SSH keys stop working | DeviceTests.kt, Harness.kt, LoopbackTest.kt, SigningRootTests.kt, Controller.kt and 33 more | behaviour | **look** | A new question before a key change (L14) |
| `03618e9` | Tests: the share loop counts only the new account's packages, and the signing root test is in the Xcode project | ShareTest.swift, project.pbxproj, DesktopLoopbackTest.kt | tests, docs | low |  |
| `7bdb1a8` | An agent's request gets its id back exactly as it was sent, and no id ends vulti-mcp | Json.kt, AgentTest.swift, HelpersTest.swift, main.swift, AgentService.swift and 12 more | parsing | low |  |
| `7ed3e82` | The Mac's browser and agent helpers wipe each message once it is passed on, and refuse one over 1 MiB without stopping | HelpersTest.swift, Relay.swift, main.swift, project.pbxproj, project.yml and 1 more | wipe, Debug | **look** | Rewritten helper that browser messages with passwords pass through (L15) |
| `da1d982` | An agent's requests all get through when Vulti updates while they come in, and none is where other programs can read it | HelpersTest.swift, main.swift, SPEC.md | behaviour | **look** | Requests handed to the updated helper (L15) |
| `685ddc7` | Vulti tells an agent what it really did with a note, an edit or a moved secret, and refuses a note it cannot read | AgentTest.swift, main.swift, AgentMCP.swift, AgentRotation.swift, AgentMcp.kt and 6 more | behaviour | low |  |
| `17f022f` | Tests: the engine's full run includes the signing root | LoopbackTest.kt | tests, docs | low |  |

**harden-sync**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `70a7bba` | A login dated by a clock at the end of its range no longer stops an unlock or loses a save | sync.rs, sync_hardening.rs | panic, limits | low |  |
| `16619f3` | A record damaged in one device's file no longer deletes that login on every device | sync.rs, sync_hardening.rs | format, sync | **look** | What syncs changes (L4) |
| `c2b1af2` | A damaged retirement in one device's file no longer ends its syncing for good | sync.rs, sync_hardening.rs | format, sync | low |  |
| `b2fcc1a` | A message that is refused changes nothing in the log | sync.rs, sync_hardening.rs | format, sync | low |  |
| `53df78f` | Old signed batches sent again no longer pile up in the log | sync.rs, sync_hardening.rs | format, sync | low |  |
| `95b3a4a` | Working out what a new device lacks no longer takes minutes in a vault used for years | sync.rs, sync_hardening.rs | panic, limits | low |  |
| `cc691b4` | A vault with tens of thousands of old versions can still be sent to a new device | sync.rs, sync_hardening.rs | format, sync | **look** | Several signed batches where there was one (L4) |
| `0a7edb6` | Many saves waiting for review no longer make every unlock slow | sync.rs, sync_hardening.rs | panic, limits | low |  |
| `b31919a` | A login written by a later version in a way this one cannot read is no longer deleted everywhere | sync.rs | format, sync | **look** | What syncs changes (L4) |
| `8851fa1` | Several locked saves for one new login keep what each of them set | sync.rs, sync_hardening.rs, SPEC.md | format, sync | low |  |
| `21e8f26` | Keep both keeps both logins when the first was saved while locked | sync.rs, sync_hardening.rs, SPEC.md | format, sync | **look** | The cause of R1, put right by `abbce4e` (R1) |
| `861b749` | A login's label is no longer cleared, nor its notes asked to be, by a save that had none | sync.rs, sync_hardening.rs | format, sync | low |  |
| `5f82c4d` | A login added on two devices keeps its 2FA code when the two become one | sync.rs, sync_hardening.rs, SPEC.md | format, sync | low |  |
| `2d2de44` | Deleting a login removes its 2FA code and passkey from the vault, and a file's key | sync.rs, sync_hardening.rs, SPEC.md | format, sync | **look** | Deletion markers rewritten (L4) |
| `09b5be2` | An edit that a deletion beat does not come back with a later one | sync.rs, sync_hardening.rs, SPEC.md | format, sync | **look** | What syncs changes (L4) |
| `a0bde25` | Deleting a login also drops the changes to it that were waiting for review | sync.rs, sync_hardening.rs, SPEC.md | format, sync | **look** | What syncs changes (L4) |
| `283f5af` | The same waiting change is asked about once | sync.rs, sync_hardening.rs | format, sync | low |  |
| `a98ba3b` | The label of a login saved while locked is cleaned like any other | sync.rs, sync_hardening.rs | parsing | low |  |
| `47f4a47` | A log or a panic can no longer show the passwords of a vault that was just read | sync.rs, sync_hardening.rs | wipe, Debug | low |  |
| `46869a6` | Old versions of a login are wiped from memory once a vault is read | sync.rs | wipe, Debug | low |  |
| `0a06dc1` | An activity record dated by a clock at the end of its range no longer stops the unlock | activity.rs, activity_hardening.rs | panic, limits | low |  |
| `b843a62` | Activity dated years ahead no longer pushes every real event out of the list for good | activity.rs, activity_hardening.rs, SPEC.md | behaviour | low |  |
| `a2eb475` | One long or damaged event no longer empties the activity list | activity.rs, activity_hardening.rs | panic, limits | low |  |
| `6c76e2f` | The keys that hide which activity is the decoy's are wiped after use | activity.rs | wipe, Debug | low |  |
| `ded5055` | Every parser of sync and the activity log is fuzzed | sync_fuzz.rs | tests, docs | low |  |
| `ec105c8` | Three devices that delete, edit and save a login again end with one vault: tested in every order | deletions.rs | tests, docs | low |  |
| `abbce4e` | A login no longer vanishes when an updated and a released device both tidy it | sync.rs, released-fold.json, sync_released.rs, SPEC.md | format, sync | **look** | The R1 fix: which of two entries for one login stays (R1) |
| `df17d0d` | An edit of a login's early copy is no longer lost when another device folds it | sync.rs, sync_hardening.rs | format, sync | **look** | A folded copy's deletion is dated by the copy (R1) |
| `5613a63` | A login keeps the earlier passwords of the early copy folded into it | sync.rs, sync_hardening.rs | format, sync | **look** | Its earlier passwords go to the login's history (R1) |
| `13ec46e` | A save waiting for review no longer names a login folded away in the same read | sync.rs, sync_hardening.rs | behaviour | low |  |
| `f17ee6e` | Sort a login's earlier passwords the way clippy asks | sync.rs | tests, docs | low | Style only |
| `fd6f0f7` | A new password is no longer lost when its login is joined to another elsewhere | sync.rs, sync_hardening.rs | format, sync | **look** | The R2 fix: a joined login's deletion is dated by that login (R2) |
| `8449246` | The password of a folded copy is no longer dropped once its login is renamed | sync.rs, sync_hardening.rs | format, sync | **look** | A fold's review Edit survives the fold's own deletion |
| `7232027` | Saves for a login that was renamed since all leave their passwords | sync.rs, sync_hardening.rs | format, sync | low |  |
| `7ff5c92` | A waiting change is not dropped when its login was joined to another | sync.rs, sync_hardening.rs | format, sync | **look** | A guess from dates: a delete by a device whose clock is behind passes for a join (R2) |

**harden-quick**

| Commit | Effect | Files | Class | Risk | Note |
|---|---|---|---|---|---|
| `5d83c99` | Quick tier: an IP address written in octal, hex or short form is that address, not a site shared with others | quick.rs, SPEC.md | parsing | **look** | Moves stored logins of odd addresses to another site (D0) |
| `39c00a8` | Passkeys: an IP address in short, octal or hex form is no passkey's site, like any other address | passkey.rs, passkeys.rs | parsing | low |  |
| `21e154a` | Quick tier: only the one trailing dot of a full name is dropped, and the host rule is held to a browser's | quick.rs, hosts.json, hosts.mjs, hosts.rs, SPEC.md | parsing | low |  |
| `2e56ceb` | Quick tier: the number of slots no longer gives away how many sites there are | quick.rs, sync.rs, SPEC.md | format, sync | **decide** | How the quick store hides its size (D9) |
| `d529ca8` | Get while locked: a login saved for a site finds its own row, not a note or card with that title | quick.rs | behaviour | low |  |
| `5cf562b` | Passkeys: one saved while locked goes where its sign-in looks for it, whatever site it was saved from | quick.rs, passkeys.rs | behaviour | low |  |
| `d265aea` | Passkeys: a retired one is no longer offered by the system | passkey.rs, passkeys.rs | behaviour | low |  |
| `6bbea79` | Passkeys: a credential id longer than WebAuthn allows is refused, not cut to a broken registration | passkey.rs, passkeys.rs | parsing | low |  |
| `e5eac7c` | Quick tier: what a Get finds is never printed: no password, note, card or ID in a log line | quick.rs | wipe, Debug | low |  |
| `50f355d` | Quick tier and passkeys: passwords, notes and private keys leave no copy in freed memory | passkey.rs, quick.rs, quick_wipe.rs | wipe, Debug | **look** | Wipes around passkey and slot keys; same bytes stored, by its author |
| `5a2ad6d` | SSH: a user name or namespace with characters nobody sees, or that turn the text around, is not signed | ssh.rs, SPEC.md | parsing | **decide** | SSH names with invisible characters refused (D10) |
| `dc53558` | Backup: one too large to be restored is refused when it is made, not when it is needed | backup.rs | panic, limits | low |  |
| `1e25f87` | Docs: a backup's public part is in what the file shows, and in what its header is bound to | backup.rs, SPEC.md | tests, docs | low |  |
| `5f5c55b` | Tests: damaged input to the quick tier's, passkeys', SSH's and backups' readers | quick.rs, fuzz.rs | tests, docs | low |  |
| `fac1e20` | Tests: a note is written out in full, so it still builds once items wipe themselves | quick.rs | tests, docs | low |  |
| `f6c5906` | Logins: one customer's login on a shared host is no longer offered on another customer's page | quick.rs, shared_hosting.rs, SPEC.md | format, sync | **decide** | Twelve domains split by customer; needs `b9f046a` (D0) |
