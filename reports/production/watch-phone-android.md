# The watch added from the Blood app on Android

1 January 2027, branch `vulti-wip/android-watch`. The phone's side of a watch as a co-signer, as the app 26.9 has it on Android (`BluetoothLink.kt`, `DeviceRadio.kt`, `WatchPort.kt`), on the engine and the screens that the iPhone's app has. New here are `Wrist.java`, `watch_out.blood` and the waits that are Android's alone.

## Seen, on two Google emulators (Android 13, paired over the emulated Bluetooth)

The phone: the Blood app built for `android-x64`. The watch: 26.9's own Wear app in an emulator build, first on the Rust core, then on the Blood core. One run of each line unless it says more.

| | Rust core on the watch | Blood core on the watch |
|---|---|---|
| Android's "Nearby devices" question, only when the watch's turn comes | yes | not asked again |
| Added: "added" on the phone, "Ready" on the watch | yes | yes, a second time in the same vault |
| Locked: "Unlock with your watch"; unlocked "(Bluetooth)", after the nearby check over the phone's own token | 2 of 2 | 1 of 1 |
| A one-time code of the locked vault, completed by the watch: two codes, both the same as an independent calculation | yes | not run |
| The watch app closed: after 2.5 s "Your watch didn't answer", with the code to scan | yes | not run |
| Devices: the watch, "Helped 2 minutes ago"; Remove asks for the code, then for new keys | as far as the new key's picture | not run |
| Stop on the watch: gone from the phone's list, and its kept address too | yes | not run |

**Not the same as on a phone:** the emulator translates the watch's code, and its hello took about 41 s. In the emulator's copy alone the engine waits longer (`OFFER_WAIT`, `WAIT`, `HELLO_WAIT`, `STEP_WAIT`, `SAVED_WAIT`), and a code comes in by a link, for there is no camera. So no time above says anything about a real pair.

**Not seen:** a real phone with this build; Remove on the phone to its end (Android's photo picker is not on a watch's system image; the unit tests have it); a watch too far away; the call to a closed watch app with an app that hears it, and its answer after a tap.

## By tests

- `blood/ui_app`, the watch's: 28 of 28. New: Android's words and why no watch can be reached; an unlock that waits for a link; the call (once for an ask, 20 s at most, ended by the link, Cancel and leaving); an ask that is held for a tap, and a no; a vault of two devices, where whoever answers first opens it; a watch that leaves a locked vault; the decoy beside the vault on each of these ways: the same screens, asks and moments, and a decoy made to differ is seen.
- `android/ui_shell/tests/wrist.sh`: 89 checks of the Java link, 0 wrong; 29 faults put in on purpose, all seen. Among them: the app closed with Back and opened again in one process, and a new one that begins before the old one ends.
- The other Android tests that read the changed files pass on the merged head.

## Three faults that the runs found, mended with a test each

- Closed with Back and opened again, the app never looked for the watch until its process was gone (found by the watch session at the emulators, 3 of 3): the link outlives the app and took the new one for the old one, which had been told how things stand. Now it belongs to one app at a time. The other statics of the Java side were read for the same: none holds back what a new app has to hear. By the tests; not yet run again on an emulator.
- The adding ended at once with "Allow Nearby devices…", before anybody was asked: it went by how things stood before.
- A watch that left while the vault was locked: the locked page went on saying "Unlock with your watch" (in the shared code; the iPhone's loop can call the same function, `cosigners_changed`).

## The call to a closed watch app (queue 11 to 18)

An advertisement with one fixed service and nothing else, begun as somebody asks to unlock or for a code and before it is known which vault that opens; only for a home whose vault has a watch. Meanwhile the phone tries to connect every 0.25 s. What comes without the watch is on the screen after 2.5 s as before. **What is on the air tells whoever listens nearby that somebody here uses this app and is asking now;** nothing of who, or of what. For 20 s at most. The owner can say no to it: then a closed watch app has to be opened by hand, as today.

A watch that says "held" has 30 s from the ask, however often it says so, and what opens the vault without it stands beside the ask: whoever answers first opens it, and the other one's ask is ended; "declined" is a no; Cancel closes its session.

AutoFill's sheet over another app does not ask the watch for a code yet.

A watch helps every device of its vault. A phone that joined later is asked for "Nearby devices" once, after it is open, if the vault has a watch; it reaches the watch only if Android has the two paired. That question was not seen on an emulator yet, neither in the vault nor in its decoy, where it has to come just the same.
