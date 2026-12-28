# Wipes that wipe a copy

By session "secure", on official Blood 0.0.23, Linux, test values only. No Mac has run this; no cryptographer has seen it.
Toolkit: `ui-motion` and `ui-all` as of 27 December. App: `main` at 882da3a0.

## Forms
Each block was looked at when it was freed (`linux.sh forms`, `forms_tests.blood`).

| Leaves the secret | Reaches it |
|---|---|
| `match p { .A { t } => { let x = t; wipe x } }`, `if g.code is .Some(x) { let y = x; .. }`, with `p`, `g` a `mut` or read parameter | the same on `std.mem.replace(mut p, ..)`, on a local that owns, on a call's result |
| `for b in xs { let c = b; wipe c }`, also when `xs` was moved in | `for b in mut xs`, `for b in move xs { let c = move b }` |
| `for t in [e.a, e.b]` (a list of copies) | each by its name |
| `s.trim()`, as `view str` too, and for `.is_empty()` alone | `sites.trim(s)` |
| `let t = e.totp ?? ..`, and `let p = x.clone(); wipe p` (both seen in the app) | `let .Some(t) = e.totp else { .. }` |
| `e.clone()` of a text up to 23 bytes: inline, so each move, and a map's slot, keeps it (seen in the app) | `e.twin()`, `vault.text.own(x)` |

## Counts (`copywipes.py`)
| Sources | Files | Wipes | Of a copy |
|---|---|---|---|
| `pkg/ui`, `ui-motion` | 347 | 139 | 0 (2 told, both read: a selection's `.end()`, a `mut` field) |
| `pkg/ui`, `ui-all` | 335 | 138 | 0 (the same 2) |
| `ui_secure`, `ui_proto`, without the proof itself | 31 | 18 | 0 |
| `ui_app` | 251 | 1502 | 5 (`Put.wipe` three times, `sharing` twice), and `End.wipe` of a clone; 7 more told, read as sound |
| the other ports | not all read | | `net/road/way.blood:89` wipes a clone of a received frame (networking's to mend) |

134 wipes in `ui_app` the tool cannot tell; those outside the tests were read by hand: none faulty.

## Why nobody saw browse's password
- The toolkit's searches run the toolkit's tests: no code of the app is in them.
- `leftovers.py` worked the app by its screens alone. The walk had no step for the helpers' door, so `Put` was never made. Everything it did before Lock was
  also covered by later work; what a browser asks of a locked app is the last thing done.

## Added (for A: `blood/ui_secure/app/walk.patch`, the tests, then `wipes.patch`, the mends)
- `walk.blood`: `browser FILE`, one request by the real door. `leftovers.py`: query, find, save, edit and code, before Lock and after it.
- `walk.blood` also: `typefile FIELD FILE`, so that a script types a secret without having it; `VULTI_STOPS=1`, which waits after each step.
- `app/steps.py`: the memory after EACH step, for 11 secrets that the walk put in; see below. `app/walk_freed.py`: the freed blocks alone, 13 words.

Found with them, and mended in the patch. Places in memory after the request to a locked app:

| Request | Before | After |
|---|---|---|
| save | 9 | 0 |
| edit | 9 | 0 |
| query, find | 1 each (the login's password) | 0 |
| code | 2 (the login's password) | 0 |

- `Put.wipe`, `sharing` twice, `agent_host` twice, `End.wipe`. The job of a look never wiped its `Put`; a second `Put` stayed beside it.
- `ssh.keys_in` copied every item, cards and keys too, at each turn. `code_logins` copied every setup key. The item form dropped old values and a card's
  number unwiped. `setup_code` left the pasted code, and a picture's.
- 33 copies of an entry are `twin()` now.
- `vb_mac_new_login` took the password inline: two copies on the stack. It is in the Blood core (`mac/blood-ffi`), which the experiment's Swift wrapper calls; the released app runs the Rust core, not looked at.
  `vb_mac_*` that take a passphrase or a setup key by
  `text(..)` have the same form, by reading, not measured: `emergency.blood:143, 376`, `mac.blood:85`, `entries.blood:96`.

With the patch: 482 of 482 tests without the tag `slow`, `walk.sh` 489 good and 0 bad, `leftovers.py` passes, `walk_freed.py` has 0 places for the password, the notes, the card's number, the
key and its passphrase, the setup keys and what the browser sent. The 11 slow tests pass too.

## After each step (`app/steps.py`, about 95 s on 4 cores)
114 steps: a login, a key, a card, a Wi-Fi network and its QR code shown, edited and saved, the browser's requests, Lock, the requests again. Two counts:
blocks given back with a secret in them, by the place that did it (none is right); and copies in the process (a page gone through twice may not leave more than
once; after Lock none). A place counts at the first step it shows.

| | `main` at 882da3a0 | with `wipes.patch` |
|---|---|---|
| Places that free a secret as it is | 100, in 13 functions | 8, in 2 |
| Copies after Lock and the browser's five requests | 16 | 0 |
| Pages that leave more the second time | 0 | 0 |

The 8 are `draw_wifi_code` (the network and its password, at each drawing of the join code) and `save_item` (the card's old number): two of the six that B found by
reading, and mends in 7515bac4, which is not on `main` yet. So the check finds that kind by itself. For a gate it ends with 1 until those are in.

It does not reach: half a code whose job fails (another of B's six), sharing, a second device, agents, ssh, bots, import and export, photos, a restore.
A text of up to 23 bytes that lies in its value is seen in memory, never as a freed block of its own. Which copies in an open vault are needless it does not say.

### After A's eb226c6e
A mended by itself the wipes of copies, `agent_host`, `code_logins` and several buffers that grew. Read: right. The same measurement: 84 places, in 11 functions, and 13 copies
after Lock. `wipes.patch` is now the rest, on that commit: 8 places, the same two functions, and 0 copies. New in it: `vb_mac_pending_password`
(the Blood core (`mac/blood-ffi`), which the experiment's Swift wrapper calls; the released app runs the Rust core, not looked at) compared through `std.bytes.of_str(p)`, a copy of each earlier password that nobody wiped; found by reading, not measured.
With both patches on eb226c6e: 483 of 483 tests without the tag `slow`, `walk.sh` 489 good and 0 bad, `leftovers.py` passes with the browser's requests.

### After B's 0c140dad and the core's c99f95f5
Measured on `main` at 82c4fbab: B's two functions no longer drop the old value and the drawn code, and the core has mended both of its calls that were in this patch. 84 places, in
10 functions: B's drawing of a network now wipes a `.clone()` of the item, whose short password no wipe reaches. After Lock and the browser's requests 52 copies.
`wipes.patch`, on that commit, has no line of the core any more, and makes that clone a `twin()`: **0 places, 0 pages that leave more, 0 copies after Lock.** `steps.py` ends with 0, so it can
stand in the gate once A has both patches. 490 of 490 tests without the tag `slow`.

One more form, by A: a function that needs no service, called with the same argument in several places, seems to be kept by the compiler and handed out as a copy; one
block of 44 bytes stayed. Inferred, not read in the compiler. And `std.bytes.of_str(x)` is a copy: `b.push_str(x)`, `x.byte(i)` or `std.bytes.eq(x, y)` need none.

## The toolkit by the stricter rules
A copy is made by `for` without `move` or `mut`, by indexing, and by anything borrowed or used later. Read again by these on `ui-all` 4b4cde86 and `ui-motion`
c7b92f6f: of the wipes in `pkg/ui`, `ui_secure` and `ui_proto` the only ones on a `let` from a place are selections and pointers, no secret. 0 faulty. No place was
left in doubt, so there was no probe of a single one.

## Open
- A text file's preview is freed unwiped (22 places); 0 after Lock.
- User names, file names and a note's title are freed as they are, in the core too. Up to 20 user names stay after a browser's edit of a locked app.

## Not searched
The C and Objective-C hosts, Swift, macOS's own copies, registers and swap. Requests of agents, ssh and bots, and the sharing of vaults, by a walk: only their sources.
Threads: the walk runs its jobs one after another.

## Where it stands on 2026-12-28, and what is next
In `main`, by A: `onlooker.patch` (what the disk tells of the vault or its decoy) and `short-texts.patch` (short secrets inline on the stack; one stayed after Lock in about 1 run of 40).
In the gate: `app/onlooker.py`, one device in `push.sh`, both in `slow.sh`; `app/steps.py` in `slow.sh`, now with a third count, `inline.c`. `freed.c` follows the frame pointers and keeps
each program it looked into: `app/tests_freed.py` names no place in the app's fast tests any more. All of it on Linux.

New code: a field of an item by `app.field_of(it, key)`, not `get_cloned`; an entry by `twin()`, not `.clone()`; a secret out of bytes by `vault.text.of_bytes` or `In.secret()`.

Next, in this order:
1. The Android toolkit (`vulti/ui-android`): seven points were told to its session (the frame's text freed unwiped, runs marked secret kept in the atlas, late pieces from the keyboard, no
   FLAG_SECURE in the toolkit); read again once they are written.
2. `inline.c` where the walk does not go: sharing, a second device, import, agents, ssh and bots; and over the app's own tests as `tests_freed.py` does it.
3. `onlooker.py`: saves made while locked, members. Read and not run: when the list of members or shared codes changes, `roster.json` is written after the round, by the vault alone.
   `onlooker_broken.py` was not run again since the two devices wait for each other.
4. The compiler copies an enum's unused room as it is, old stack and all; clearing it in a move to the heap would end that whole kind. For the fork, if it is wanted.
5. On a Mac: whether access times and file numbers behave as `onlooker.py` takes them to; and the runs of part 11 in `reports/handoff/mac/ui/secure.md`.
