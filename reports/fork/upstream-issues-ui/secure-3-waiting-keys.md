Title: `ui` on macOS: keys that wait together are all taken for the field that had the focus before
Labels: bug

**Problem**
`blood_ui_poll` takes every waiting event before the app handles the first. Each key goes to the input method or not by the caret state of the last frame.
- After a key or click that moves the focus, the keys behind it in the same turn still go by the state of the field before.
- The queue of committed texts has 16 places (`UI_IME_COMMIT_MAX`). When more than 16 characters wait in a turn, the rest are dropped without a word. Text that another program types does that.

**Expected**
Every character arrives, and each key is interpreted by the focus that the one before it left.

**Reproduce**
Post 40 key-down events for letters to the queue at once while a `View.text_field` has the focus: 16 arrive.
By reading and by running the function over a stand-in for AppKit on Linux; not yet seen on a Mac.

**Proposed behavior**
After each key or button, leave later ones in AppKit's queue (a mask for `nextEventMatchingMask:`) until that window is polled again. The cost is one key a turn. A patch is on the branch
vulti/ui-secure of github.com/vultisig/blood.
