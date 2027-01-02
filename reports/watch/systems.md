# What Android and Wear OS open and tell

The local Android agent's list, for the buttons of `ux.md`. Marks: [E] opened on a phone emulator, Android 16, from the shell, not from our app; [P] an activity answers on a phone with Android 17, [G] on a Samsung watch, both asked and not opened; [C] read in our code; [D] known, not tried. The Mac it was made on has no Wear OS image, so nothing of a watch's pages was seen. iOS and watchOS: to come.

## Phone: what the button opens

| Case | Opens |
|---|---|
| Bluetooth off | `ACTION_REQUEST_ENABLE`, straight, the system asks [E][P]; needs `BLUETOOTH_CONNECT` first; no way without that question [D] |
| Nearby | `requestPermissions(BLUETOOTH_CONNECT, BLUETOOTH_ADVERTISE)` [C]; refused for good: `APPLICATION_DETAILS_SETTINGS`, Vulti's page, one press from the permissions [E][P] |
| Pair a watch | `ACTION_BLUETOOTH_SETTINGS`, one press before "Pair new device" [E][P]; not `BLUETOOTH_PAIRING_SETTINGS`, which wants `BLUETOOTH_SCAN` [E]; a Samsung watch is set up in Samsung's app [D] |
| Install, Update | `market://details?id=`: the phone's store [P]; the page on the watch needs `RemoteActivityHelper` (Google Play services) [D]; has nothing for the watch until the watch app is in the same listing as the phone's |
| No fingerprint, no screen lock | `ACTION_BIOMETRIC_ENROLL`, `ACTION_SET_NEW_PASSWORD`, straight [E][P] |

## Watch: what the button opens

| Case | Opens |
|---|---|
| Notifications | `requestPermissions`; refused for good: `ACTION_APP_NOTIFICATION_SETTINGS` with `EXTRA_APP_PACKAGE` [G] |
| Nearby | `requestPermissions`; refused for good: `APPLICATION_DETAILS_SETTINGS` [G]; whether our page or the top isn't known |
| Bluetooth, screen lock | `REQUEST_ENABLE`, `SET_NEW_PASSWORD` [G] |
| Complication | no call that adds one is known [D]: one picture of how |

## What the system tells the phone

- Bluetooth off, permission missing, no watch paired: yes [C]. "Paired" goes by the Bluetooth class, and "uncategorized" counts as a watch, so "No watch paired" is sure only when nothing of the kind is there [C].
- Refused for good: inferred only: refused now, rationale false, asked before [C][D].
- Vulti on the watch, its version, worn, locked, flat, in reach: no; only our watch app's answer says it.
- "Put your watch on" and "Unlock your watch": the watch answers "locked" for both and for "app not in front" [C]; a finer reason is being made.

## What the system tells the watch

- Worn: `TYPE_LOW_LATENCY_OFFBODY_DETECT` [G]; locked: `isDeviceLocked`. Worn without a break: a closed app can't know it from the sensor; a key with `setUserAuthenticationValidWhileOnBody` should die when the watch comes off [D].
- Do not disturb: `getCurrentInterruptionFilter`, no permission [D]. Bedtime or sleep: no public call known [D]. The arm: the accelerometer, no permission at normal rates [D].
- Face or finger, not PIN, on the phone: `getAuthenticationType` [D].
