# Adding to blood/ui_app

For the screen sessions. The app as it is: `reports/ui/screens-plan.md`. The rules of decisions 36 to 41: the end of `reports/handoff/ui/BRIEF.md`; this file says how they are met here.

## Whose file is whose

| Files | Owner |
|---|---|
| `state`, `work`, `jobs`, `main`, `walk` `.blood`; `core/` (but for the rows below); `screens/look`, `fields`, `way_in`, `list`, `entry` `.blood`; `workspace.sh`, `direct.py`, `test.sh`, `broken.sh` | A |
| `groups/items.blood`, `screens/items.blood`, `screens/codes.blood`, `screens/health.blood`, `work_items.blood` | B |
| `groups/sharing.blood`, `flow.blood`, `core/link.blood`, `tests/two_tests.blood`, `pair.sh` | C |
| `groups/system.blood`, `screens/settings.blood` | D |
| any new file | who makes it: `screens/<topic>.blood`, `core/<topic>.blood`, `tests/<topic>_tests.blood` |

A shared file that lacks something: tell session A (or the coordinator) what you need, or add a line yourself in a commit of its own, rebased, with nothing renamed, reordered or reformatted.
Most of the time you need not: **your `groups/` file is wired in already.** The emergency key's screens (`way_in`) stay with A.

## A text or a step that differs by system

The screens are written in the released Mac app's English, and `core/os.blood` is the one place where another system says something else: `ROWS` has the Mac's
text and what iOS, Android, Linux and Windows say instead, in the released apps' words, which have translations. `s.t`, `with` and `count` ask it; a screen does
nothing. How the person is checked is `words.check()` in a sentence and `t("Touch ID")` under a picture.
What a system has not at all (the SSH agent, Safari's extension, other accounts) its screen leaves out: `s.words.os.agent()`, `.apple()`, `.phone()`, `.computer()`.
Which system it is: `core/this_os.blood`, one line, which each system's workspace replaces by its own.
`names.py` (first in `push.sh`) refuses a text that names something of a Mac's and has no row. The sweep of all screens draws each page on all five systems and
looks for another's names (`tests/os_names.blood`); a page the sweep has not asks `app.os_names.on_each(mut w)`.

## The shape

- `on(state, message)` changes state, and nothing else. It opens no file, uses no key, calls nothing slow.
- `draw(state)` makes the tree, and changes nothing.
- A `Do` is what needs the device or the core. It runs right after the turn, on the thread that draws: **a few milliseconds at most**.
- A `Job` is everything longer. It runs on another thread; its `Answer` lands in a later turn.

## How to add

Your group's file has one enum for each: `State`, `Msg`, `Page`, `Sheet`, `Screen`, `Do`, `Job`, `Answer`. In group B (`app.items`), for example:

| | |
|---|---|
| **State** | a field in your `State`, with a value it begins with. Wipe it in `close` if it is the vault's |
| **Message** | a case in your `Msg`, done in `on`. Sent from a screen as `.Items { msg: .Yours }` |
| **Page** over the list | a case in `Page`, drawn in `draw_page` with `app.over(...)`. Go there: `s.path.push(.Items { page: .Yours })`; `.Up` goes back |
| **Sheet** | a case in `Sheet`, drawn in `draw_sheet` with `app.sheet(...)`. Open: `s.sheet = .Items { sheet: .Yours }`; `.Cancel` closes and wipes the fields |
| **Screen** in place of the list | a case in `Screen`, drawn in `draw_screen`; `kind` gives the name the Swift app has for it (`AppModel.Screen.kind`), which scripts wait for |
| **Device or core** | a case in `Do`, done in `work`. Ask: `s.todo.push(.Items { work: .Yours })` |
| **Slow work** | a case in `Job` and one in `Answer`: `run`, `land`, `drop_answer`. Start: `s.start(.Vault, .Items { job: .Yours })` |
| **Text** | `s.t("...")`, `s.words.with("... {0}", [..])`, `s.words.count(n, "{0} ...", [])`, with the English the Swift gives `tr`. `words.py <vulti clone>` finds one that no table has |
| **Secret field** | `secret(s, mut v, at, ...)`, the toolkit's secure field; its text is `s.typed[at]` (`text()` is a copy: wipe it). The numbers from `ITEM` on are a sheet's own |
| **A secret value** | `copy_row(...)`: masked, Reveal, Copy. Its text comes from `App.value` by the row's key, and is drawn from and copied out of the toolkit's store. Never `Board` for a secret |
| **Entry changed** | `s.open.save(entry, s.now)?`, then `s.fill()`; `filled` is called in each group |

**A job**

- It gets copies, or numbers of the core's objects. It never sees the state.
- `.Run` belongs to the screens of a run: Cancel forgets it. `.Vault` belongs to the open vault: Lock forgets it. A forgotten job still ends; `drop_answer` wipes what it brings and ends its objects. Write that case first.
- While it runs the screen shows what the Swift shows: ask `s.is_running("items")`, or keep a field of your own.
- Two run at once, in no order you can count on. If one needs another's result, start it in `land`.
- **One object of the core, two threads:** the second caller waits (`direct.py` gives each call the lock that the Swift wrapper has). So the drawing thread must not call on an object that a long job holds: a save while
  a job works in the same vault waits for each of that job's calls. Give a long job copies.
- **Ending an object** waits too, and never skips it. From the state let go of it with `s.let_go(number)` (`let_go_open`, `let_go_alone`), not `app.call.end`: with a job out it is ended and wiped beside the window. In a job `app.call.end` is right.
- "closed" now means one thing: the object is ended. A job may meet that after a Lock; its answer is dropped anyway.
- What it calls of the system must be safe on any thread: a service with state holds it in a `Shared`. The compiler refuses the rest.

## Asking the system

Panels, the Trash, a kept folder, Photos, text or a code in a picture, a PDF's page, links, the reminder, dates and sizes in words: all of it is ONE service, `app.host.Host`, and it is in the `needs` of `work`, `land`, `heard` and `run` already.

- **What waits** is a case of the shell's `ui_shell.jobs.Job` (the table is in `reports/ui/shell-inventory.md`, "For the screens"). From anywhere, also from `on`: `s.ask(.Run, .Open { ask: ui_shell.panel.Ask { kind: .Csv }, most: 50000000 }, .Sharing { wanted: .Yours })`.
  The answer comes to your group's `heard`, with your `Wanted`. Its bytes are yours to wipe (`app.host.wipe`). `Failed` and `No` are answers a person must see.
- Cancel leaves what a `.Run` asked for and Lock what the `.Vault` did: what comes then is wiped.
- **What answers at once** is a case of `app.host.Now`: `app.host.Host.now(.Site { url })`, in `work`.
- **It grows by a case, never by a service:** a line in the Mac's layer and one in the stand-in (`core/host.blood`). No signature and no test changes.
- **Tests:** `app.host.Quiet` where nothing is asked; `app.host.Told(table)` where the test says what the person does (`table.say`) and looks at what was asked. In walks: `app.host.Desk`, a folder (`open/<kind>`, `saved`, `trash`, `kept`).
- **STILL TO COME:** the layer that joins it to `blood/ui_shell` on the Mac. Until then a window has the folder too. `app.device.Panels` stays for what uses it; use `ask` for what is new, since a panel must not hold the drawing thread.
- **Two kinds of job:** `jobs.blood` is for the core and the disk, `ask` for what macOS does. Cancel and Lock treat both alike.

## What must hold

- **Nothing traps.** A trap ends the app and no clean-up runs. Never index with a number from a message, a file or another device before you compared it; find an entry by its id each time. Add your messages to the test "no message, in any screen, with any number, is a trap".
- **Secrets** are not in a log, an error, a description (`describe`), an identifier or a script's output. Wipe a copy where you made it (`defer`). A short secret text (up to 23 bytes) lies inside the value that has it: make it with `vault.text.own`, as `mac.wire.In.secret` does.
- **Every wipe of a secret has a test** that it reaches the secret, not a copy (see the table under "wipes" below): a case of the memory search in `tests/wipes_tests.blood`, or for one call the quick probe `app.wipe_copies_tests.copies(|| the_wipe(mut x)) == 0` with a secret of `app.wipe_copies_tests.long()`. The probe sees a wipe of a copy, never a copy that nobody wipes: `BTreeMap.insert` lets go of the old value as it is, `get_cloned` gives one to wipe. Those only the search finds.
- **A refused save is shown**, and the form keeps what was typed: fail out of `work` or `land`, and `App.trouble` puts it in `s.error`, which the list and every sheet with `sheet_buttons` show. Never catch it and go on.
- **A refusal is shown.** A delete or a replacement in the keychain can be refused (`Store.delete` says gone, missing or refused; `Store.set` says when the old value stayed). The screen says so, in the shell's words, and never "done". One test for each such screen, with a stand-in that refuses.
- **Keys:** the three device keys only by `ui_keys.identity`, `ui_keys.quick`, `ui_keys.ssh`. Helper sockets only by the shell's `door.blood`. Touch ID and the camera wait: from a job, never from the thread that draws. The real clipboard only by `secure`'s, which has the guard process.
- **The core is called through `app.call`**, which reads the answer's frame. Look in the function's file whether its answer begins with u8 0 (`checked`, `bytes`, `made`) or not (`plain`, `answer`): the wrong one gives a fault with a strange number, or an empty text.
- **No cryptography, no new dependency.**

## Looks: as the Swift app (39, 41)

- Sizes, paddings, radii, colours, fonts and durations come from the Swift, by file and line, not by eye. Write `// RootView.swift:612` beside the number.
- They live in `screens/look.blood`: colours in `Ink`, the text styles as constants. What is missing there, ask for or add. No colour, and no glass, anywhere else.
- **One layout for every size.** Take room from the parent (`.Fill`, `max_w`) or from `s.w` and `s.h`; never a number for one device. Portrait only.
- Tests: `for size in app.walk.SIZES { w.resize(size.0, size.1); ... }`: the smallest, the default, tall, wide, and text at 1.6 and 0.75. `w.outside()` is what is cut off at the sides; `w.frame("text")` gives x, y, w, h to compare with the Swift's numbers.
- A script that brings the screen to its state goes into `scripts/look/<state>.txt`, by the names of `reports/handoff/mac/ui/reference/`.
- A difference is a fault. If it is not worth its cost, propose a row for `reports/ui/visual-differences.md` to the coordinator. A gap of the toolkit goes to the coordinator at once; go on behind a stand-in.
- **Known:** what is drawn today was written before decision 39 and does not meet it. A goes through `look` and its own screens; do the same for the parts you take over.

## Screen readers

- Everything that can be pressed has a name; what only decorates is `v.decorative()`. A row says its content in one text, never a secret.
- A list answers `InputKind.RevealRow { row }` with `list.reveal(row)`, or its rows out of view cannot be reached (`draw_lines` in `screens/list.blood`). Roles for links, check boxes, tabs, menus and more: `reports/ui/a11y.md`.
- Secrets: `reports/ui/secure-for-screens.md`. Menus, windows, drops, links, the status item: `reports/ui/system-rows.md`.

## Wiping a secret

A wipe of a copy leaves the secret where it was, and nothing says so. What 0.0.23 does, found by searching a process's memory:

| Wipes the one there is | Copies, so the first one stays |
|---|---|
| `if std.mem.replace(mut o, .None) is .Some(t) { let x = t; … }` | `if o is .Some(t) { let x = t; … }`, `match p { .A { x, .. } => { let y = x; … } }`, on something borrowed |
| `for b in move v { let c = move b; … }`, `for b in mut v { b.zeroize() }` | `for b in v { let c = b; … }`, also over an owned `v`; `let x = v[0]` |
| `let .Some(t) = e.totp else { … }`, `if o is .Some(t) { … t … }`, to read | `let t = e.totp ?? …`; `if o is .Some(t) { t } else { "" }`, `match o { .Some(t) => t, … }` as a value |
| `word(mut b, e.notes)`, a field at a time | `for t in [e.notes, e.label] { … }`, `[(…, p.value)]`, `std.bytes.of_str(s)`, `.clone()`, `.to_vec()`: wipe those |
| `Bytes.with_capacity(all it will need)` | `Bytes.new()` that grows: each smaller block is given back as it is |

- 0.0.25 refuses the loops, lists and matches of the right side. It takes `v[0]`, `??`, `if … { t } else …`, `of_str` and a block that grows: those only a search finds.
- What you wipe gets a case in `tests/wipes_tests.blood`, which searches this process's memory after each, and a line in `broken.sh` with the copy put back. `leftovers.py` searches the app after Lock, but only what its walk goes through: a page of the vault, Reveal, Copy, the forms, a save. Not the extension, agents, AutoFill's panel, a save while locked, another device's events.

## Tests, before each push

```sh
# once: the toolkit with our gaps closed, and its std, built by the stock 0.0.23 compiler (40 s)
git clone -b vulti/ui-all https://github.com/vultisig/blood <src>
(cd <src> && git checkout <PIN of workspace.sh> && blood build --std-store <std>)     # again whenever A moves the pin
. <env of Blood 0.0.23>; export BLOOD_SRC=<src> BLOOD_STD_STORE=<std>
blood/ui_app/workspace.sh $W                      # once, and after a change of the core
(cd $W && blood check app && blood build app.main --release -o $OUT)
blood/ui_app/test.sh $W                           # every test
VB_MADE=1 blood/ui_app/slow.sh $W                 # the slow ones alone, a line for each
blood/ui_app/walk.sh $OUT <new folder>            # the Mac agent's scripts: 486 good, 4 known (reports/ui/screens-plan.md)
blood/ui_app/leftovers.py $OUT <that folder>       # what a locked app still has in memory: no password
blood/ui_app/pair.sh $OUT <that folder> <new>     # two devices: 185 good
```

- Each screen: a windowless test (state in, tree out), a script that reaches it by pressing and typing, its sizes. Each rule of yours: a line in `broken.sh` that breaks it, and the test that notices.
- A script that only shows is no test. Say what must be there (`expect`, `expectnot`).
- In walks and tests jobs run one after another (`app.Inline`), so nothing depends on time. In a window they have threads (`app.Threads`).
- "Compiled for macos-arm64" is the most that can be said here. Your Mac steps go to the coordinator.
- Blood keeps some 90 MB of cache for every workspace folder it has seen. A script that makes many sets `BLOOD_CACHE_DIR` inside its own folder and removes it at the end (`broken.sh`).
- A test counts its own group's jobs, not `s.jobs.len()`: the others start theirs.
- Push: your files by name, never `git add -A`; commit, then `push.sh <a workspace of its own>`: it rebases, builds, runs the fast tests and pushes only what is green. Never by force.
- `push.sh` also asks the fork's 0.0.25 (`next.sh`), which refuses what 0.0.23 lets through: `for b in all { let x = b; x.zeroize() }` wipes a copy, and the secret stays; so does a `match` or `if .. is` over a value that is borrowed or used later. Write `for b in mut all { b.zeroize() }`, or `match move ..`. `let x = all[0]; x.zeroize()` is wrong too; no compiler says so, `next.sh` looks for it as text. `next.known` names the functions known on the day this began; take yours out as you mend it, and add none.
- Landed: `push.sh` runs no slow test, so whoever has pushed under `blood/` runs `slow.sh <a workspace of its own>` on what is on main then (seven minutes on 4 idle cores; one after another, so that a pass is a pass), and says within the hour what it said: "slow: 11 tests, 0 failed", or which failed. A red one is mended or reported before anything else of yours.

## The window

Each group's file in `groups/` has three functions that `main.blood` calls for the main window; put what is yours there and leave `main.blood` alone.

- `shell(s, mut sh)`: each turn, to declare drops, menus, a status item or a timer. No timer while nothing moves: it wakes the whole window.
- `heard_system(mut s, ev, mut c)`: what the system told (`Msg.Sys`): a file, a link, the end of a drag. A link may hold a secret: no log, no description.
- `window(mut s, mut w)`: after the turn's work, with the `ui.Window` itself, for `w.upload_image`. It is called often: do something only when something is new.

A thread of yours that has something for the window rings the app's bell (`ui_shell.bell`), instead of being asked every 100 ms: `App.polls` is for what cannot ring yet.
What only a Mac can link lies in `on_mac/`, in the place of a stand-in of the same name in `core/`; `VB_FOR=macos workspace.sh` makes a Mac's workspace on any system, to compile it.
