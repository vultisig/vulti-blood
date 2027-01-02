# The Apple Watch shows its phone's ask while its app is closed: the watch's half

2 January 2027, the watch session, for decision 114. **In no build.** It waits for the one try on a real pair (`watch/notice-probe` on `vulti-wip/watch-notice-probe`): if a transfer wakes a closed watch app there, this is the Swift that 26.9's watch code needs.
No cryptographer has reviewed the core. Nothing here was compiled by Xcode or ran on a watch.

- `watch/notice/put.py CHECKOUT` puts it into a checkout of v26.9, after `watch/project.py`, in either of its forms (26.9's own core, or Blood's). Same id, same key service, same share. No new file, permission text or entitlement.
- **Words**, as on Wear OS (105): "<phone> is asking to unlock Vulti" or "… is asking for a code", and under it "Tap to approve", in the 11 languages. The ten translations are mine; no native speaker has read them.
- **The phone's message is not sealed**, so it has a random number, "unlock" or "code" and the time, and nothing else. It allows nothing. Only the iPhone's app of the same team can send it.
- **Before the tap** no share is read, no session opened, no radio used. For that, three places of `WatchModel.swift` look at the shares only when the app is in front or has just left it; until now a change of the link looked too.
- **The tap opens the app, and no more.** Then it answers as today, with the nearby check. So what the tap allows is, as today, whatever the phone asks while the app is in front; the phone asks one thing at a time. A watch that answers one ask alone, as Wear's does, needs a change in the
  engine (`CosignerServe`): not in this.
- One notice at a time; none for an ask older than 30 s, none in front, none on a watch that helps nobody. "over" from the phone takes it away. If the phone cannot say so, it stays until the app is opened; the tap then finds nobody asking.
- **Once by hand:** the person opens the app on the watch after the update, and allows notices. Before that there is none.

`checks/watch/notice/run.sh VULTI broken`, on Linux, the real files over stand-ins for Apple's parts: 53 checks, 0 wrong; 11 of 11 broken copies caught; put into both forms, and the word lists of the watch find the texts in every language.

## What is still to be made, once the road is known

1. **Our iPhone app.** The state is there already, for Android (`call_watch`, `wait_later` in `d_watch.blood`: the watch is called for 20 s while the code shows beside it). iOS needs it let in, 30 s in place of 20, one thing more in `WatchDo`, and one call in `WatchSeam.m`, with "over" at the end.
2. Only if a complication's transfer alone wakes the watch: a complication, an extension and an id more.
3. The 15 s that the simulated watch took to show its notice are the system's there; a real watch says what they are. If they stay, 30 s are too short.
