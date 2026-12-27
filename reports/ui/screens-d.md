# Screens D: SSH agent, browser, AutoFill, agents and bots, settings and help

Group D's 51 rows of `screens-plan.md`. Everything here RAN on Linux with no window, unless it says otherwise. **Nothing here has run on a Mac**: no real
ssh, no real browser, no real AutoFill sheet, no Secure Enclave. Two devices are two states in one program; no run has gone over a network.

## What is there

| Rows | State |
|---|---|
| 175-181 SSH agent | built: the setting and its lines, the agent's socket, keys made on this device and for two devices, a program's request with one check, another device's ask (Sign once, Allow for 15 minutes, Decline), the banner, the menu bar item. The asks go over every open way to this vault's other devices |
| 182, 192, 194 Browser steps, Safari, AutoFill's switch | built: the steps for each browser, the extension's two folders and its host files, Safari's state, the way to the system's AutoFill settings |
| 183-188, 190, 191 The browser's requests | built, open and locked. A save, an edit and a code while locked go into `core/inbox` for the next unlock, and Get finds them here at once |
| 189 A 2FA code in the page | built: a code this device has whole, or joins from the open vault; one whose halves lie on two devices goes the whole way, from the page to the other device and back, both locked, in a test (`d_ways_tests`). The ask to an owner is group B's, joined here |
| 193 Only Vulti's own helpers | built, over the shell's door |
| 195-197 AutoFill | built, but not run on a Mac: `core/fill` (lookup, codes, a code from another device, passkeys made and used, what the system lists), and the shell's class over it (`mac/ui-shell/extensions/AutoFill.m`, words and order from `core/fill_panel`, held to `screens/d_fill` in 29 states). The system's list is written after each rebuild of the quick store |
| 198-205 Agents | built: the tools behind the door, access for chosen logins and a time, the banner and End, a password changed without being shown, sorting, secrets out of notes, pending saves, a new site's question |
| 206, 207 Bots | built: the limits, the sheet, grants and End access, the vault's record of them, a bot's Logins with its two pages. A bot's ask, Allow and the sealed grant run over a member's real session in a test. The page of a member itself is group C's: it calls `bot_page(id)` when it opens and `draw_bot` in it |
| 213, 215-219, 221 Settings, help, the app | built: the sections in the Swift's order, 23 help sheets with pictures, the help window, Docs with the site's screenshots (fetched when their page is on; no real one was), Privacy and Terms, Version, one alert, the menus with the Mac's standard words in 10 languages, Return and Esc |
| 211 Known breaches | built: off until it is turned on; the first five hex digits of each password's SHA-1, once for each password, four at a time (HealthModel.swift 110-129, BreachCheck.swift 24-52); the request itself is the shell's `BreachRange`. No real request was sent |
| 107-110 Notes | built, against difference 17 (spelling, Services, Look Up, a right-click menu, dragging selected text): a note on a page of its own, saved a second and a half after the last key, when it is left and at Lock; an empty one goes; the bar's twelve buttons and their keys; lists that go on; boxes, links; pictures from Photos, sealed among the files, deleted with the last note that shows them. The text is the toolkit's `v.rich_editor`: click, selection, undo, input methods, and every look inside a line, in the Swift's points and colours |
| 104 Files from other apps | built: dropped on the window or the Dock icon, or opened with the app. One is its form; a folder comes with its folders, 200 at most, hidden files, links and packages left out; locked, one check for all and each waits in the inbox; without a vault they wait in memory |
| 111, 114 A row's menu, dragging | built, "Add to decoy" and a note's "Show in decoy" too: the system's menu by the right button or a screen reader's action (Share, Move to, Rename, Delete); a file dragged onto a folder or the way up. The signs that stood on the rows in its place are gone |
| 91 An ID's dates | built: the system's own date field (`sh.date_field`), and where there is none the stand-in |
| 214 On trial: iroh | not built: it is there only in a build with iroh in it, which this is not |
| 220 The window's least size | was built |
| 172, 173 Co-signers | built: Settings' rows with what each last did, and Remove. The list lies beside the vault (`core/cosigners`), and two open devices tell each other of it with the open vault's proof. One that an earlier key change left out just goes; any other goes with new keys: a new code and key on one device (131), or an exported key by every device |
| 131 A new code and key, on one device | built: Settings, Backup and export. The keys are made with the one the vault was opened with (`core/renew`), shown and checked on the setup's own screens, and saved only then; the vault opens again by the new code |
| Export emergency key, two and three devices (part of 125 and 173) | built (`core/export`, `screens/d_export`): the form (a picture, or a code with a passphrase), a code for each other device, the key on every one that took part, the check on a vault of two, the name of one that did not confirm. A picture is made on the host alone until 130 is here: the others say so, in the Swift's words |
| 137 New keys in the decoy | built for both: the same steps and screens, nothing saved, a key that opens nothing |
| 149 Other accounts on this Mac | built, over the shell's `ui_shell.shared.Folder` (`core/accounts`, `screens/d_accounts`): this account's card, the others in Sharing with Share, the package and the shared files for each, what an account says that it took, its saves into the vault, the offer on the other account's home with Use and Not now, a changed package opened under the next Get's check, and leaving when it was removed. A file counts by the account that owns it, its size and that it is no link, as in SharedFolder.swift. The folder is this app's own, `/Users/Shared/Vulti Blood Screens`. Run between two played accounts over real files on Linux; no two real accounts have met, and no Swift app was on the other side |
| 16, 174 A watch | not on a Mac: the Swift's `platform.watch` is nil there (CosignerModel.swift 28, 95), so none is asked at an unlock and none is offered. A test holds it |

## The count

57 rows of the 221 (`reports/handoff/mac/baseline-features.md`): 91, 104, 107-111, 114, 131, 149, 172, 173, 175-207, 211, 213-221; and 16 and 174, which a Mac does not have. "Built" is: the code is there and its tests pass on Linux.

| | Rows | Number |
|---|---|---|
| Built | 91, 104, 107-111, 114, 131, 149, 172, 173, 175-207, 211, 213, 215-221 | 55 |
| Not offered on a Mac | 16, 174 | 2 |
| Not begun | 214 | 1 |

| Built, and yet | What it lacks |
|---|---|
| 107-110 Notes | against NSTextView (`notes-editor.md`): spelling, corrections, Services, Look Up, a right-click menu, dragging selected text. No note, picture or input method was seen in a window, nor VoiceOver tried on it |

214, iroh, is there only in a build with iroh in it, and is left out on purpose.

The rules of a note's text (`core/note_text.blood`: what each line looks like, where the cursor may stand, Return, Backspace, the bar) are held against a second reading of NoteEditor.swift in Python (`note_check.py`): 4000 made-up notes agree, 150 of them are in the tests. Neither is a run of the Swift itself.

`press Unlock` in `novault.txt` is left out of the walk: a device with no vault has no Unlock, in the Swift app too (RootView.swift 883).

## Sizes and texts

All texts are the Swift app's, by its tables (`words.py`: 606 texts of all groups, 2 in none of them, both in the agent's sheets: they have no translation yet).

| Screen | Swift | Here |
|---|---|---|
| Agent's access | AgentViews.swift 7-97: 480 by 640, margin 24, 14 between | the same; lower and narrower where the window is |
| A bot's ask | LoginAskViews.swift 7-110: 400 wide, margin 24, 14 between, list 300 at most | the same. |
| Another device's ask to sign | RootView.swift 1740-1783: 400 wide, 32 at the sides, 36 over, 28 under | the same |
| AutoFill's panel | CredentialProviderViewController.swift 185-608: 380 by 320, margin 16, 12 between | the same |
| Settings and help | VaultViews.swift 1799-1942, HelpViews.swift | 640 wide at most, as every page here |

Each is drawn at six window sizes; no button or field leaves the window. **Frames were not compared with the Swift app's pictures.**

## For the ways between devices (group C)

| For | Calls |
|---|---|
| Another device of this vault connects | send `open_ssh_asks(s)` and `bot_answers(s)` |
| Each turn | send `take_ssh(s)` to every device of this vault; of `take_bots(s)`, `way` 0 to every device of this vault, any other to that member's session |
| A message from a device of this vault | `heard_ssh(s, m)`, `heard_bot_done(s, m)`: true when it was theirs |
| A member's session opens, says hello, sends, closes | `open_bot(s, member, key)`, `bot_hello`, `heard_bot`, `shut_bot`. The share package goes before what `take_bots` has for it |
| A bot asks for a 2FA code | `bot_code(s, member, host, username)`: the login whose code goes at once |
| The app starts, or comes to the front | `app.fill.take_pieces(now)`: the halves of codes that AutoFill left |

`app.shares` has the sharing record of the open vault (`state`, `change`, `given`) and `note`, which writes the vault's activity. `app.lockbox.record` writes it while locked.

## Checks

| | |
|---|---|
| Tests of the group | 71 of 71 |
| All groups' | 311 of 311, 6 of them slow, 2026-12-27 01:12 UTC. Each push runs the 305 fast ones again, on what is on main then |
| The helpers as real programs (`helpers-check.py`): agent, browser, an SSH client, and strangers, against the app's side on Linux | all well; OpenSSL verifies the SSH signature. With the caller's check broken, four of them fail |
| Broken copies | browser and agents 29 of 29, SSH 16 of 16, the breach check 5 of 5, the browser's refusal 1 of 1, settings and help 9 of 9, bots 20 of 20, AutoFill and the locked activity 18 of 18, saves while locked 5 of 5, the one alert 2 of 2, saves beside the window 8 of 8, the lock of the activity 2 of 2 |

A grant that the app seals for a bot is opened in the test with the bot's key by the core's own code. **No vulti-agent has opened one.**

The activity of a locked device is read a few seconds after an unlock, beside the window: every cell of its box is tried, which takes 116 ms on this Linux machine
(`--release`), and making the box once 106 ms.

What a browser saves, edits or uses, the bots' record and their activity, is saved beside the window (`App.change`). The helper is told once the disk has it or has refused it; what is asked meanwhile waits. The app and AutoFill both
write `main/codes-out.json` and `main/activity.bin`, each under a lock (`Disk.alone`). The Swift app has a lock for the first alone.

## Known gaps

- `quick.bin` has no halves of codes that need two devices: `core/quick.work_of` leaves out the core's `code_pieces` (UnlockedDevice.swift 162), so Get and AutoFill do not find such a code yet.
- An agent's access ends when the app does; the Swift app of `3f6bfc16` keeps it over a restart (AgentRotation.swift 268 to 325). Which of the two it is to be is asked.
- **Open:** what an agent changes through its tools is saved while the window waits, since the tools want the answer in the same step: 500 to 547 ms for each change with 10,000 logins (12 changes; Linux, `--release`, files on a disk). A call that only reads takes 9 to 13 ms.
- The help's file and screenshots were never fetched for real: no request was sent (https://vulti.org/help.json, under 2,000,000 bytes).
- The breach check's replies are copied for each report: some 40 KB for each password. Not measured with a large vault.
- The menus' words in ten languages are the Mac's own, read on one; "Enter Full Screen" alone is from memory.
- Password health, "Let an agent change them" (`screens/d_setup.blood`): four agents, their texts byte for byte the Swift's (held by the hashes of the texts made out of AgentMCP.swift). A part of the text cannot be selected with the pointer, as in the Swift; Copy prompt takes all of it. Its sizes and places are the Mac's look branch's to set.
- What a person can reach is held by pressing: `tests/crawl_tests.blood` (all groups, slow) and `tests/d_reach_tests.blood` (what one device alone never shows).
- Days, times and "2 hours ago" are the system's, in the person's language and time zone (`core/dates`). A page may not ask while it is drawn: the first frame that needs a day it has not had yet shows the app's own ("3 Mar 2026", in UTC), and the next one the system's. In tests, walks and the web's demo the app's own stays. Not seen on a Mac yet.
- Which folders are packages macOS says, as in the Swift (`Disk.package`); where it says nothing, and on Linux, the name's ending does, a list of 46. Its answer was not seen by this app on a Mac.
- Under Open With and on the Dock icon `bundle.sh` offers files to the app as the released one does (decision 44). A real one from there has not come yet.
- The system's own menu, the drag and the date field were not seen: on Linux the tests stand in for the window's side of them.

- **A key change was run between Blood devices alone**, in one program and over the walk's folder: never with a Swift device, and not over a network. The messages are the Swift app's by reading. The resharing itself is the
  core's, held against the Rust core by `mac/differential` (sessions).
- On the picture's screen the line "Do not proceed unless all devices have the same key displayed here" is left out until every device shows it (130).

## For the owner

A new text, in no table: "The keychain did not delete the SSH key from this Mac." (`d_ssh.blood`). The Swift app says nothing when the keychain refuses that. It is **in English only**, in every language: the tables are vultisig/vulti's `i18n/words`, which this work does not change. Difference 11 of `visual-differences.md`.

One point about the bots' sheet went to the coordinating session by message.
