# What Android and Wear OS open and tell

The local Android agent's list, for the buttons of `ux.md`. Marks: [E] opened on a phone emulator, Android 16, from the shell, not from our app; [P] an activity answers on a phone with Android 17, [G] on a Samsung watch, both asked and not opened; [C] read in our code; [D] known, not tried. The Mac it was made on has no Wear OS image, so nothing of a watch's pages was seen. iOS and watchOS are at the end.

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

# What iOS and watchOS open and tell

The local iOS agent's list. Marks: [SDK] read in Apple's headers; [T] tried in the simulator; [K] known, not checked.

| Case, on the iPhone | Opens |
|---|---|
| Vulti's settings | `openSettingsURLString`, straight [SDK]; its rows appear once each was asked for [K] |
| Vulti's notifications | `openNotificationSettingsURLString`, iOS 15.4 on, straight [SDK] |
| Passwords and AutoFill | `openCredentialProviderAppSettings` [SDK], in use |
| Bluetooth off | no public address; a `CBCentralManager` with the power alert's option shows the system's own alert [SDK], with a Settings button [K]; a real phone only |
| The watch app missing or old, no watch paired, notifications refused on the watch | `itms-watchs://` opens the Watch app at My Watch [T], not at Vulti's row; it stands in no Apple document, and is used as the released app uses it |

**On the Apple Watch no button can open a setting** [SDK]: what was refused once is mended on the phone, so the button stands there. A question never asked yet comes by a button [T]. A complication can't be added by an app: one page that shows how.

**The phone knows:** paired, watch app installed, complication on a face and its transfers left today, reachable; Bluetooth's state and permission [SDK]. "Nearby" refused shows only as an error, the local network refused only as a failed connection. **The watch knows:** phone app installed, reachable, whether the phone was not unlocked since its restart [SDK]. "Reachable" is no sign that the phone's app is open [T]. **In no header:** worn, do not disturb, bedtime. Locked is only inferred. So "not worn", "locked" and "far" have one line, and the picture key below.
