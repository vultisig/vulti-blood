# The app killed during a save, a start and an opening

1 January 2027, `checks/walks/ways/kills.py`. One whole app on Linux, a vault of this app's own with 100 or 1,000 logins. A round: a login is saved and given a second. Then one of these:

- a login is saved, changed or deleted, and the app is killed 0 to 250 ms after the press;
- the app is killed three times while it starts;
- the app is killed three times while its vault opens.

Then it is started and opened, and every login is held against what was saved.

| Program | Rounds, 100 and 1,000 logins | Killed presses on the disk, not on the disk | Killed while starting, opening | Wrong |
|---|---|---|---|---|
| d714aef3c | 160 and 100 | 113, 69 | 99, 135 | 0 |
| 668c78aff | 320 and 100 | 205, 96 | 177, 180 | 0 |
| b4f62f2e8 | 320 and 100 | 221, 100 | 141, 156 | 0 |

Every vault opened. Each login that had its second was there, as it was, once. The one of the killed press was there or not; a save is shown before the disk has it. Four more runs with d714aef3c ended early, on a sentence that my script did not answer: after a kill in the middle of a write the app says at its next start "Your last change may not be saved. Check it."

**Two and three devices**, d714aef3c, `ways.py` with `KILLS=14`: eight walks with their ways cut by lot, 93 kills and 37 more while starting, 161 logins, 67 files. At the end all devices the same and as it was saved; no change late.

With a login taken from what was read (`PLANT=1`) the check says so.

## Not covered

A Mac, Windows, a phone; the keychain of any of them; a vault that a released version wrote; the loss of power, where the disk itself may forget; 10,000 logins. The program had its test doors, and the switches of a test build.
