# Two devices unlocked at the same moment (queue 201)

2 January 2027, a Mac, two simulators (iPhone 17, iOS 27.2). One made-up vault of two: made by 26.9, joined by 27.4 (`d739f3969`), both as iPhone builds under the scratch names of the upgrade test. Scripted taps, simulated Face ID.

**20 of 20 good.** A round: both locked; one shows the code, the other reads it as a picture, so both open together. The one that shows the code changes each round. Seconds from the press on the picture to "Linked to" on the screen, looked at about twice a second:

| | rounds | linked, 26.9: middle, slowest | linked, 27.4: middle, slowest | not linked in between | linked at the end |
|---|---|---|---|---|---|
| Bonjour ("local") | 10 | 1.6, 2.5 | 1.35, 2.0 | 0 | 10 of 10, both |
| no Bonjour between them (the relay) | 10 | 4.15, 4.5 | 4.25, 4.4 | 0 | 10 of 10, both |

- Each was watched until 35 s after the picture, then a login saved on each at once. Each came to the other within a second of the first look: 40 of 40. At the end both apps counted 42: the 40 and two saved before. None missing, none twice.
- Through the relay: 26.9 says "relay" first, then "direct"; 27.4 was only seen to say "direct".
- Without Bonjour: a 27.4 of its own whose Bonjour name differs; 26.9 is the same app in both.

## Not as it will be on a phone

- One scratch line in this 27.4: `VNDetectBarcodesRequest` at revision 1. In a simulator the newer revisions fail ("Could not create inference context", code 9) or find nothing, and the app then says "This picture doesn't open a vault". An iPhone is not concerned, as far as this shows.
- Both on one Mac, so no Wi-Fi between them. 27.5 was not run this way, and no round here is on a Mac app: the three with a person are still open.
- Two first tries ended through faults of the script (Face ID answered too early, the tap driver stopped), before any unlock; not counted.

## Builds made besides (202, 203)

- 27.5 for a test phone, `org.vulti.blood`, from `bcaaa37df`: 5405, 17,021,401 bytes, the test key as before, aligned. Not installed.
- 27.5 for the Mac as "Vulti Upgrade Test", from `397779d49`: 63 files, 56 needles, 0 found, 0 faults. Gold: the app's icon looks as 26.9's, Safari's extension icon is gold. Not started: the bar's tint, AutoFill's panel and a vault's colour are not looked at.
- The iPhone's upgrade build in the simulator is RED, icon and pages, where the Mac's is gold (27.4).
- The Mac app has no `Assets.car` and no `CFBundleIconName` since the gold icon, where 27.2 had both: only the `.icns`. How the Dock draws that is not looked at.
