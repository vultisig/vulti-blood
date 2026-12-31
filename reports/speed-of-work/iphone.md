# The iPhone: a program for its speed, and what it says so far

2026-12-31. **No iPhone and no simulator has run this yet.** There was no program for it; now there is one: `ios/ui_shell/time.sh`, branch `vulti-wip/speed-rows`,
0342bd6378ba417b06592967f751919599d086ed. It works the app by its script driver: a fresh install, a TEST vault with a picture as its key, 1,000 made-up logins by a CSV, locked, opened again.

The same script on Linux, without a screen: the app's own work alone, no drawing, no UIKit, 4 fast cores, a test build without the last optimizing; two rounds.

| | median, ms | worst | stood still at most |
|---|---|---|---|
| The key read from its picture | 846 | 852 | 92 |
| Opened, 1 login | 12 | 12 | 0 |
| The CSV of 1,000 read and shown | 8 | 8 | 2 |
| 1,000 logins imported | 628 | 724 | 8 |
| Locked | 4 | 5 | 5 |
| The key read from its picture, again | 924 | 1,006 | 168 |
| Opened, 1,001 logins | 127 | 133 | 0 |
| Settings | 1 | 1 | 1 |
| Six letters in Search | 7 | 8 | 8 |
| A login opened | 5 | 6 | 6 |

"Opened" is until Lock is there; whether every login is in the list by then is not looked at.

## For the Mac agent (the simulator; about 20 minutes; nothing of the owner's is touched)

    ios/ui_shell/build.sh sim OUT
    ios/ui_shell/time.sh DEVICE "OUT/<name>.app" NEW_FOLDER 5

DEVICE: a simulator of your own. `drive.m` has new lines that Apple's compiler has never seen: errors whole, and what is plainly a slip mended and said. The table it prints, whole, to
`reports/handoff/ios/time-1.md`; where a row says NOT THERE, that round's log.

## What it does not give

- **A phone's own times.** A simulator has the Mac's processor: it says which row stands out, not what a phone takes. On the iPhone Air a test build would go over the installed app and
  its vault, and `check-device.sh` refuses that, rightly. It wants an app id and a profile of a trial's own, which is the owner's to register. The core alone can be timed on a phone
  before that, as queue 177 does on the Pixel; for an iPhone that program is not written.
- **The released app beside it.** It has no script driver, and working it on a phone would be on the owner's own vault. Its Mac times are in `where-it-is-slow.md`.
- The start of the app: `reports/handoff/ios/opt-2.md` has it (first launch 459, later ones 280, simulator). AutoFill, a second device, scrolling.
