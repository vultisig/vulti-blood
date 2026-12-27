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

## Added (in `blood/ui_secure/app/wipes.patch`, for A)
- `walk.blood`: `browser FILE`, one request by the real door. `leftovers.py`: query, find, save, edit and code, before Lock and after it.
- `app/walk_freed.py`: every block that the whole app frees in a walk, for 13 words.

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
- `vb_mac_new_login` (the core, also in the Swift app) took the password inline: two copies on the stack. `vb_mac_*` that take a passphrase or a setup key by
  `text(..)` have the same form, by reading, not measured: `emergency.blood:143, 376`, `mac.blood:85`, `entries.blood:96`.

With the patch: 482 of 482 tests without the tag `slow`, `walk.sh` 489 good and 0 bad, `leftovers.py` passes, `walk_freed.py` has 0 places for the password, the notes, the card's number, the
key and its passphrase, the setup keys and what the browser sent. The slow tests: not all run with it yet.

## Open
- A text file's preview is freed unwiped (22 places); 0 after Lock.
- User names, file names and a note's title are freed as they are, in the core too. Up to 20 user names stay after a browser's edit of a locked app.

## Not searched
The C and Objective-C hosts, Swift, macOS's own copies, registers and swap. Requests of agents, ssh and bots, and the sharing of vaults, by a walk: only their sources.
Threads: the walk runs its jobs one after another.
