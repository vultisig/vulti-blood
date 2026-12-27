# The Blood screens on an Android phone: accessibility and typing

2026-12-27, for `reports/android/ui-plan.md`. **All by reading**: upstream 0.0.25 as our branch `vulti/all-0.0.25` has it (f81cf33e, `pkg/ui/android`), our toolkit (`vulti/ui-a11y` a280c9a6), and the
phone app that ships (vultisig/vulti, `android/vault`). Nothing was built for Android, no TalkBack was heard, and no accessibility reviewer has seen it. Lines marked **?** are what I expect of Android and have not measured.

## Answer

- **Upstream has most of it.** `BloodView` answers TalkBack with a real `AccessibilityNodeProvider` over Blood's own tree: names, values, headings, switches, sliders, pane titles, live texts, named actions, scrolling, touch exploration, and
  the reader's place kept over a sheet and back. 10 of its Blood tests are about the reader. It is more than the app that ships says today.
- **It cannot be used for a password yet.** Its text field is an Android `EditText`: each key makes a new Java `String` of the whole password, which nobody can wipe. Our `secret_field` has no way to an Android keyboard at all.
- **Our toolkit work is not on 0.0.25.** The marks do not clash (upstream's are 1 to 11, ours 64 to 73), but one line must not be lost in the merge, or the app dies the first time a reader meets one of our roles (step 1).
- **Text goes to 200 % on Android**, and only the text. Our screens were walked to 160 %, with everything growing together. The Mac's rows and buttons (26 to 51 high) are also under the 48 dp that a finger needs. The phone needs measures of its own.

## What the toolkit must give, in order

| | What | Now | To do |
|---|---|---|---|
| **1** | **Our roles** (link, check box, tab, menu item, pop-up, progress, secure field: numbers 64 to 73) | `BloodAccessibility.java` looks the role up in a list of 14 classes; 64 is past its end and ends the app. Our fork's `access.blood` sends `sem.role.basic()`; upstream's 0.0.25 rewrote the same lines with `sem.role.raw()` | keep `basic()` in the merge, but let upstream's own radio button and image through; a test that sends every role. Then say them properly: `CheckBox`, `Spinner`, `ProgressBar`; "link" and "tab" as a role description in the node's extras |
| **2** | **A secret typed** | `EditText`, `getText().toString()` at every change, sent to Blood as a `byte[]` that is not wiped | **an `InputConnection` of our own** that holds no text: each commit goes to Blood's store and its bytes are wiped; it answers "" to what stands before or after the cursor. Password type, no suggestions, `IME_FLAG_NO_PERSONALIZED_LEARNING` (upstream sets it nowhere; the shipped app neither). With the secure topic |
| **3** | **A secret field told** | through `basic()` it is a plain edit box: `setPassword` is set only while upstream's own editor stands in it | flag 64 is on the wire already: `setPassword(true)`, no value, no length, no selection; `ACTION_SET_TEXT` allowed (braille keyboards and voice need it). Its text comes as a Java `String` whatever we do |
| **4** | **A secret shown** | the tree has dots for it; Android's side keeps the whole projection as a Java array until the next | tell the label alone at first ("Password, shown") with Copy beside it. **The shipped app lets TalkBack read a revealed password**, so this says less than today: the owner's decision. To read it, its text would be made only when the reader stands on it, and stays in Java's memory after |
| **5** | **Typing heard** | the native editor is hidden from readers, and nothing sends "text changed" or "selection changed" for the field in Blood's tree **?** so typed letters are not echoed | send both for a plain field; for a secret one nothing that counts |
| **6** | **Moving in a text, and editing it** | only "set the whole text" | by character, word and line (`..._AT_MOVEMENT_GRANULARITY`), `SET_SELECTION`, copy, cut, paste, `IME_ENTER`. Our tree has what is needed since the Mac's notes editor |
| **7** | **"Row 5 of 40"** | not sent; our tree has the place and the count of every row | `CollectionInfo` on the list, `CollectionItemInfo` on the row; heading rows marked |
| **8** | **Our actions and hints** | `describe_actions` (show menu, up, down) and help texts stay behind; the app would have to list each action again as a `ReaderAction` | derive them: show menu is the long press with its name, up and down are the slider's scroll actions, the hint is the click's label or the tooltip |
| **9** | **Bring into view** | rows that are cut off or out of sight have no node; the reader scrolls a page at a time | `ACTION_SHOW_ON_SCREEN`, which we have as "reveal" on the Mac |
| **10** | **A field that is wrong** | not sent | `setContentInvalid` and `setError`: the shipped app marks eight places |
| **11** | **Bold text and contrast** in the system's settings | not read (`fontWeightAdjustment`, `UiModeManager.getContrast`) | hand them over beside the text scale. Less motion is handed over already |

The app must do, whatever the toolkit does: call `reader_enabled` and `project_reader`; answer `EV_ACCESS_ACTION` (scroll, set text, long press, named actions) and check that the action is still allowed on the screen that is up now; set
`FLAG_SECURE` on its windows as today.

**Who may listen.** Upstream gives the tree to any accessibility service that is on. Since Android 14 a node can be marked so that only declared accessibility tools get it (`setAccessibilityDataSensitive`). I would mark every node with a
username, a code or a secret. It may shut out an automation tool somebody uses: the owner's decision.

## Switch Access and the keyboard

- Switch Access goes through what can be pressed, held or scrolled. Upstream calls **every node with a name focusable**, plain texts too, and every list row clickable. **?** So it may stop at each text. If so: focusable only for what works, which
  our tree knows (it is what our Tab stops at).
- Everything that needs a gesture needs an action with a name: hold (Share, Move to, Folder actions), swipe, pull to refresh, drag a file. The shipped app names its long presses and has **no custom action at all**; a drag there has no other way.
- Two switches are common: a sheet must be left with Back as well as with its button. `REQ_BACK` while anything can close.
- A real keyboard: arrows, Tab, Return, Escape and a remote's middle button come through. The focus ring is ours to draw (Android's is switched off). Upstream has a test script for Shift+Tab, for an emulator.
- A press that closes a sheet must not press what lies under it while the key is held: mended in our toolkit (a280c9a6), and Android's repeat count comes as the flag it asks for (`BloodView.java` 891).

## Text size

- `EV_TEXT_SCALE` brings the system's curve: how high 0 to 100 sp are now. Since Android 14 large text grows less than small text, so **one factor is wrong**: ask `scaled_size` for each size. In our app every size goes through `app.look.font`, one place.
- **Only text grows.** On the Mac our zoom grows all. So no fixed height around a text: a least height, and the row grows. The app's walk (`tests/`) has to run at 100, 130 and 200 % with the boxes unchanged; "nothing cut off" is the same question as on the Mac.
- What lies side by side goes under one another when it no longer fits: Cancel and Save, a label and its value, the code and its countdown.
- 48 by 48 dp for what a finger presses, also where the picture is smaller.

## Said today by the shipped app (the least we must reach)

148 content descriptions, 79 of them empty on purpose; 13 headings; 8 press labels and named long presses; 6 places that say one text for several; a selected letter in the index. No live text, no state text, no custom action, no row
numbers. **The countdown of a code is not told there.** With us it must not be told each second either: it is no live text, and is read when the reader comes to it.

## How to know that it is right

| | Where |
|---|---|
| Every role, flag and action through `project_reader`; no secret, no length and no dots in its bytes | here, as Blood tests |
| The app's screens: my sweep (names, roles, order, secrets, sheets with a name) on the phone's layouts, at 100, 130, 200 % | here, the same check as the Mac's |
| The Java side against stand-ins for Android's classes: a wrong role, a node that is gone, a password | here, small; to be written |
| `uiautomator dump` of a screen, Google's Accessibility Scanner, Shift+Tab | an emulator. None runs here without `/dev/kvm` in useful time **?** |
| TalkBack, Switch Access, a braille keyboard, Gboard and a Japanese keyboard, 200 % by eye | a person with a phone |

**Order of work:** the merge with step 1; then 2 and 3 with the secure topic, before any screen with a password exists; 7 and 8 with the list; 5 and 6 with the first form; the rest after.
