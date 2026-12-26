# The app's screens in Blood: build, run and the scripted walk on the Mac

What it is and what is left: `reports/ui/screens-plan.md`. So far it ran only on Linux x86-64 with no window; for macos-arm64 it was compiled to 218
objects and **not linked**. What was left to link is Apple's system calls and the 32 `blood_ui_*` functions of upstream's own Mac shim.

**Test vaults only.** The keys are software keys in a file (`test-key`) of the folder you name. The program opens no other folder, asks for no Touch ID, and
talks to no network: two devices talk through a folder. Never point it at the real app's data.

## 1. Build

Blood 0.0.23 and upstream's source at v0.0.23, both as for the library (`env.sh` of probe 3); nothing is downloaded. Before each build, `scripts/check-clones.py` as usual.

```sh
# the toolkit: a clone of github.com/vultisig/blood, branch vulti/ui-all, and its std: blood build --std-store <std>
export BLOOD_SRC=<clone> BLOOD_STD_STORE=<std>
W=<scratch>/app
blood/ui_app/workspace.sh $W
cd $W && blood check app && blood build app.main --release -o <scratch>/vulti-ui
strip -o <scratch>/vulti-ui.s <scratch>/vulti-ui; ls -l <scratch>/vulti-ui.s
```

Say: does it link, what is missing if not, and the stripped size (Linux x86-64: 6,545,672).

## 2. Checks with no window

No person is needed. Each ends with 0 when all is well, except `walk.sh`, whose four FAIL lines are known.

| | Run | Must say | On Linux |
|---|---|---|---|
| Tests | `blood/ui_app/test.sh $W` | `passed=20 failed=0`, then `passed=1 failed=0` | 80 s |
| One device | `blood/ui_app/walk.sh <scratch>/vulti-ui <new folder>` | 486 lines went well, 4 did not | 75 s |
| Two devices, two programs | `blood/ui_app/pair.sh <scratch>/vulti-ui <that folder> <new folder>` | 185 went well, 0 did not | 15 s |
| 10,000 logins | in a copy of `<that folder>/base`: `VULTI_TIMES=1 vulti-ui walk <copy> blood/ui_app/scripts/many.txt blood/ui_app/scripts/many-open.txt` | no FAIL | 25 s |

- The four: `press Backup and export`, `nav newnote`, `press Activity`, and `press Unlock` with no vault. Any other is news.
- They are **your** scripts of probe 3, unchanged, and my own in `blood/ui_app/scripts`. `sleep` and `shot` do nothing.
- **Compare screen by screen:** `<folder>/log/*.txt` has each `tree` in your probe's form. My runs are in `reports/ui/walk/` (`two-` are the two devices'). Lay them beside the
  Swift app's from the same scripts and list what one says and the other does not. Roles may differ; words should not.
- **Times:** run `walk.sh` once with `VULTI_TIMES=1`; it says every line over 50 ms. I want `picture 3` (58 s here, the ports' own arithmetic) and, at 10,000 logins, `Open` and `Save`.

## 3. In a window

```sh
D=<scratch>/window; vulti-ui window $D          # VULTI_DARK=1 for dark; VULTI_LANGUAGE=de VULTI_WORDS=<vulti>/i18n/words for German
```

There is no file panel and no camera yet: "Save to Files" writes into `$D/saved/`, and an image is dropped by putting it at `$D/drop.png` (it is looked for once a second, and removed).

1. Home: the name, the grid, Scan, Add vault. Add vault, "This computer, a picture key and a QR code", a name twice, a passphrase twice, Make code.
2. **The code:** save it, then read `$D/saved/Emergency code.png` with `CIDetector` or an iPhone's camera. It must be a code that begins `https://vulti.org/c#` or `VULTIK1:`. Do not write its text anywhere.
3. Pick a picture. **The window stands still** while the key is hidden; that is known. Save it, Check both, `cp "$D/saved/Emergency code.png" $D/drop.png`, the passphrase, then the picture the same way.
4. Not now, twice. Add a login; open it; Reveal; Copy password; paste it into the search field.
5. Lock. Unlock with the picture. Lock. Type the site on the home screen and press Get.
6. **Two windows as two devices:** two folders, `VULTI_LINK=<one folder>` the same for both, `VULTI_NAME` different. Add device in one (opened with its key), save the code of the screen with a screenshot,
   cut to the code, and drop it in the other. Both must show "Make an emergency code"; then lock both and unlock the same way.

What to look for, with a picture of each screen in light and dark: symbols that are missing (all are SF Symbols by name), text that is cut, the letter tiles at 560 points of width, what a click hits,
a Tab through every field, Return and Esc, the wheel over a list of 10,000, and what the process holds of memory after a lock.

**Memory:** after Lock, search the process for the vault's name, a password and the passphrase as you did for the library. Expect to find some: `ui` keeps drawn text in its own buffers, and Reveal draws the password (`secure`).

## 4. What needs a person

VoiceOver through the path of step 3; Japanese, Korean or Chinese input (the secret fields take none yet); dead keys and Option characters in a secret field; a second screen and another scale. Touch ID, the camera and the file panels come with the `shell` session's parts.

## 5. Traps

**In a program that is all Blood, a trap in a callback ends the process** with exit code 101, and no `defer` runs (`reports/mac/ui-assessment.md`). There is no catching it. So:

**How each callback is kept from trapping**

- **There is one kind of callback:** `ui` calls `on(state, message)` and `draw(state)`. `on` changes state only. It opens no file, calls no key and no slow part of the core: that goes on a list, `todo`, which `work` does after the turn.
- **No index comes from outside unchecked.** A message's number is compared with the length before it is used; an entry is found by its id each time, and one that is gone is "nothing to do".
- **What the core refuses is a value.** Each call's answer is read by `app.call`, and every refusal becomes a line on the screen.
- **What another device sends** is read by field, with every number, id and length checked; a message that is not the one waited for ends the run.
- **Tested:** every message, with 0, 7, 255 and 2^64 - 1 where it takes a number, on each of the 20 states and on the open list and pages: more than 6,000 messages, each drawn after, no trap. No trap in any walk either.
- **Not covered:** a fault inside the core or `ui` (both may trap on their own mistakes), memory that runs out, and `work` itself under made-up answers of the device.

**What the clean-up does, and does not**

- At Lock, Delete vault and the window's close: the core's objects are ended (each wipes itself), entries, typed fields, codes, pictures and what Get found are wiped, the other device gets `bye`, the clipboard is cleared.
- **After a trap none of that happens.** The process's memory goes with it. The files are whole: each is written beside its place and moved in. The other device sees a link gone silent.
- **A copied password would stay on the clipboard.** Here the clipboard is a stand-in in memory, so there is nothing to leave behind yet. Once `Board` is the system's, the 60-second clearing must live outside this process or
  be done by its next start; that is the `secure` session's part, and this app must not get the real clipboard before it.

Try it: `kill -ILL` the window program after a copy, once `Board` is real, and look at the clipboard.

## 6. The window's own side (2026-12-26; everything here is only compiled, 264 pieces for macos-arm64, and tested as changes of state)

The toolkit is the commit `PIN` in `blood/ui_app/workspace.sh`; on a Mac that script puts `on_mac/*.blood` in place by itself. Linking on the Mac is the first question: `lock_on` asks for IOKit and AppKit.
The tests are now `passed=180` or more, `failed=0`; the walk 487 and 3. Test vaults only, in a bundle of its own identifier, whose Info.plist has `CFBundleLocalizations` with the 11 languages of `apple/project.yml:82`.

| | Do | Must be |
|---|---|---|
| 1 | Open the window the first time; move and size it; quit; open it again | first 640 by 760; never smaller than 460 by 600; the second time where it was left |
| 2 | Change the system's appearance, and Reduce motion, while it is open | it follows both, with no restart |
| 3 | Look at the menu bar | no New and no Command-N; Command-C, V, X, A work in a field; Command-L does nothing |
| 4 | Unlock; close the window with the red button | the program ends. With the SSH agent on it goes on, and a click on its Dock icon brings the window back, **locked** |
| 5 | Unlock; Command-Q | it ends; the next start shows what was saved last |
| 6 | Unlock; touch nothing | it locks after 15 minutes (looked at every 30 s). For a short run change `AFTER` in `core/autolock.blood` **in the workspace's copy** to 60000 |
| 7 | The same, moving the mouse now and then, then with the pointer over another app | the first holds it open; say what the second does, and what the Swift app does beside it |
| 8 | Unlock; lock the screen; come back. Again with sleep (`pmset sleepnow`, a person or a power schedule wakes it), and with another account | locked each time. **For sleep the log must show the lock before the sleep, not after the waking:** write the time of both |
| 9 | Unlock with 10,000 logins, save one, and sleep the Mac at once | it locks before it sleeps; say how many seconds that took |
| 10 | Leave the window open and unlocked on the list for a minute, no code on screen; then on a login with a code | the processor's time: near none in the first (one look each 30 s), one drawing a second in the second |
| 11 | Hide a key in a picture | the window goes on; the picture appears when it is done, not up to 100 ms later |

If it says "the Mac tells nothing", `lock_on.watch` gave nothing: stop there and say so.

