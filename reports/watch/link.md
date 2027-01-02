# The iPhone's link with its watch: two faults seen in real use of 27.9 (for 27.10)

**The code page instead of the watch.** 26.9 asks the watch only when `isReachable` says yes at the press, and else shows the code. Ours could wait
2.5 s (`LINKING`, from 26.9 for Android), but `WatchSeam.m` never said that the watch may still come. Now it says so for 4 s after the app comes to the
front or the link drops, and only with our watch app installed. Later than that the code comes at once, as before. The cost: with the watch app closed, an
unlock in those first 4 s shows the code up to 2.5 s later. That this was the cause in the case seen is likely, not shown: there is no log of it.

**A stream, a hello, closed, again and again.** An offer was good for 8 s from when the phone made it, though it may wait behind other messages, and one
message without an answer holds the link for 10 s. So each answer came too late, was refused, and the refusal and the next offer filled the link again.
Offers that were over were sent all the same. Now (`blood/watch_phone/wrist.blood`, Android's too):
- the 8 s begin when the system says that the watch has the offer, or that it does not know;
- a stream that the watch opens gives its hello up to 8 s more, 16 s in all at most;
- an offer that is over, and not sent yet, is not sent; one said again waits once.

An offer may so be good for longer than 26.9's 8 s. It is still used once and only by a pinned co-signer. Nothing of its format changes.

**Checked on Linux:** the 32 watch tests of the app; the late answer failed before the change and passes after it; 26 of 26 broken copies caught, 6 of them
new; `WatchSeam.m` read against stand-ins for Apple's headers, for device and simulator. `ios/ui_shell/check/watch.sh` did not build any more and does again.
**Not checked:** the seam's 4 s in a run, 26.9's Swift engine against this change (`checks/watch/phone`), a simulator, a real pair.

**With the watch's notice (`vulti-wip/watch-call-ios`):** there the code shows at once and the watch is asked when it comes, so the 2.5 s are not waited.
