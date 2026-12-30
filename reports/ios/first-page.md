# The iPhone app's first page is Blood's

2026-12-30, branch `vulti-wip/ios-first-page` on main `e3ebae58`. The page that `ios/ui_shell/main.m` drew in UIKit is gone: the mark, the title, the AutoFill button, Continue, and the line "Lab · 26.6 (41)". The released app has no such page. `main.m` went from 595 lines to 337.

- The app opens at once at Blood's own first screen ("How Vulti works", then Add vault), as release 26.9 does. Nothing is asked before it, and no defaults key remembers a page.
- AutoFill is turned on from the app's own Settings, as released.
- What stays in Objective-C: the folder that the app shares with its extensions (`VBReadyFolder`), asked before Blood opens. Not there: iOS's own "unavailable" page with the sentence of before, "Vault unavailable. Unlock and try again.", and each return to the app looks again; before, a button did.

**For whoever owns the device entry:** that sentence is English alone and iOS's, not Blood's. Blood cannot draw it yet: `phone_open` gives no window without a folder. The released app goes on without the shared folder and says nothing.

**Test:** `ios/ui_shell/check/first-page.sh TOOLKIT`: `main.m` has no page, no step before the app, no lab's word, and reads against the stand-in headers for the simulator and for a phone. On main's `main.m`: 6 faults. Here: 0. The reading had stopped working when the page came in, unnoticed; `check.sh` runs it again. **Not run: Apple's compiler, a simulator, a phone.**

## For the iOS queue

```sh
ios/ui_shell/check/first-page.sh <toolkit>/pkg/ui
ios/ui_shell/build.sh sim /tmp/fp && ios/ui_shell/build.sh device /tmp/fpd            # every warning of main.m whole
A="/tmp/fp/Vulti Blood Screens.app"
FRESH=1 ios/ui_shell/run.sh $SIM "$A" /tmp/fp/fresh                                   # no script: a fresh install as a person has it
FRESH=1 ios/ui_shell/run.sh $SIM "$A" /tmp/fp/first ios/ui_shell/scripts/first.txt
```

The first picture of `fresh` is Blood's "How Vulti works" and nowhere is "Lab", "Welcome to Vulti" or "Continue". On main the same command shows the UIKit page. Dark and light. `first.txt` goes to its end as before. On a phone, once one may be used: install over an older build with a vault, and the vault is there without a tap; a link `otpauth:` that starts the app still arrives.
