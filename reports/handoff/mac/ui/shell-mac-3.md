# The Blood shell probes on the Mac, third run

2026-12-27, 05:58 to 06:15. macOS 26.6, Apple silicon, Xcode 27.2. Queue entry 17, main at `610dfc45`. Earlier runs: `shell-mac.md`, `shell-mac-2.md`.

**Nothing serious was found.** macOS answers Blood in every probe that was run; the points below are the exceptions.

- **`fetch`: no untrusted certificate and nothing without https got through,** from the bare program and from the bundle.
- **`apple`: none of the 52 methods is missing, and none has another signature.**
- **`notice` says "it came: no".** This is the probe's fault: it looks before macOS has written. With a wait it is right 20 times of 20.
- **`words` differs from the Swift in two ways:** 60 days ago is "last month" where the Swift says "2 months ago" (English, German, Japanese), and the German morning hour is 09:05 where the Swift says 9:05.
- **`words-swift.swift` does not compile** without a small mend.
- **`windows camera` was not run:** macOS has not been asked about the camera yet, so it would have put a question on the screen.
- **Blood's cache is 15 GB in the home folder and about 130 GB in our scratch folder.** Nothing was removed.

`SCRATCH` is `/private/tmp/claude-501/s/599319929471/scratchpad/mac3`, `DEV` is `~/Dev`. Raw outputs are in `shell-mac-3/`.

## The build

- Everything was built in a copy: `git archive HEAD` of `blood/ui_shell`, `blood/ui_keys`, `blood/net`, `mac` and the inventory, in `SCRATCH/e17/r`, with a cache of its own. Nothing new is in the checkout but this report.
- Compiler: the fork, `blood-out/all-0.0.23/blood` (`#a6b7e1c4`), as in the first two runs. `BLOOD_SRC` was `blood-fork` at `v0.0.23`.

| Command | Result |
|---|---|
| `mac/ui-shell/build.sh` | exit 0, unchanged: 67 of 67 tests, **no word from the linker**, its seven commands run |
| size | 849,803 bytes (359,579 in the second run); `strip -x` takes nothing off |
| `mac/ui-shell/broken-copies.sh` | exit 0, **118 of 118 caught** |
| `bundle.sh --sign`, no `--links`, no profile, no extension | its five checks: yes |

The bundle is **`org.vulti.blood.probe`**, "Vulti Blood Probe", team 243DQ8379V. Its Info.plist claims no link type. The sources of the probe name neither `Application Support/Vulti Blood` nor its sockets. The bundle's entitlements name the app group, but no command I ran from it (`windows`, `fetch`) uses the group or the keychain.

## `apple`

`all 52 methods are on this Mac: yes`. **Missing: none.**

The probe looks only for the name. So I also read each method's types from the Objective-C runtime and compared them by a script with the Blood declarations: **52 of 52 the same** in the number, order and kind of arguments and in the result (`apple-signatures.txt`). Not compared: the arguments *inside* completion blocks, which the runtime does not give, and methods outside the 52.

## Probe by probe

"Right" counts the yes/no lines that are as section 9 wants them.

| Probe | Right | Notes |
|---|---|---|
| `apple` | 1 of 1 | |
| `jobs` | 5 of 5 | |
| `files` | 9 of 9 | 6 yes, 3 "must be no". Run once: **one small file `a` is in the Trash.** No folder question seen |
| `notice` | **3 of 5** | see below; 5 of 5 with the mend |
| `others` | 2 of 2 | lists Brave; the Safari extension: "unknown", which is allowed. Safari itself is not in the probe's list |
| `words`, own lines | 3 of 3 | the 32 lines beside the Swift are below |
| `picture`, JPEG and HEIC, turned | 12 of 12 | stored 1200 x 900 lying down with EXIF 6; "at most 512: 384 x 512", upright, as wanted |
| `picture`, made-up card and ID page | 12 of 12 | "4111" and "ERIKSSON" are read |
| `picture`, a word that is not there | 6 of 6 | "the word is read in it: no": it can fail |
| `qr` | 4 of 4 | right text yes; another text no |
| `page` | 2 of 2 | 395 x 560, something written; with a password "drawn: no" |
| `account-door` | 2 of 2 | "a program of this account came in: ssh-add (zsh)"; socket 0600, folder 0700, socket gone afterwards |
| `windows look` | as wanted | the panel was there and it waited; I ended it by pid after 30 s, so its answer was not seen |
| `windows look-lock` | 1 of 1 | the panel was in the window list after 1.5 s and gone after 4.5 s |
| `fetch`, bare | 8 of 8 | 4 yes, 4 "must be no"; the help pages: 112,893 bytes |
| `fetch`, bundle | 8 of 8 | the same |

- All pictures were drawn by my own small program. No photo of the owner's was used.
- `ssh-add` ended with exit 141 (a broken pipe) and no message, where `shell.md` expects "refused or closed". The door had closed before it wrote.
- `fetch` prints only no for a refusal, not why. So the "no" for `self-signed.badssl.com` shows that nothing came back, not that the certificate was the reason.

### `notice`, the wrong lines

```
it came: no
it came again (must be no): yes
```

10 further runs: the first line was no in all 10, the second yes in 9. The notice does arrive; `came()` does not wait and is asked right after `notify_post`. A window that waits on `fd()` is not affected by this. Mended in the probe only, 20 of 20 right.

### `words` beside the Swift

| Locale | The same | Line | Blood | Swift |
|---|---|---|---|---|
| the Mac's own (en_AU) | 31 of 32 | 19, 60 days ago | last month | 2 months ago |
| `de_DE` | 29 of 32 | 6 | 09:05 | 9:05 |
| | | 7 | 26. Dez. 2026, 09:05 | 26. Dez. 2026, 9:05 |
| | | 19 | letzten Monat | vor 2 Monaten |
| `ja_JP` | 31 of 32 | 19 | 先月 | 2 か月前 |
| `ar_SA` | 32 of 32 | | | |

- Line 19: Blood uses `NSRelativeDateTimeFormatter`, the Swift `.relative(presentation: .named)`. They count 60 days differently.
- Lines 6 and 7: this Mac is set to 24 hours (`AppleICUForce24HourTime` is 1), which may be why. Not tried with 12 hours.

## The mends

Two, in the scratch copy only (`mends.diff`). The compiler's words for the first:

```
words-swift.swift:6:37: error: cannot convert value of type 'Any' to expected argument type 'Double'
```

```diff
--- a/mac/ui-shell/words-swift.swift
+++ b/mac/ui-shell/words-swift.swift
@@ -5 +5 @@
-for back in [0.0, 7 * 3600, 200 * 86400] {
+for back in [0.0, 7 * 3600, 200 * 86400] as [Double] {
--- a/blood/ui_shell/probe2.blood
+++ b/blood/ui_shell/probe2.blood
@@ -211,2 +211,5 @@
             say("one is sent", ui_shell.notice.post(c"org.vulti.blood.probe.codes"))
+            // macOS writes into the pipe a moment after the call.
+            let p = std.os.poll_batch(w.fd(), std.os.POLLIN)
+            let _ = std.os.Libc.poll(mut p, std.ffi.CNfds.from_u64(1), 5000) ?? 0
             say("it came", w.came())
```

## Blood's cache folder

**Nothing was removed.** Sizes are from `du`; copies that share blocks on disk may be counted twice.

| Folder | Size | Workspaces | Of folders that are gone |
|---|---|---|---|
| **`~/.cache/blood`, the default** | **15 GB** (8.5 `v1/ws`, 5.8 `objs`) | 13 | **1, of 28 KB:** `66d1a40e22a28cda967e806c4462a322`, of `SCRATCH/shell/out/src.eS4RJB` |
| `SCRATCH/blood-core/cache` | 101 GB | 522 | 253, of 52.7 GB |
| `SCRATCH/shell2/cache` | 11.7 GB | 105 | 105, of 11.7 GB |
| `SCRATCH/shell/cache` | 2.1 GB | 21 | 21, of 2.1 GB |
| 13 more caches in `SCRATCH` (not `e17`) | 17.2 GB | 40 | 0 |

- So the default folder has next to nothing to clean. Its big entries belong to toolkit worktrees and `SCRATCH/e24`, which are all still there: `cache-home.txt`.
- **The waste is in the scratch caches of our own runs:** 379 entries of folders that are gone, about 66 GB, each listed with its size in `cache-scratch-gone.txt`.
- This run used a cache of its own and left the default one as it was: 15,408,912 KB before and after.
- `broken-copies.sh` now keeps each copy's cache beside the copy and deletes both, so it leaves nothing any more.

## Left on the Mac

- The file `a` in the Trash.
- `SCRATCH/e17` (0.5 GB) with the bundle, for the steps below. A restart may clear it.
- An empty `~/Library/Preferences/org.vulti.blood.probe.plist` from the `settings` probe.
- Launch Services: running the bundle registered it; I unregistered it. No probe item is in the login keychain. No probe of mine still runs.

## Needs the owner

No new system window came. The two that were there before (the keychain password, "claude would like to access data from other apps") were not touched.

First, in Terminal:

```sh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/e17
APP="$S/r/target/ui-shell/app/Vulti Blood Probe.app"; A="$APP/Contents/MacOS/vulti-blood"
```

1. **The camera, macOS will ask:** `open -W --stderr $S/camera.txt -a "$APP" --args windows camera; cat $S/camera.txt`. Expect "the answer: the camera runs", and the light goes off again. Does the question name Vulti Blood Probe?
2. **The panels,** each once with an answer and, for the first six, once with Cancel:
   `for w in open image folder save photos touch share; do echo "== $w"; "$A" windows $w; done`. What to look for is in `shell.md`, section 9.
3. **Quick Look:** `"$A" windows look /etc/hosts`, then close it. "the answer: yes" must come only then.
4. **Lock and sleep:** `"$A" windows locks`. Within two minutes: lock and come back, sleep for ten seconds and wake. **"the Mac was awake until the app was done" must be yes.**
5. **An iPhone near by:** `"$A" windows iphone`.
6. **The reminder:** `"$A" remind`. It asks once; yes on every line.
7. **Other programs:** `for w in site reveal camera autofill page; do "$A" others $w; done`. They open the browser, Finder and System Settings. `"$A" others safari` only with section 5's Safari extension in the bundle.
8. **`fetch` with the network off:** switch Wi-Fi off, `"$A" fetch`. Wanted: no on every line but the last, and it ends. Then Wi-Fi on again.
9. **`listing`:** needs a bundle with section 5's AutoFill extension and its profiles, switched on; this bundle has none. Then `"$A" listing`.
10. **Afterwards:** `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP"`, and delete the file that `save` wrote.
11. **The caches: may the 379 entries in `SCRATCH` go?** About 66 GB. The default folder can stay as it is.

## Not run, and why

- `windows camera`: before starting it I asked macOS for the camera's state for programs started from this session. It is "not asked yet", so the probe could only have raised a question that I may not answer.
- Everything under "Needs the owner": it needs a person, a lock or sleep, or a changed setting.
- `nearby/mac.sh`: run last night, not repeated, as the task says.
- Section 10, and sections 2 to 7 again: not part of this entry.
- `account-door` from another account: not tried.
