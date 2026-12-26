Title: `ui`: copy a password concealed, and clear it after a time
Labels: enhancement

**Problem**
`Window.clipboard_write` makes an ordinary copy. Clipboard managers record it, macOS offers it to the user's other devices, and it stays until something else is copied. An app cannot clear it reliably either: a trap ends the program with `_exit`, so no timer or `defer` runs.

**Proposed behavior**
```
cmds.copy_secret(s.pw, 60_000u64)   // milliseconds
cmds.forget_copied()                // now, if it is still ours
```
- macOS: the `org.nspasteboard.ConcealedType` and `TransientType` marks, `NSPasteboardContentsCurrentHostOnly`, and cleared after the time unless something else was copied.
- It is cleared when the program ends too, by a trap, a crash or a kill. A small process started by the host waits on a pipe for that; it knows a mark on the copy, never the text.
- Where the system has no concealed copy the call says so and copies nothing.

**Alternatives**
An Objective-C shim in each app with a timer. It does not cover a trap. A patch is on https://github.com/vultisig/blood/tree/vulti/ui-secure (`pkg/ui/ui_secret.h`).
