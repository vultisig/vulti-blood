# Blood iOS: phone and watch paired in the simulator (watch entry A5): begun, stopped at the device's own question

2026-12-27. The pair of `watch-2.md`: "BloodIOS-pair-phone" (iPhone, the released source at `3f6bfc16` under
`org.vulti.blood`, RUST core) with "BloodIOS-watch" (`org.vulti.blood.watch`, BLOOD core, the small wrapper). Driven by
me through the simulator tool, headless; a helper's own attempt was refused access to the simulator and did nothing.

| Step | Result |
|---|---|
| Both booted, pair "active, connected", both apps launched | done |
| iPhone: "How Vulti works" closed, Add vault, "This device, a watch and a QR code" chosen | done |
| iPhone: a made-up name typed twice, Create vault | done: "Creating vault" shown |
| iPhone: the vault made | **NOT done**: iOS puts up its own sheet, "Enter iPhone Passcode for Vulti Blood: Add vault" |
| Watch added, lock, unlock by the watch, a one-time code, stop on the watch; three timings | not reached |

Why it stops: the released app asks the device to confirm its owner before it makes a vault. This simulator has no
Face ID enrolled, so iOS falls back to its passcode sheet. I do not type into a system passcode sheet, and I closed
it (twice: the second try after asking the simulator to count Face ID as enrolled by `notifyutil`, which this iOS
did not take: it read back 0). Enrolling Face ID is a menu of the Simulator app, which I do not open on this Mac
while the other agent measures.

The relay map: the iPhone app was launched, so it may have read `https://tailcat.dev/derpmap.json`, which decision
25 allows for test keys. No vault existed and nothing was joined.

What goes on from here, either of:
1. The app's own way for pictures: its `scripts/shots/patch.py` makes a throwaway copy with software keys and no
   owner check. A paired build from such a copy (Rust phone, Blood watch) needs no sheet. Mine to build next.
2. Someone at the Mac enrols Face ID for "BloodIOS-pair-phone" in the Simulator app when the screen is free.

State left: both simulators shut down, not deleted; both apps installed; no vault. No picture is kept: the only
ones taken show the lock screen and the system's sheet.
