<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** ui (macOS): `replacementRange` is ignored in `insertText:` and `setMarkedText:`

**Problem**
Both `NSTextInputClient` methods in `pkg/ui/mac/shell_mac.m` start with `(void)replacementRange;`. When the system asks to replace existing text, the new text is inserted at the caret instead. The press-and-hold accent menu uses this range, so picking é after e should give "eé". Found by reading 0.0.23 and dev (940b4d7); not yet confirmed on a Mac.

**Proposed behavior**
When the range is valid and nothing is being composed, select it in the focused field first. `ui.ios` already has an event for a UTF-16 selection (`EV_SELECT`) that would fit.

**Alternatives**
None for an app: the range does not reach it.
