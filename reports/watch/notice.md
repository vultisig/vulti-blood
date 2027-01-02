# The Apple Watch shows its phone's ask while its app is closed: the watch's half

2 January 2027, the watch session, for decision 114. **In no build.** It waits for the one try on a real pair (`watch/notice-probe` on `vulti-wip/watch-notice-probe`): if a transfer wakes a closed watch app there, this is the Swift that 26.9's watch code needs.
No cryptographer has reviewed the core. Nothing here was compiled by Xcode or ran on a watch.

- `watch/notice/put.py CHECKOUT` puts it into a checkout of v26.9, after `watch/project.py`, in either of its forms (26.9's own core, or Blood's). Same id, same key service, same share. No new file, permission text or entitlement.
- **Words**, as on Wear OS (105): "<phone> is asking to unlock Vulti" or "… is asking for a code", and under it "Tap to approve", in the 11 languages. The ten translations are mine; no native speaker has read them.
- **The phone's message is not sealed**, so it has a random number, "unlock" or "code" and the time, and nothing else. It allows nothing. Only the iPhone's app of the same team can send it.
- **Before the tap** no share is read, no session opened, no radio used. Two guards in `WatchModel.swift`, each where every later caller passes: behind, the engine is given no identity, and without one an offer ends before the store is asked (`offered` in `CosignWatch.swift`); and the
  shares are looked at only in front, and once on leaving. Until now a change of the link looked too. (The second guard and the first are from the secure session's reading.)
- **At most three notices in five minutes**, then none until the app is opened by hand: who has the phone could else ask until somebody taps to be left alone. A tap on a notice is not "by hand".
- **The tap opens the app, and no more.** Then it answers as today, with the nearby check: whatever the phone asks while the app is in front. **Enough for a try with made-up vaults, not for a build that people get** (the secure session): see "Held to the one ask" below.
- One notice at a time; none for an ask older than 30 s, none in front, none on a watch that helps nobody. "over" from the phone takes it away. If the phone cannot say so, it stays until the app is opened; the tap then finds nobody asking.
- **Once by hand:** the person opens the app on the watch after the update, and allows notices. Before that there is none.

`checks/watch/notice/run.sh VULTI broken`, on Linux, the real files over stand-ins for Apple's parts and, for `WatchModel.swift`, for the engine: 77 checks, 0 wrong; 19 of 19 broken copies caught; put into both forms, and the word lists of the watch find the texts in every language.

## Held to the one ask: a plan, not built

As Wear's watch app has it. `CosignConditions` gets one question more, `allows(_ ask: String) -> Bool`, asked beside each of the four `foreground` of `CosignAnswer` (two for an unlock, two for a code), so that a no comes before the piece of the share is made and before the nearby check, with the
same answer, "locked". `WatchModel` has what is allowed:

| How the app came to the front | Allowed |
|---|---|
| by hand | everything, as today |
| by a notice's tap | the notice's one thing ("unlock" or "code"), once, for 30 s from the tap |
| after that answer, or after the 30 s | nothing, and no identity for a new offer, until the app is opened by hand or the next tap |

The store is read at each message before the kind is looked at (`vaults(of:)`), so a refused ask still has the share in memory for a moment, as an ask from behind has today. To keep it out altogether the check has to stand in `CosignerServe.run` before that line: one line more in the engine. Joining (`cosign_enroll`) and
the pieces go on only where everything is allowed.

## What is still to be made, once the road is known

1. **Our iPhone app**: `vulti-wip/watch-call-ios`. It tells the watch once for a press, for 30 s (one number), while the code stands beside it; "over" at the answer, Cancel, Lock, at the end, and when the app is left. Not landed, for the same reason.
2. Only if a complication's transfer alone wakes the watch: a complication, an extension and an id more.
3. The 15 s that the simulated watch took to show its notice are the system's there; a real watch says what they are. If they stay, 30 s are too short.
