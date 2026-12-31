# Where a person meets the link after the pairing (decision 97, part 3)

2026-12-31, main at 8de23c5b. READ in the shared app, the phones' own sheets and the browser's popup; the released app and the store texts are not in it.
Share, Allow, Lock and the pairing itself stay and are not listed. There is no "Sync now" anywhere.

## Gone, built for 4438

| Where | What it said or asked | Why nothing is lost |
|---|---|---|
| Settings, "On trial" | a switch, "Use iroh as well as tailcat", "Close and open Vulti after changing this", and two lines of counts | The link takes the best way by itself. Decision 66 asked for this switch; 97 is the later word. One turned off before is on again: nobody could turn it on. |
| Inbox, "Connection": each device that is not there | "Connecting…", "No answer, 10:24", "Refused, …", "Failed, …", "Disconnected, …", "No address yet" | It is dialled again without anybody. What needs a person has its own page: a device lost for a month, a key that is gone or changed. |
| Inbox, "Connection": the hint | "Open Vulti on the other device.", "Open Vulti on both devices.", "Tries again every minute.", "Unlock with it once, on the same Wi-Fi." | The address that is missing comes with the first word of any other device of the vault. |

Left there: who is connected with the one word (local, direct, relay), "Not connected.", and "Last synced".

**What is given up:** in tests by hand nobody can read any more why two devices do not meet. A test build still writes it to stderr (`[vulti] road: …`).

**Open:** the Help page is the released app's file from its site, and says twice that Settings, "On trial" turns iroh off. The site is not ours to change here; the Blood apps
need their own text for it before a release. The wasm page's `help.json` is the same file.

## Kept: something else is meant

| Where | What | What it is about |
|---|---|---|
| The open list's foot | "Linked to X (relay)", "Not linked", "Synced …", "Syncing…" | The one word. A press shows the code that opens another device. |
| Settings, This vault | "Synced 2 hours ago", "Not synced yet" | How old a device's copy is |
| Settings and the list | "X hasn't synced in a month. Still have it?" | A lost device: security |
| Settings, a person shared with | "Update waiting", "Last connected …", "Never connected" | Whether what was given or taken away has reached them |
| A code asked of another device or person | "No code came. Open Vulti on your other device, then try again.", "No answer. Ask X to open Vulti …", "Ask for code again" | Somebody there has to press Share |
| A file, a shared file | "Not on this device yet", "… arrives when X has Vulti open" | Why it does not open |
| Unlock with another device | "Finding X", "Connection lost", "Other device not found", "Could not connect securely" | A thing that the person is doing now |
| This device's key is missing or changed | "… Add it again with Add device." | Only a person can mend it |
| Breach check, Help page, file preview, watch pairing | "Try again" | The web, a picture that did not open, a pairing. Not the link. |

## Proposals, not built

1. **An unlock that loses its link goes on by itself** while its page is open, where it now says "Connection lost" and wants a new scan. It touches the pairing's steps: for the link's sessions, not a change of a screen.
2. **"Not linked" becomes "Show code"**: the press does that, and the state is no concern of the person's. New words in ten languages; differs from the released app.
3. **The reminder** says "Open Vulti near your other devices". "Near" is not true any more. New words in ten languages.
