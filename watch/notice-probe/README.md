# The notice probe: can an iPhone in use reach a watch whose app is closed?

For decision 114: the watch shows the phone's ask by itself, and a tap on it is the yes. 26.9's watch app cannot: WatchConnectivity's messages reach it only while it is in front. Which of Apple's roads works **while the iPhone is unlocked and in a
person's hand** is documented for none of them, so this asks a real pair once. An app of its own, "Vulti Notice", `org.vulti.blood.notice`: no vault, no key, nothing of Vulti in it, and it touches no other app.

| Button | Road | Documented by Apple | Seen in the simulators (watchOS 27.2, iPhone unlocked with the app in front, watch app closed) |
|---|---|---|---|
| 1 | a Live Activity that the iPhone's app starts itself, then an update with an alert; the tap opens the watch app by one line in its Info.plist | iOS 18, watchOS 11.1; an alert opens the Smart Stack if no app is in use on the watch; updates are budgeted | the card after 26 to 50 s, no alert; **the tap opens the watch app, 3 of 3**, with the type named. The empty list gave "Open on iPhone" |
| 2 | an ordinary `transferUserInfo`; the watch app is woken and gives a notice of its own | sent in the background; no promise of when, and no number a day | perhaps what was seen for 3: iOS said "on the face: no" |
| 3 | `transferCurrentComplicationUserInfo`, the same notice | at once, 50 a day, with the app's complication on the face in use; past that as 2 | **the closed app woke after 0.8 s**, its notice came 15 s after the press, the tap on it opened the app. 2.4 s where the complication was tapped at once |

What none of this shows is a real watch: whether 2 and 3 are held back, whether 1 alerts while the iPhone is in use, and the delays. The id ends in `.watch` as Vulti's does.
The 15 s: the first probe gave its background task back too late, which may be the cause; it goes back at once now, and the list says for how long the app was awake.

Sources: [the key](https://developer.apple.com/documentation/bundleresources/information-property-list/wksupportsliveactivitylaunchattributetypes), [launching from a Live Activity](https://developer.apple.com/documentation/activitykit/launching-your-app-from-a-live-activity), [the forum on the empty list](https://developer.apple.com/forums/thread/761052), [the count of 50](https://developer.apple.com/documentation/watchconnectivity/wcsession/remainingcomplicationuserinfotransfers).

## On the Mac

1. **This version has not been compiled.** `sh watch/notice-probe/build.sh sim $HOME/notice-sim`; then in the pair, watch app closed, each once: 2, and 3 with the complication on the face. Does the list say "ordinary" or "a complication's", and how many seconds after the press does the notice come now?
2. Before the owner is asked: does `xcrun devicectl list devices` show the watch, with Developer Mode on? Without it nothing of ours can be put on it.
3. `REGISTER=yes sh watch/notice-probe/build.sh device $HOME/notice` **on the owner's yes**: four new ids on the test team, `org.vulti.blood.notice`, `org.vulti.blood.notice.live`, `org.vulti.blood.notice.watch`, `org.vulti.blood.notice.watch.face`, and both devices.
4. Install, on the same yes: `xcrun devicectl device install app --device <the iPhone> <the app>`; if the watch does not get its part by itself, "Install" beside Vulti Notice in the iPhone's Watch app. watchOS 11 or later.

## For the owner, three minutes

1. On the watch open **Vulti Notice**, tap **Allow**, then press the crown, so that you see the watch's face.
2. On the iPhone open **Vulti Notice** and keep it open. Press **1** and look at the watch. If something comes, tap it; then press the crown again. If nothing has come after a minute, go on.
3. The same with **2**.
4. Put **Vulti Notice** on the watch's face: hold the face, Edit, swipe to the complications, pick it. (Not in the list? Then leave this out.) Then the same with **3**.
5. On the iPhone tap **Send the list** and give it to the agent. Say in a word for each number whether the watch tapped your wrist.

The list has all times. Afterwards the app goes from both, and its ids may go.

## What the answer decides

- **2 comes at once:** the best: no complication, no number a day. 26.9's watch app needs a little Swift (the waking, the notice), our iPhone app one call.
- **Only 3 does:** the same, and a complication's extension, an id more; the person puts it on the face; after 50 a day "Open Vulti on your watch".
- **Only 1 does:** 26.9's watch app needs its one line in the Info.plist and no Swift; our iPhone app a small extension, an id more.
- **None:** background Bluetooth is left, five wakes until the app is next used, and with an iPhone as the other side documented nowhere.

In each, our iPhone app has to hold the ask open for as long as the list shows, and not for three seconds.

The ask carries no login's name on either road: a Live Activity is to be read on a locked screen, and a transfer is not sealed by us.
