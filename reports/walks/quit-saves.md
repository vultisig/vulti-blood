# Save, and the app is gone

1 January 2027. What a person pressed Save on is on the disk before the vault closes, whatever closes it. And a press on Save is taken whatever else is being saved.

## What was lost

A save waits its turn while another one is written. If the window ended in that turn, the save that waited was dropped. Two whole apps with one vault, one of them changing 24 logins, the other saving a new login and ending; then it is started again and its vault is read.

| Save, then | Logins | Before | Now | Vault closed after, median and worst, ms |
|---|---|---|---|---|
| quit, in the same turn of the window | 1,000 | 0 of 10 there | 10 of 10 there | 61, 76 |
| quit, in the same turn | 10,000 | 0 of 5 there | 10 of 10 there | 420, 626 |
| quit, one turn later | 1,000 | 20 of 20 there | 10 of 10 there | 59, 69 |
| quit, one turn later | 10,000 | 10 of 10 there | 10 of 10 there (1) | 425, 457 |
| Lock, in the same turn | 1,000 | 5 of 5 there | 10 of 10 there | 67, 106 |

(1) Run before main was merged in and before the limit of ten seconds; not run again.

Before, the vault of a quit was closed after 0 to 4 ms: it did not wait for the save.

## Each way out

| Way | What it does now | How it was checked |
|---|---|---|
| Quit, the window closed | waiting saves are written, then it locks; up to 7 s for a disk that does not answer | whole app; Linux app, by hand of a script |
| Lock, and the lock by time | the same; 3 s for a disk that does not answer | whole app, unit test |
| Sleep, screen lock, another account | the same | unit test; on the Linux app that it locks |
| End of the session, shutdown: Linux | new: the app hears it, locks, saves and ends, after 10 s at most | Linux app |
| End of the session: Windows | waits up to 4 s, was 1.5 s; Windows gives 5 | on real Windows, x64 and arm64, by the Windows session (runs 53072660335 and 53072713940): one run each at 1, 1,000 and 10,000 logins, the login there every time, before and now. At 10,000 the app of before came to 1,501 ms, its limit; now 1,060 and 1,139 |
| iPhone to the back | the way of the screen lock, in time that the app asks iOS for | read, not run |
| Android to the back, or ended | the way of Lock, and of the app's end | read, not run |
| Mac: sleep, quit, sign-out | the ways above; macOS waits up to 30 s for sleep | read, not run |
| The power gone, or the program killed | what was not written yet is lost, as before | not changed |

All that waits has ten seconds together, by the clock, also on a slow disk that answers each time. What is left then is told on the locked home: "Could not save the vault". At a quit there is no window to tell it in. The next start tells it only if a write was cut in the middle.

On the Linux app: the end of the session with nothing to save, 0.06 s. With a disk that never answers, 10.5 s; a closed window then, 8.2 s.

## A press on Save

Save in the form of a login or an item was off while the app saved something by itself, and a press in that moment did nothing. Now it is taken and waits. A second press adds nothing. Cancel takes one back that still waits. While it waits no other form can be opened over it.

## Checks

- Full fast suite of the app: 1,038 of 1,038.
- `checks/linux/vault.py`, all scenes: 51 of 51. The app without the new part fails its scene "ended".
- Nine broken copies, "waits:" in `tests/items_broken.txt`: each fails its test.
- `checks/net/two/three.py`, part `quits`, for the table.
