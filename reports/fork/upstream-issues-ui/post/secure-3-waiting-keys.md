Title: [ui] macOS: keys that wait together are all interpreted by the focus of the last frame
Labels: bug

**Problem**
`blood_ui_poll` takes every waiting event from AppKit before the app handles the first. Whether a key goes to the input method is decided by the state of the last frame. After a key or a click that moves the focus, the keys behind it in the same turn are therefore still interpreted for the field that had the focus before. Read on 0.0.25 (427981f4) and dev (fa9bf527). Found by reading and by running the function over a stand-in for AppKit on Linux; not yet seen on a Mac.

**Proposed behavior**
Each key is interpreted by the focus that the one before it left. For example: after a key or a button, leave later ones in AppKit's queue (a mask for `nextEventMatchingMask:`) until that window is polled again. The cost is one key a turn.

**Alternatives**
None for an app: the order is decided in the host.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #2859.
