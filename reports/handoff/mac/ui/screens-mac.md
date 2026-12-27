# The app's screens in a window on a Mac, first time (queue entry 26, section 6 of `screens.md`)

2026-12-27, 04:36 to 05:25, the Mac session. Apple silicon, macOS 26.6 (25G72), screen unlocked, nobody at the keyboard.
vulti-blood main at `39020c0f`, nothing of it mended. Compiler: upstream Blood 0.0.23 built from source (`#219fa5d2`), std
from the toolkit. **Toolkit: `PIN` = `76892265`, as section 6 says. That is not `969c6db7`, the commit entry 19 names;**
`969c6db7` is later (25 files) and was not built. Local paths: SCRATCH, DEV. NOT pushed.

## Outcome

- **It links at the first try, with no compile error and no link error.** Nothing had to be mended for it. The build took
  13 s; stripped size 12,042,917 bytes (Linux x86-64: 6,545,672).
- **The window opens, and "the Mac tells nothing" was not said:** `lock_on.watch` was set up.
- **As written it was NOT started in a bundle, because it would have disturbed the running signed "Vulti Blood" app**
  (first finding). The rows were run with a scratch copy that keeps to its own folder (`screens-mac/isolation.diff`).
- Rows: **7 pass** (1, 3, 4, 5, 6, 7, 11; 1, 4 and 7 in part by other means than a hand), **1 fails as written** and
  passes with a one-line mend (10), **3 not run** (2, 8, 9).
- No trap, no crash report, no permission question.

## Findings

**1. In a bundle the program is not confined to the folder it is given.** `screens.md` says it opens no other folder. Read in
the sources, and seen in what the signed app holds open:

- `on_mac/watched.blood:26` and `screens/d_sockets.blood:118` put the helpers' sockets in
  `~/Library/Application Support/Vulti Blood/` (`browser.sock`, `agent.sock`, and `ssh-agent.sock` with the SSH agent on).
  The signed app has the first two open there. `ui_shell/door.blood`, `listening`, **deletes a socket that is there** and
  makes its own; `Door.close` deletes it again. So a start in a bundle would cut the signed app off from its helpers.
  `ui_shell.app.another_runs` is "asked first" by the comment there, but nothing in `ui_app` calls it, and it goes by
  bundle identifier, so it would not see an app with another one.
- `core/throttle.blood` keeps the limit on Get in the **real keychain** (`org.vulti.blood.shared`, `get.throttle`), an item
  meant to be shared with the signed app. It is no secret. Reached by Get while locked and by helpers' lookups.
- With the SSH agent on, it makes itself a login item (`OpenAtLogin`), which is a change to the system.
- With an extension in the bundle it writes `com.vulti.blood.host.json` into the browsers' folders. Mine had none.
- Help pages, and the breach check when on (it is off), ask the network. No other network without `VULTI_NET`.

The scratch copy: home and SSH folder inside the test folder, the keychain replaced by the repo's own file stand-in
(`app.net_identity.Paper`), no login item, every web address refused, the clipboard a named one. The keys were the
`test-key` file all along (`main.blood`, `soft`; `app.device.Guarded`). Checked once, just after a start, by its open files: none in
another app's folder; the signed app's three sockets were the same before and after.
**Suggestion: give this program's folder, keychain service and sockets a name of their own before anybody starts it.**

**2. After each unlock the window wakes and draws once a second until something else happens** (row 10). `box_waits`
(`screens/d_work.blood:75`) asks for a tick a second until the locked device's activity is read, 5 s after the unlock. But
`box_turn`, which reads it, runs only inside `work`, and the loop does not call `work` for a tick alone. So the tick goes on,
**and the activity and what AutoFill left are not read** until, for instance, a login is saved. A scratch build that said
which message came showed one `Tick` a second with nothing waiting, until a save. The mend (`screens-mac/mend-box.diff`):

```diff
-        else if s.waits() { work(mut s); ...
+        else if s.waits() || app.system.box_waits(s) { work(mut s); ...
```

**3. A secret field takes the key, not the text, of a key event.** Events that carry text and key code 0, as my first tool
posted them, gave a password of twelve `a` for a text of twelve characters, with no sign of it. The toolkit translates the key code
(`secret_mac.h:43`). Other programs that type for the person may post events the same way: not tested.

**4. `drop.png` is no longer looked for once a second** (section 3 says so): the loop looks when it turns, and at rest
nothing turns it. Move the mouse over the window after putting the file there.

## Section 6, row by row

The window was worked through the accessibility interface and by events posted to its own process (`screens-mac/drv.m`).
The pointer was never moved and no other program was sent anything.

| | Result | What was done and seen |
|---|---|---|
| 1 | **PASS** | First 640 by 760. Asked for 300 by 300: it became 460 by 600. Put at 200,150 with 900 by 640, Command-Q, opened again: 200,150, 900 by 640. Moved and sized by the interface, not by a hand on the edge |
| 2 | not run | Needs a system setting changed. The program has no switch that feeds it the same notice |
| 3 | **PASS** | Menus Vulti, File (Close, Close All), Edit, Window, Help. No New; Command-N does nothing. In Search: Command-A, C, V, X did what they say. Command-L: still unlocked. The clipboard was a named one in place of the person's, so the real one was not tested |
| 4 | **PASS** | Agent off: red button, the process ended. Agent on: it went on with no window; `open` on the bundle brought the window back, **locked**, no login in its tree. `open` stands for the click on the Dock icon, which was not made |
| 5 | **PASS** | One login saved, a second saved and Command-Q sent right after Save: it ended; the next start had both |
| 6 | **PASS** | With `AFTER` changed to 60000 in the workspace's copy only: locked 60 s after the watch began. With the real 15 minutes, untouched: 899 s after. Each watch began a few seconds after the unlock |
| 7 | **PASS**, second half by reading | `AFTER` 60000. A mouse move posted to the window each 10 s for 150 s: open. Then none: locked 53 s after the watch began, about a minute after the last move. The pointer over another app: only what the app itself receives counts (`system_mac.inc:337`), so it should lock as if untouched. The Swift app does the same (a local event monitor, `VultiMacApp.swift:150`), but looks every 10 s, not 30 |
| 8 | not run | Needs the owner. By reading alone: `lock_on.blood` holds the Mac awake with `IORegisterForSystemPower`; `App.heed` (`work.blood:168`) locks inside its loop, and only the next `next()` lets the Mac sleep |
| 9 | not run | Needs the owner; a vault with 10,000 is ready |
| 10 | **FAIL as written, PASS with the mend** | Below |
| 11 | **PASS** | Hiding took 5.12 s. The window was drawn all through it, and 36 looks and several resizes from outside took at most 43 ms each. The picture was drawn in the same millisecond as the job ended. Measured in a build with time stamps |

### Row 10: processor time

By `proc_pid_rusage`, one-minute load 2 to 4. Drawings by the toolkit's own trace, to the nearest 10, in separate runs.

| | Seconds | User + system | Interrupt wake-ups | Drawings |
|---|---:|---:|---:|---:|
| As written, list, fresh unlock | 30 | 0.0213 + 0.0184 s | 105 | about 30 in 30 s |
| As written, list, after a login was saved | 60 | 0.0033 + 0.0140 s | 47 | not traced |
| the same, again | 60 | 0.0016 + 0.0111 s | 43 | not traced |
| As written, a login with a code | 60 | 0.0462 + 0.0499 s | 222 | about 120 in 60 s (fresh unlock) |
| the same, again | 60 | 0.0741 + 0.0689 s | 265 | |
| Mended, list, 12 s after the unlock | 60 | 0.0053 + 0.0228 s | 49 | 0 in 30 s |
| Mended, a login with a code | 60 | 0.0913 + 0.0751 s | 211 | about 60 in 60 s |

Idle wake-ups were 0 or 1 each time. Memory held on the list, seen once each: 452 MB as written after a fresh unlock, 79 MB
mended.

## Section 2, with no window (the program as written, unpatched)

| | Expected | Here |
|---|---|---|
| Tests | `passed=180` or more, `failed=0` | **279 passed, 4 failed** of 283; the 6 slow ones passed |
| `walk.sh` | 487 and 3 | **488 and 2** (`nav newnote`; `press Unlock` with no vault), 60 s |
| `pair.sh` | 185 and 0 | 185 and 0, 22 s |
| 10,000 logins (`many.txt`, `many-open.txt`) | no FAIL | 33 and 0. Open 3,296 ms, Save 1,341 ms |

**The 4 failures are the tests', not the app's:** all in `app.doors_tests`. Their socket's path, in the Mac's own temporary folder,
is longer than the 104 bytes macOS allows. With the folder made in `/tmp`, as `ui_shell/door_tests.blood` does, that file
passes 5 of 5 (`screens-mac/tests-doors.diff`).

## Needs the owner

Test vaults only. The bundles below keep to their own folder. SCRATCH is
this task's own folder, `e26`, in the lead agent's scratch folder; a restart may clear it. Then: `workspace.sh`, the diffs, build, bundle.

**To start and unlock** (a folder is `SCRATCH/w2`, or `SCRATCH/many` with 10,000 logins):

1. `"SCRATCH/b-owner/Vulti Blood Screens.app/Contents/MacOS/Vulti Blood Screens" window FOLDER`, from a terminal.
2. Close a help sheet with Got it, if one comes. Press Unlock, then `cp SCRATCH/pic.png FOLDER/drop.png`, and move the mouse over the window.
3. Vault name: `blood test one`. Open.

`b-owner` has the mend of row 10 and prints one line with the time when it locks because macOS told it to
(`screens-mac/owner-log.diff`; compiled, the line itself never seen).

- **Row 2:** with the window open, change System Settings, Appearance, light to dark and back; then Accessibility, Reduce
  motion. Write whether the window follows both with no restart.
- **Row 8, screen:** unlock the vault, lock the screen, come back. Must be locked. Write the printed time.
- **Row 8, sleep:** unlock the vault, `pmset sleepnow`, wake it. Write the printed time (`date -r` with it, without the last three
  digits) and the time of the sleep from `pmset -g log | grep "Entering Sleep"`. **The lock must be the earlier one.**
- **Row 8, account:** unlock, switch to another account, come back. Must be locked.
- **Row 9:** `SCRATCH/many`: unlock, add a login, Save, and at once `pmset sleepnow`. Write both times as above, and after an
  unlock whether the login is there.
- **Row 1:** drag an edge and a corner by hand. **Row 4:** in Settings turn SSH agent on, close, click the Dock icon.
  **Row 7:** leave the pointer moving over another app for over 15 minutes, the Swift app beside it.

## Not run

- Rows 2, 8 and 9, for the reasons above.
- The program as written in a bundle (finding 1), so also: the real sockets, keychain item, login item and clipboard.
- The build with `969c6db7`. Sections 3 to 5 of `screens.md`, the search of memory after a lock among them: after a lock only the
  accessibility tree was looked at, and it held no login.
- Pictures of the window: it is kept out of captures (`screen_share_private`), and none was tried.

## Files in `screens-mac/`

`isolation.diff`, `mend-box.diff`, `owner-log.diff` (against the workspace, in that order), `tests-doors.diff`, `tests.txt`
(the counts and the four failures), `drv.m` (the tool that worked the window).
