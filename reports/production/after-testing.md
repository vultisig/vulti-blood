# After the testing: what was left as it is, on purpose

One entry for each: what is so today, and what could be done.

## A vault that is too large for one device package

An open device brings a locked one what Get needs, in one sealed package of at most 512 KiB. That is some 4,700 plain logins
(3,000 made-up ones take 333 KB); long notes make it fewer.

- Over that no package goes. The link stays, and saves, codes, records, the count and the list of changes go as ever.
- Get on the locked device has what its own last unlock made, or the last package that fitted. A password changed elsewhere since
  then is the old one there until its next unlock; the Inbox says how many changes there are, and which.
- No shortened package is sent: it takes the place of everything Get has there, so it would take logins away.
- **Not done: a sentence in the app.** The open device knows, and could say that there are too many logins to bring to a locked one,
  and that unlocking it brings the newest. It wants every language. The locked device cannot know without a new field in a message.

Tested on Linux with devices in one process, to the byte at the limit. 6,000 and 20,000 logins linked there; on real devices not run.

## A member's saves that wait, in a vault of many thousand logins

Whether a member's save would only wait for the owner is tried on a copy of the vault's log, on the thread of the window, one save in a
round (`Open.only_waits`, vulti-wip/held-saves 84836d57d). One look, release build, Linux, four cores busy with other tests besides:

| logins | one save |
|---|---|
| 303 | 7 ms |
| 1,003 | 23 ms |
| 3,003 | 87 ms |
| 10,003 | 345 ms |

- So up to some thousand logins nobody sees it. At ten thousand the window stutters while they are looked at.
- If a record of another device comes in at the very end, those that wait are tried again in one go (`Taking.finish`): 20 at most, so some
  half a second at 1,000 logins and 7 seconds at 10,000. Worked out from the table, not run.
- **Not done: the same as a job beside the window**, as the vault's own reading is.

## In a browser: the first read of the activity box

Some five seconds after a new vault was made the page stands still for 1.6 to 2.2 s for each device in it, so about 4 s with two, while the app
seals and reads its activity box (`app.lockbox.left`; profiled, reports/web/demo.md). Elsewhere that runs beside the window. Later: its two steps in
two turns, which halves the longest stand-still. Whether the second step may be left out on the first run is the core session's to say.

## A broken copy that no test catches: what was left out of a hello

`sharing-broken.sh`, "frame: what was left out of a hello counts as said" (`core/auto.blood`, `device_hello`), had never been tried: the runner's `echo` lost
a backslash of its line, so the copy did not build and counted as neither caught nor missed. With the runner mended (4442) it builds, and "more than a frame
goes in parts" passes all the same. The app's own line is right by reading; the test does not hold it. Later: an assert that what was left out of a
long hello comes after the first answer, not only in the end. Two other lines with the same trouble, and one that did not build for another reason, are caught.

## The length of what is sent

Records go over the link without filling up, as the released design has it and says (SPEC, known limits, no. 10): an onlooker sees lengths, never what is in them.
With login-first (4446) a new login's length stands alone. Later, if the owner wants it: every delta filled up to steps of 256 bytes, once it is
shown that released versions pass a filler over; on one piece alone it would hide little.

## A long answer that goes twice

When two devices dial each other at the same moment there are two links for a while, and with some thousand changes to bring the long answer sometimes goes over more than once: in 5 of 35 openings
with 3,000 behind (two apps, 100 ms, tailcat's relay). It costs bytes and no data, and the whole took no longer. The cause is not looked for yet.
- Wear OS: the watch answers only while its app is in front, and after a doze the clock is in front (seen on a Galaxy Watch9), as in the released app. To weigh: a notice on the watch when the phone asks, which opens the app. New to both apps; the watch session and the security session.

## A device whose vault files are gone, and that has its identity still

On an iPhone, and on a Mac, the vault's file and what opens it lie in two folders. With the second gone the app says that the vault is incomplete, and restores a backup into a second place.

- To add that device again from another one is not offered. Tried with devices in one process, the same identity and an empty place: in a vault on three devices the other two take it in and all three open. In a
  vault on two the one that is left refuses it, as the released design has it: a device of its list is not a new one.
- **A question for the core and for a cryptographer:** may a device whose vault files are gone, with the same identity, be given a new share in place of its old one, and what happens to the old one?
- A vault in the other place that is incomplete does not count as "another vault here" when the device's keys are looked for. If its quick key is gone as well, one may be made, and should the folder come
  back, the vault is not found by it. It takes both losses; left as it is.

## An iPhone's passcode that is set while the app runs

The quick key asks for the person. Whether iOS refuses to make one on a phone without a passcode was not seen: a simulator has no Secure Enclave. The app makes it later in the same run if it was refused
(27.5); a real iPhone without a passcode has to show both.

## A removed watch is told

A watch that was removed on a device opens nothing any more, as in the released app, and keeps its share until somebody presses Stop on it; the phone says so at the removal. The protocol has no word for it. A way, looked at and put off (1 January 2027):

- The roster keeps removed watches with their pins (`gone`). The phone also offers its session to those that were not told yet, asks such a watch nothing and gives it no pieces.
- It says only `cosign_removed {vault_key}`, waits 5 s for `bye`, and keeps "told" beside the roster. At most three tries: an app that does not know the word passes it over.
- The watch takes it only in front, and only from a device in that share's own list of owners. It deletes the copy of the pins, then the share, answers `bye`, and says "Removed on <phone>".
- What it could do wrong: a device of the vault makes the watch forget its share, which a removal does to it anyway. Nothing is given out.
- About half a day for both sides, with tests. A new message, so the security session reads it first.

- **harness-quick, two broken copies unnoticed** (`slot_key`, `ecdh_not_cleared`): the wipes are in the code and nothing is found left; the test no longer sees each wipe by itself since 0.0.27, probably as the dead stack is written over anyway. 1 to 2 hours (verification session, 2 January).

- **Android, the app switcher opened straight from the app shows the live page, a revealed password with it** (test builds, where screenshots are allowed; by way of the home screen the card is empty). Hide what is revealed when the window loses focus; screenshots stay allowed. 27.10.

- **iPhone's scanner** (27.10): `CameraView`'s `.Failed` is ignored in `camera_came`: a black page without a word; say it and give Try again. And the preview layer is made on the main thread for a session that runs already: seen to stand still in a simulator with a stand-in camera; make it off the main thread or before the start.

- **Before an Android package goes to other people:** installing over the earlier app has been run on emulators of Android 14 and 16 alone. Android 12, 13 and 15: run it there, or keep them out by the package's own limit (`minSdkVersion`, 31 today). To be settled by the release session with secure when a version for others is chosen.
