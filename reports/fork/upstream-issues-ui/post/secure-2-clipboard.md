Title: [ui] Copy a password concealed, and clear it after a time
Labels: enhancement

**Problem**
`Window.clipboard_write` makes an ordinary copy. Clipboard managers record it, macOS offers it to the user's other devices, and it stays until something else is copied. An app cannot clear it reliably by itself, since it may have ended before its timer runs. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
```
cmds.copy_secret(text, 60_000u64)   // milliseconds
cmds.forget_copied()                // now, if it is still ours
```
- macOS: the `org.nspasteboard.ConcealedType` and `TransientType` marks and `NSPasteboardContentsCurrentHostOnly`. The copy is cleared after the time, or when the program ends, unless something else was copied since.
- Where the system has no concealed copy, the call says so and copies nothing.

**Alternatives**
An Objective-C shim with a timer in each app. It does not cover the end of the program.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #4802 (arbitrary clipboard formats).
