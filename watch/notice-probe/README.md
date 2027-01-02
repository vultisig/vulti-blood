# The notice probe: can an iPhone in use reach a watch whose app is closed?

For decision 114: the watch shows the phone's ask by itself, and a tap on it is the yes. 26.9's watch app cannot: WatchConnectivity's messages reach it only while it is in front. Which of Apple's roads works **while the iPhone is unlocked and in a
person's hand** is documented for none of them, so this asks a real pair once. An app of its own, "Vulti Notice", `org.vulti.blood.notice`: no vault, no key, nothing of Vulti in it, and it touches no other app.

| | Road | Documented by Apple | Not documented |
|---|---|---|---|
| A | a Live Activity that the iPhone's app starts itself, then an update with an alert; the tap opens the watch app by one line in its Info.plist | it shows on the watch (iOS 18, watchOS 11); an alert opens it there if the watch is at its face | whether that holds while the iPhone is in use; the delay |
| B | `transferCurrentComplicationUserInfo`; the watch app is woken and gives a notice of its own | 50 a day, with the app's complication on the face in use | developers disagree whether it wakes the app where the complication is WidgetKit's |

**State, 2 January 2027.** It compiles on the Mac without an error. Simulated watch, watchOS 27.2, with the empty list: A shows, 27 to 32 s after the press as a card in the open Smart Stack, at the face as a small icon after 46 s; the alert opened nothing by itself; **a tap on the card gave
"Open on iPhone" and not the watch app.** No device yet.

## What is known of the tap (read 2 January)

- Apple, [the key](https://developer.apple.com/documentation/bundleresources/information-property-list/wksupportsliveactivitylaunchattributetypes) `WKSupportsLiveActivityLaunchAttributeTypes`: the watch app's Info.plist, from watchOS 11.1; an empty list means all activities, else one entry for each
  type. Without a match a tap gives the page with "open the app on iPhone". How a type is to be written, with its module or not, is not said.
- [Apple's forum](https://developer.apple.com/forums/thread/761052): the empty list gives "Open on iPhone" for others too; Apple's engineer, August 2024: "This might be a bug." With the type's bare name that page went away, and the app still did not open: the system looked for an app of the
  **iPhone app's** id and found none. One writes in March 2026 that it works with the name given, and not with the empty list. No answer of Apple's.
- So two things are to be tried: the name (`TYPES=Ask`), and whether the watch app's id has to end in `.watchkitapp` as in Xcode's template (`WATCH_ID`). **Vulti's ends in `.watch` and cannot change:** the watch's share lies under that id. If only the other one works, road A is closed.
- Apple, [the alert](https://developer.apple.com/documentation/activitykit/launching-your-app-from-a-live-activity): with no app in use on the watch it is shown and the Smart Stack opens; with one in use an alert alone. Updates are budgeted, alerts go first. No delay is said, and nothing of an iPhone in use.

## On the Mac

1. In the pair of simulators. The app of before is deleted from both each time; stop at the first that opens the watch app. Each build ends by printing the list and the watch app's id out of the built app.
   - (a) `TYPES=Ask sh watch/notice-probe/build.sh sim $HOME/notice-1`: press A, tap the card. Does Vulti Notice open on the watch? The iPhone's list then says "the watch app is there, N s after the press": write N.
   - (b) Only if not: `TYPES=NoticeLive.Ask,VultiNotice.Ask sh watch/notice-probe/build.sh sim $HOME/notice-2`, the same.
   - (c) Only if neither: `TYPES=Ask WATCH_ID=watchkitapp sh watch/notice-probe/build.sh sim $HOME/notice-3`, the same. If this one alone opens it, the road is closed for Vulti; write it all the same.
   - (d) Where nothing opens, the watch's own words: `xcrun simctl spawn <the watch> log show --last 2m --predicate 'eventMessage CONTAINS "vulti.blood.notice"'`, the lines about opening alone.
   - (e) The complication, with any of them: "Vulti Notice" on the face, press B on the iPhone and tap the complication at once. Does the app open, and what is N? That B wakes a closed app cannot be seen here: a simulated watch takes no transfers.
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
