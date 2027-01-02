# The watch app beside the phone app on Google Play: what it takes

2 January 2027, release session. A preparation: nothing here is signed, uploaded or published, and whether it is, is the owner's decision alone. `release-steps.md` A and WO
have the commands; this page has what the Play Console asks, what we do not meet, and what becomes of a phone or watch that has a build signed by another key.

**Read for it:** Google's pages on [Wear OS app quality](https://developer.android.com/docs/quality-guidelines/wear-app-quality) and on
[distributing to Wear OS](https://developer.android.com/distribute/best-practices/launch/distribute-wear), both today. **Not read:** the Play Console's own help (its site cannot be
reached from here). Where a line rests on that, it says "look in the Console".

**In short, what stands in the way:** a pair of bundles of one hash with the listing's id, which only the owner's word allows; no run of the watch app on a real watch; no
watch screenshots; a scroll bar that is missing, and five quality rules not looked at, or not wholly; listing texts that speak of a Rust core and not of a watch.

## 1. The two bundles

| | Phone | Watch |
|---|---|---|
| File | `vulti-blood-android-<version>-arm64-v8a-unsigned.aab` | `watch-unsigned.aab` |
| Made by | `release/build.sh android` | `release/build.sh wear` |
| Version code of 27.16 | 5416 | 1000005416 (1,000,000,000 more) |
| Processors | arm64-v8a | arm64-v8a and armeabi-v7a |
| Android | 12 (31) or later, target 36 | Wear OS 4 (33) or later, target 36 |

Both codes come from the one `release/version`, so the watch's is always above the phone's and the two never meet; both are above every code the listing has had.

**The pair does not exist yet.** It has to be: one hash; `org.vulti.app` as the id of both, which is a build in the released app's place (`REPLACES_RELEASED=yes`), made only on the
owner's own word; unsigned. What is packaged today has the id `org.vulti.blood` and cannot go into that listing.

| Check | Phone 27.14 (`15e70a492`, id `org.vulti.blood`) | Watch | The pair, 27.16 |
|---|---|---|---|
| SHA-256 of the bundle | `af6de5a1c099146f97d86ab30305d6ba1d4cc7e41ef2ccee1fa2aa846c787dc9` | 27.15 (`c7461c6aa`, id `org.vulti.blood`): `f3902aadb1fae68cc18739fa50175c01b6512b6e7a59c676586cab5216cb2e26` | open |
| `release/check.py`: id, version, not debuggable, no test doors, notices | 0 wrong | 0 found, 27.15 | open |
| No Google Play services (decision 132; the rule is on `vulti-wip/no-play-services`) | none, in the bundle and the APK | none, 27.15, bundle and APK, both halves | open |
| `bundletool validate` (1.18.3) | passes | **not run**: no bundletool where it is built | open |
| `bundletool build-apks`, with a throwaway key | passes; 8.3 MB to fetch | **not run** | open |
| 16 KB pages | `PAGE_ALIGNMENT_16K` in its config | open | open |
| Same id in both, the watch's code above the phone's | | | open |

The released app also has an x86_64 half for the phone, for devices with an x86 processor (some Chromebooks, emulators); ours up to 27.15 has arm64 alone, and those devices would be
offered no update. The half is being added to the store's bundle; a phone fetches nothing more for it.

## 2. What the Play Console asks, in order

Everything here is the owner's, in the Console. Nothing goes public before step 9.

1. **Upload key.** The one the listing has already. Both bundles are signed with it, on the owner's machine (`release-steps.md` A and WO). Google signs what it hands out with its own.
2. **Form factor.** Advanced settings, Form factors, Add form factor, **Wear OS**. It opens tracks of their own for the watch and asks for consent to the Wear OS review.
3. **Internal test first, phone.** Testing, Internal testing: the phone's `.aab`, the release notes, testers by address. No review stands before an internal test as a rule; look in
   the Console.
4. **Internal test, watch.** The same page with the form factor switched to **Wear OS**: the watch's `.aab`. Never into the phone's track. Testers open the link once, then
   install from Play on phone and watch.
5. **Listing.** One for both. To the phone's pictures come the watch's (below), and the description has to speak of the watch (section 4).
6. **App access.** The review needs the watch part explained, since the watch app does nothing alone: a phone with the app, a vault set up as "phone and watch" or Add device,
   Watch; then ✓ on the watch. No account and no login is needed. A short film helps whoever has no pair at hand.
7. **Data safety.** As today: "Device or other IDs, collected and shared, required, processed ephemerally"; encrypted on the way; no account. No Google Play library comes in
   (decision 132), so nothing is added for one. The watch itself has no internet permission: it speaks to its phone by Bluetooth. **Still to do, with or without a
   watch:** the privacy text needs its line on iroh's relays (`store-rules.md`, section 4).
8. **Content.** Rating, audience 18 and over, no ads, category Tools: nothing in the watch changes an answer. Permissions to have reasons at hand for: nearby devices
   (Bluetooth connect, scan "never for location"), notifications, start after boot. None of them is on the list that needs a declaration, as far as the released answers say.
9. **Review, then the owner's decision.** With managed publishing on, an approval publishes nothing by itself. Google reviews the watch app against its quality rules and
   writes by mail; a rejection names the rule. It stops the watch's release; look in the Console whether the phone's waits with it.

### Watch screenshots

At least one of the current version, 1:1, the app's own screen alone: no watch frame, no text or graphics added, no transparency, no round mask. 384 × 384 at least, by an
[article of Google's of 2021](https://android-developers.googleblog.com/2021/09/wear-os-3-update.html); look in the Console for today's largest size. The phone's captioned
style is not allowed here. To take, with a made-up vault, from the very build that is uploaded: **paired and waiting; "Unlocked"; the phone's request with ✓ and ✕.** None are made yet.

### The quality rules

"Read" means read in the code. Nobody has seen any of it on a real watch.

| Rule | | State |
|---|---|---|
| V1 | Texts grow with the watch's font size | **Not looked at.** Sizes are in `sp`, so they do; whether all fits at the largest size is open, and a risk: the other pages do not scroll. Main lines stop at three, then "…" |
| V2 | Buttons of 48 × 48 dp | Read: met |
| V3 | A swipe to the right closes | Read: the system's own; **not looked at** on a watch |
| V5, V6 | Comes back where it was; icon and name in the launcher | Icon and name: met on the emulator. Coming back: **not looked at** |
| V8 | A scroll bar where a page scrolls | **Not met:** the list of several vaults scrolls (`wear/wake.patch`) and draws no bar |
| V13 | Black background | Met |
| V14 | 12 sp at least for what matters, 10 sp for the rest | Released pages: 17 sp, and 10 sp for the version: met. Ours adds 14 and 13 sp: met. The 11 sp line of a test build is not in a build for the listing (27.15 on) |
| V15 | At the start, the 48 dp icon on black, the same as in the launcher | **Not looked at.** No start theme is set, so it is the system's own |
| V16 | Nothing cut off on any shape from 192 dp | On an emulator, round. **Smallest size not looked at** |
| P1 | Target API 34 or later | Met: 36 |
| P2, P4 | No crash, no loss of function | Emulators only, arm64. **The 32-bit half has never been started as an app** |
| P5 | An app that needs its phone connects to it | Between two emulators. **Never between a real phone and watch by us** |
| P6 | No password typed on the watch | Met: nothing is typed |
| | 64-bit half beside the 32-bit one | Met |
| G2 | Listing: the watch's functions; no "Android Wear"; in the app's languages | **Not met:** section 4 |
| G5 | Watch screenshots | **Not met:** above |
| G7 | Same id, same key for phone and watch | By one listing: met once the pair is made |

V4, V9, V10 and the watch face rules do not apply: no ongoing activity, no tile, no watch face.

**Before step 4, on one real pair:** start, pair, unlock, a code, refuse, the largest font, the smallest watch at hand, a watch that was off for an hour.

## 3. A phone or watch that has a build signed by another key

Google signs what Play hands out with a certificate of its own. Android updates an app only with the same signer. So whoever has `org.vulti.app` from elsewhere (by cable, from a
file) **cannot update to Play's**. What Play shows then we have not seen; by cable it is `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. Two builds of one id cannot stand side by side either.
An app under another id (`org.vulti.blood`) is another app: untouched, never updated, with its own vaults.

**Nothing is lost by staying.** The build there keeps working; it only gets no updates from Play.

**Never remove the app first.** Its vaults go with it, and the phone's part of the key cannot be copied off it, not by Android's own backup either.

### The way over, for a phone

Each step has to be done and seen before the next. Until step 5, nothing has been taken away.

1. **Open the vault on the phone once**, so that what was saved while locked is in it. Let the other devices sync.
2. **Save an encrypted backup with files** (Settings, Backup and export) and take it off the phone. SSH keys that Vulti signs with are in no backup: make new ones afterwards.
3. **Show that the vault opens without this phone.** Which way depends on the vault:

| The vault's devices | What has to be seen, with the phone switched off |
|---|---|
| Three | The other two open it together |
| Two (this phone and one more) | The other one opens it **with the emergency key**, and the logins are there. If that fails: with the phone, export a new emergency key, and look again. A backup does not help here: without the other device it opens for nobody |
| This phone alone, or phone and watch | The backup is opened **on another device** (a computer, another phone) with the code, its passphrase and the picture; the number of logins is the same. The watch cannot do this. Without such a device: **stay with the build that is there** |

4. Count: the same number of logins there as on the phone, one file opens, one 2FA code is right. A second vault on the phone goes through 1 to 4 too; so do logins others shared with
   the phone: note who shared them.
5. Only now: remove the app from the phone, and install Vulti from Play.
6. On the device from step 3, Add device (for a vault on two devices: Replace device, with the emergency key), and the phone scans. It is a new device to the vault.
7. **Make a new emergency key, or a new code and picture, and a new backup;** check the key. The old ones no longer fit.
8. On the phone again: AutoFill and passkeys, the fingerprint, the second vault. Saved logins are back by the sync.

A vault restored in step 3 has its home on that other device from then on. What is saved on the phone after step 2 is not in it, so 2 to 6 are done in one go.

### For a watch

The watch holds a part of the key and no vault, so nothing of the vault is lost with it. But if the vault is the phone and the watch alone, the way above needs the code and the
picture, so those are seen to work first. Then: on the phone remove the watch, take the app off the watch, install Play's, and add the watch again. Phone and watch of different
signers (one from Play, one not): not tried; move both.

None of this has been rehearsed from end to end with a build that Play signed. The first internal test is the place to do it, with a made-up vault.

### Where the app should say so

It says it nowhere today. Proposed, for the sessions of the phone and of the look:

- **Settings, beside the version:** the app compares its own signing certificate with Play's public ones (they are on `vulti.org`, in `assetlinks.json`) and, if it is another, says:
  *"This build doesn't update from Google Play. Moving to Play's needs your vault on another device first."* It opens the steps above. Nothing is asked of the network.
- **The same page shows what is missing**: no second device, no checked emergency key, no backup since the last change.
- **The watch app:** nothing. The phone says it for both.
- **Our docs page and the notes of every build handed out as a file:** the sentence "Never remove the app to get past an update error", and the steps.

Play's own error message cannot be changed.

## 4. What in the listing would no longer be true

Against the listing as it was written for 26.9.

| Where | What | Then |
|---|---|---|
| Description | "The same Rust core runs in every Vulti app" | **Untrue.** The core is written in Blood |
| Description | Nothing about a watch | **Missing** (G2). For example: "A Wear OS watch can open the vault on its phone, when it is on your wrist, unlocked and near. It never holds the vault." Whether a tap is needed: as built that day (decision 130) |
| Description | "Connections can be direct or carry encrypted data through relays run by Tailscale or n0" | In part: iroh's direct way is off in release builds. Devices on one network still meet directly |
| Description | "has not been independently audited" | True, and **has to stay** |
| Description | Number of devices ("one, two or three") | True; phone and watch is a fourth setup and is not named |
| Description, AutoFill's browsers | Chrome, Chrome Beta, Firefox, Brave, Vanadium | True: the same five in our manifest |
| Six phone pictures, feature graphic, icon | 26.9's screens, in gold | To take again from the build that is uploaded, whatever its look is then. If pictures are made with AI in part, they keep that label |
| What's new | 26.9's | New, and it says the plain truth: the app is rebuilt, what changed, what to do before the update (a backup) |
| Data safety, its note on libraries | No ML Kit, Firebase, Play services, analytics | Still true of ours; the check now holds it |
| Privacy text | No word on iroh seeing which device looks for which | **Missing** (`store-rules.md`, section 4) |
| Third-party notices | Those of the Rust app | Ours are in the app; the page on the web has to follow |

**Going back.** Play takes no lower version code and no equal one. The way back from a bad release is a third upload: the released source with a code above ours, for the phone and
the watch, built and kept as a draft before the first one goes out.
