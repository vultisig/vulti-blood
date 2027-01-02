# The closed watch app shows its iPhone's ask

In both watch apps that are built: `watch/drop-in.sh` and `scripts/test-now/iphone-release.sh` put `watch/notice` into the released app's sources (`put.py`).

1. Unlock, or a locked Get with a code, is pressed on the iPhone and the watch app is not in front. Once its person is checked, `WatchSeam.m` sends one
   transfer, as for the watch's face: a random number, "unlock" or "code", and the time. It is not sealed and has no name in it.
2. The watch app wakes and gives its notice at once, before any link and any look at the shares. One press has one number and one notice.
3. The tap, or its one button ("Unlock", "Send code"), opens the app, which answers that one thing for that one number, once, for 30 s. Everything else is refused before the share
   is read: another ask, pieces, a key change, joining. Opened by hand it answers all, as 26.9 does.
4. The press itself says "here" to the phone, before the app is in front. An offer that comes too early is kept for 8 s and answered in front.

**Limits:** the notice stands as long as the phone asks, two minutes for an unlock and 40 s for a code; an ask that was 30 s on its way shows nothing. Three notices in ten
minutes that nobody answers: none for five minutes, after the next three none for an hour; a given answer, an opening by hand or a day sets that back. One that the phone
takes back within its time does not count, but each third such one does. iOS gives some fifty immediate transfers a day, and only with our complication on the watch's face.
Otherwise it is an ordinary transfer: how late that comes on a real pair is not known. Notices have to be allowed once on the watch; its page says "Notifications are off" if they are not.

**How long from the press to open.** On the pair of simulators it was 16 s with 27.18 (the coordinating session's rounds; a message 0.6 to 1.4 s, its receipt 2 s). What took it, and what is mended:
each side waited for the receipt of one message before the next; the watch said "here" up to three times, and the second one brought a second offer and with it a second
session; an offer that went with a break of the link held the next one back for 8 s. Seven messages one after the other are left: here, offer, answer, finish with the question, the two of the
nearby check, the piece. By the test's slow link (0.9 s a message, without the nearby check's two) an unlock is open within 7 s of the press, also one pressed 105 s after the
phone's. **Not measured on the pair since.**

**Checked on Linux** (`checks/watch/notice`): the notice 146 and the model 32 checks, 63 of 63 broken copies caught; the real model, notice, link and engine together over Blood's core
with a phone on the Rust core: 48 checks, 7 of 7 broken copies caught. The iPhone's side: 86 of 86 watch tests; its Blood compiles for ios-arm64 up to Apple's `libtool`.
**Not checked:** a compile by Xcode of either half, and any real watch.

**Not built:** a session, a token exchange or ranging before the tap. To open a session the engine reads the share, so that needs a change of its own.
