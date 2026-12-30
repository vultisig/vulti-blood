# Secrets, second look: what main got after c513f7a1, and the phones' toolkit

Branch `vulti-wip/review-secure`, on main b2dcff01. Linux only: no Mac, no phone, no PC with Windows. Test vaults only.

## Read

- In full: the changes of `linux/`, `windows/ui_shell`, `android/` (Blood and Java), `ios/ui_shell` (`entry.blood`, `main.m`, `workspace.sh`), `blood/net`;
  of `blood/ui_app`: `state`, `work`, `groups`, `core/patient`, and the screens for pictures, files, scans, notes, browsers, ways in, fields.
- By search alone (secrets, copies, logs, disk): the lists, menus, folders, help and look of `blood/ui_app/screens`.
- Not read: `mac/`, `web-demo/`, and tests.

**Nothing new that shows, keeps or logs a secret was found in those changes.** What was found is older, and below.

## Found and mended

| | Where | State |
|---|---|---|
| The network's identity lay in an open file | Linux, Windows, Android | in each platform's own store: `production/doors.md`, last section |
| A revealed password stayed as text, and as the picture of its line, in the text cache after it was hidden | Android toolkit | vultisig/blood `vulti/phone-forget-0.0.25` |
| At a lock the words of earlier frames stayed in the host's text caches: the app asks for them to go, and the phones' hosts did nothing | Android and iOS toolkit | the same branch; the iOS half is not compiled |

## Looked at in the Android toolkit, and as it should be

- What is typed and pasted: the array that Java made is overwritten once Blood has it (`view_event`), so is a copy to the clipboard, and the text that
  is put together with the icons (`vk_prepare_text`).
- The clipboard: marked as sensitive, cleared after its time and at a lock, only while it is still ours. Android gives an app in the background no look at it.
- A secret field: a password keyboard with no learning; a composition is dropped (`Scene`, not the keyboard); a reader gets no text of it.
- `FLAG_SECURE` on the app's windows, but not in a build that can be debugged.

## Open, small

- A Java `String` cannot be overwritten: what the keyboard sends, and what is drawn or measured, stays until the collector has run. So does the last line that was drawn,
  in one scratch bitmap.
- Two fields of the same kind, one after the other: the keyboard is not started anew between them, so a word that it still composes could land in the second one.
- `deleteSurroundingText` presses Delete as often as the keyboard asks, without a limit.
