# The closed watch app shows its iPhone's ask

In both watch apps that are built: `watch/drop-in.sh` and `scripts/test-now/iphone-release.sh` put `watch/notice` into the released app's sources (`put.py`).

1. Unlock, or a locked Get with a code, is pressed on the iPhone and the watch app is not in front. `WatchSeam.m` sends one transfer, as for the watch's
   face: a random number, "unlock" or "code", and the time. It is not sealed, has no name in it, and goes out before the vault's name is looked up.
2. The watch app wakes and gives its notice at once, with no trigger, before any link and any look at the shares.
3. The tap, or its one button ("Unlock", "Send code"), opens the app, which answers that one thing, once, for 30 s. Everything else is refused before the share is read: another ask, pieces, a key
   change, joining. Opened by hand it answers all, as 26.9 does.

**Limits:** 40 s from the press; an ask older than 30 s shows nothing; three notices in five minutes, then none until the app is opened by hand; iOS gives some
fifty immediate transfers a day, and only with our complication on the watch's face. Otherwise it is an ordinary transfer: how late that comes on a real
pair is not known. Notices have to be allowed once on the watch; its page says "Notifications are off" if they are not.

**Measured in simulators (the probe):** awake 0.8 s after the press, the notice 15 to 16 s after it. The app is done after 0.2 s; the rest is the system's own
step before it alerts, which ran into its time limit of 13.7 s there.

**Checked on Linux** (`checks/watch/notice`): the notice 86 and the model 27 checks, 36 of 36 broken copies caught; the real model, notice, link and engine
together over Blood's core with a phone on the Rust core: 18 checks, 5 of 5 broken copies caught, among them no share read and no radio before the tap. The
iPhone's side: 38 of 38 watch tests; its Blood compiles for ios-arm64 up to Apple's `libtool`.
**Not checked:** a compile by Xcode of either half, and any real watch.

**Not built:** a session, a token exchange or ranging before the tap. To open a session the engine reads the share, so that needs a change of its own.
