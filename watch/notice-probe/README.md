# The notice probe: can an iPhone in use reach a watch whose app is closed?

For decision 114: the watch shows the phone's ask by itself, and a tap on it is the yes. 26.9's watch app cannot: WatchConnectivity's messages reach it only while it is in front. Which of Apple's roads works **while the iPhone is unlocked and in a
person's hand** is documented for none of them, so this asks a real pair once. An app of its own, "Vulti Notice", `org.vulti.blood.notice`: no vault, no key, nothing of Vulti in it, and it touches no other app.

| | Road | Documented by Apple | Not documented |
|---|---|---|---|
| A | a Live Activity that the iPhone's app starts itself, then an update with an alert; the tap opens the watch app by one line in its Info.plist | it shows on the watch (iOS 18, watchOS 11); an alert opens it there if the watch is at its face | whether that holds while the iPhone is in use; the delay |
| B | `transferCurrentComplicationUserInfo`; the watch app is woken and gives a notice of its own | 50 a day, with the app's complication on the face in use | developers disagree whether it wakes the app where the complication is WidgetKit's |

**State: written on 2 January 2027 on Linux. The Swift parses and XcodeGen makes the project; no SDK of Apple's has seen it, and nothing ran.**

## On the Mac

1. `sh watch/notice-probe/build.sh sim $HOME/notice-sim`, then the pair of simulators: does it compile, does A show on the simulated watch? Apple says that a simulated watch takes no transfers, so B is not to be judged there.
2. `REGISTER=yes sh watch/notice-probe/build.sh device $HOME/notice` **on the owner's yes**: four new ids on the test team (`org.vulti.blood.notice`, `.live`, `.watch`, `.watch.face`), and the watch among the team's devices.
3. Install, on the same yes: `xcrun devicectl device install app --device <the iPhone> <the app>`; the watch gets its part through the iPhone's Watch app.

## With the pair in hand, five minutes

The iPhone is unlocked and in use the whole time, the watch is on the wrist, unlocked and at its face, and Vulti Notice is **closed on the watch**.

0. Open Vulti Notice once on the watch, allow notices, press the crown. Open it on the iPhone.
1. **A.** Does the watch tap the wrist and show "asks to unlock"? The seconds on it are the delay. Tap it: does Vulti Notice open on the watch?
2. A again with the iPhone on another app's screen, pressed and then left at once.
3. Put the complication "Vulti Notice" on the face. **B.** Does a notice come, and after how long? Tap it.
4. Wait ten minutes with the wrist down, then A and B once more.
5. A picture of the iPhone's list: it has what the watch saw, with times.

Then the app is deleted from both, and its ids may go.

## What the answer decides

- **A works:** 26.9's watch app needs its one line in the Info.plist and no Swift. Our iPhone app gets a small extension (an id and a profile more, in the released app's place too) and waits for the watch longer than three seconds.
- **Only B works:** the watch app needs a complication's extension and the code that wakes and notifies; the person has to put it on the face; 50 a day; then "Open Vulti on your watch".
- **Neither:** background Bluetooth is left, five wakes until the app is next used, and with an iPhone as the other side documented nowhere.

The ask carries no login's name on either road: a Live Activity is to be read on a locked screen, and a transfer is not sealed by us.
