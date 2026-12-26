# Differences from the Swift app that are let stand (decision 39)

Only the coordinator adds rows. A difference between the Blood screens and
the Swift app that is not here is a fault. "Proposed" rows wait for the
owner's word.

| # | What differs | Swift app | Blood app | Why | State |
|---|---|---|---|---|---|
| 1 | A revealed password field | An ordinary text field: copy, cut, undo, drag and input methods work, no secure keyboard input, VoiceOver can read it (the last from memory, not tried) | Still a secret field: none of those, secure input stays on; the copy button is the way to copy | Stricter on purpose: the revealed text never enters the system's text machinery | Proposed 2026-12-26; the owner decides whether a revealed password may be copied by hand |
