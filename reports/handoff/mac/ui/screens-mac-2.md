# The Blood screens app under its own names, and its first start as the real app (queue entries 37 and 40)

2026-12-27, 09:38 to 09:53, the Mac session. Apple silicon, macOS 26.6. **Built from main `93d9c4cf`** (it holds `fab7fb82`), toolkit `PIN`
`5ae75d24`, the fork's Blood 0.0.23 (`#a6b7e1c4`). One device. Nobody at the keyboard. SCRATCH is `mac3` in the lead agent's scratch folder. Not committed.

## Outcome

- **Finding 1 of `screens-mac.md` is mended: yes.** The app kept to its own folder, sockets, keychain names, settings and login item. The first app (pid
  66002) ran throughout; its sockets' inodes, folder listing, preferences file and the keychain items looked at are the same before and after.
- **Section 8: seven of seven steps pass**, within the limits said in the table.
- **The real app's first start works:** it links, opens, shows Add vault and Scan, no "software key" line, no question from macOS.
- **New finding A: in the real app the tailcat way to other devices does not seem to come up.** `real_app.blood` leaves out `reads_map: true`. Not tried with the mend.
- **New finding B: `door.blood` takes a living app's socket away when its queue is full.** On macOS a full queue answers as a dead socket does. One test of `ui_shell` fails here for it.
- No login item is left, by macOS's log. No permission question was seen.

## The seven steps

The app ran over a test folder with test keys (`window <folder>`), the clipboard for secrets was a named one, `VULTI_NET` unset, no browser extension, no `--links`.
The test vault was made with the repo's `create.txt` and `login.txt` by the bare program; the rest by the accessibility interface and events posted to the app's own process.

| | Result | Seen |
|---|---|---|
| 1 | **PASS** | Same inodes of `agent.sock`, `browser.sock`, `ssh-agent.sock` before 2 and after 7 (and after entry 40). **There is no `com.vulti.blood.host.json`** in the folders of the browsers the app knows, before or after, so there was no sum to compare |
| 2 | **PASS** | Get found the login while locked; unlocked; SSH agent on. `lsof`: 0 lines under `Vulti Blood/` or the first app's group folder. `agent.sock`, `browser.sock`, `ssh-agent.sock` in `Vulti Blood Screens` (0700, sockets 0600). Get wrote `get.throttle` under `org.vulti.blood.screens.shared` |
| 3 | **PASS** | "it runs already: that one is in front now", exit 0, with `window <folder>` and with no argument. With the window hidden first, it came back to the front. Same sockets; all three still answer |
| 4 | **PASS** | "Another app already answers your browser, agents or ssh. …" on the first screen; `nc`'s socket has the same inode after the app's end. `nc` ran with `-k`, or it would end at the first look |
| 5 | **PASS** | No such line; `agent.sock` is a new inode |
| 6 | **PASS** | The words of `shell.md`, exit 3, with a folder and with no argument; nothing new in `Vulti Blood Screens`. The screens app was running meanwhile |
| 7 | **PASS** | Switch off, `sshAgent = 0`, quit, folder empty. macOS's log: registered 09:42:12, `unregisterLaunchItem`, "record updated", 09:45:38 |

- **The first app's SSH agent was not on** (it holds no `ssh-agent.sock` open; the file there is an old one). I did not touch its switch. So "beside a running SSH agent of the first app" was not tested.
- The login item was judged by macOS's log, not by `sfltool dumpbtm`, which I expected to ask for an administrator's password. The first app has no line in that log during the run.
- When the agent went on, macOS posted its usual notice, "Vulti Blood Screens" will open automatically when you log in. It may still be in Notification Centre; the item is off again.

## Findings

**A. The real app does not read the relay map.** `main.blood` opens the network with `reads_map: true`; `on_mac/real_app.blood` does not, and the default is false. `road.blood:17`
says why it matters: the library speaks TLS 1.3 alone and the map's server does not. Checked: a TLS 1.3 handshake with that server ends with no cipher, 1.2 answers 200.
Seen in the running app: two rounds of name lookups in the first second, then no TCP or UDP socket at any look over 2 min 44 s, and no `tailcat.identity` in the keychain. The first app
holds a relay connection. A second start did the same lookups. By reading, a code would then carry no tailcat address and work on the local network alone. One line, `screens-mac-2/reads-map.diff`, **not built or run**.

**B. A full queue looks like a dead socket.** `build.sh` stops at 70 of 71 tests, four runs of four: `ui_shell/door_tests.blood:68`, "Also when its backlog is full".
On macOS the 9th waiting connection gets `ECONNREFUSED` (`screens-mac-2/backlog.py`); `free` in `door.blood` takes that for "nobody listens" and removes the socket. The comment and the test expect the answer Linux gives.
It needs eight connections waiting at once, and in the app only its own names are at stake now. Not mended here: the two cases cannot be told apart by `connect` alone; a lock file beside the socket would do it.

## Section 9, the probes named

Built in scratch; for finding B the tests were let fail (`|| true`) and the program built after them. Bare program and bundle (`org.vulti.blood.probe`) gave the same.

| Probe | Right | Notes |
|---|---|---|
| `apple` | 1 of 1 | "all 57 methods are on this Mac: yes" |
| `notice` | 5 of 5 | 20 further runs, 20 right: mended |
| `overwritten` | 2 of 2 | |
| `account-door` | 2 of 2 | "came in: ssh-add (zsh)"; `ssh-add`: "communication with agent failed", as wanted; the socket is gone afterwards |
| `words`, own lines | 3 of 3 | |
| `words` beside the Swift | en_AU 30, de_DE 32, ja_JP 32, ar_SA 30, of 32 | below. `words-swift.swift` compiles as it is. "2 months ago" is mended |
| `windows share-away` | 1 of 1 | the menu was there at 3 s and gone at 4 s |
| `windows share` | **needs the owner** | the menu opened at the window's left edge, 81 points below its top, not at the bottom; a posted Escape did not close it; ended by pid after 30 s, so no "the answer" line |

The wrong lines, 6 and 7 (this Mac is forced to 24 hours):

| | Blood | Swift |
|---|---|---|
| en_AU | 9:05; 26 Dec 2026 at 9:05 | 09:05; 26 Dec 2026 at 09:05 |
| ar_SA | ٩:٠٥; ١٧ رجب، ١٤٤٨ هـ، ٩:٠٥ | ٠٩:٠٥; ١٧ رجب، ١٤٤٨ هـ، ٠٩:٠٥ |

In the third run it was the German that differed, the other way round (Blood 09:05, Swift 9:05); English and Arabic agreed.

## Entry 40: the first start with no argument

- **Links and starts:** no word from the linker; the window came within 4 s; nothing printed.
- **First screen, all its words:** "VULTI", Scan, Add vault, "Version 26.6 (1)". No "software key".
- **Folders made:** `~/Library/Application Support/Vulti Blood Screens` (0700; only the two sockets, gone after the end) and `~/Library/Group Containers/243DQ8379V.org.vulti.blood.screens.shared`. I did not look inside the second: macOS could have asked whether this session may.
- **Keychain, by attributes:** `org.vulti.blood.screens`: `identity.pq`, `identity.enclave`; `org.vulti.blood.screens.shared`: `quickkey.enclave`, and `get.throttle` from step 2. Made at the start, with no question. The second start made them no anew (`identity.pq` has the same time). Only names I asked for are listed.
- **Beside the first app, 2 min 44 s:** the screen did not change in nine looks, neither app shows a device or asks anything (the first app's window was read, never worked). **This says little about the two meeting:** with no vault and no code this app opened no port.
- **Dialled:** name lookups only (finding A).
- Quit and one more start: the same screen.

## What stays on the Mac

- The two folders above, the four keychain items, `~/Library/Preferences/org.vulti.blood.screens.plist` (window frame, help seen, `sshAgent = 0`), and macOS's own Metal cache for the id.
- Launch Services knows `Vulti Blood Screens.app` and `Vulti Blood Probe.app` in SCRATCH/e37. The first claims files as an alternate, so it may stand under "Open With".
- `SCRATCH/e37`, 1.9 GB, with the bundle: `SCRATCH/e37/r/target/ui-shell/app/Vulti Blood Screens.app`. A restart may clear it. Beside it `wrong/Vulti Blood Wrong.app`, which ends with code 3.
- No program of this run still runs.

Two slips: `open -g -a TextEdit` was sent to the TextEdit that was already running, so it may have an extra window; and a listing of launchd's jobs filtered for "vulti" also showed the real app's label. Neither was touched further.

## Needs the owner

**Test vaults only.** With finding A mended first, the network part is worth more.

1. **A vault in the real app (one Touch ID each).** In Terminal, no argument:
   `"SCRATCH/e37/r/target/ui-shell/app/Vulti Blood Screens.app/Contents/MacOS/vulti-blood"`.
   Add vault, "This computer, a picture key and a QR code", a made-up name, and follow it. Say when Touch ID is asked and how often. Command-Q, start it again, Unlock. Say what it asks for and whether the vault opens. If macOS asks anything else, write its words.
2. **The two apps beside each other** with that vault open for two minutes: neither may show the other as a device or ask anything.
3. **`windows share`:** `"SCRATCH/e37/papp/Vulti Blood Probe.app/Contents/MacOS/vulti-blood" windows share`, then close the menu with Escape. "the answer: cancelled" must come. Choose no service unless you want to.
4. **Login Items** in System Settings: "Vulti Blood Screens" is not there.
5. Step 3 and 4 beside the first app **with its SSH agent on**, if that matters to you.

## Not run

A vault in the real app, anything with a second device, the mend of finding A, `windows share` to its end, `sfltool dumpbtm`; the rest of section 9 and section 10, which entry 37 does not ask for.

## Files in `screens-mac-2/`

`step2-open-files.txt`, `step4.txt`, `step5-6.txt`, `step7.txt`, `first-app-before-after.diff` (only the new app's own keychain items differ), `probes.txt`, `words-diff.txt`, `share.txt`, `backlog.py`, `backlog.txt`, `reads-map.diff`.
