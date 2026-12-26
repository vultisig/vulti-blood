<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** ui: more accessibility roles and actions on macOS

**Problem**
On macOS a heading is reported as `AXStaticText`, a checkbox and a switch are the same, and there is no link, tab, menu item, slider or secure text field. The only actions are press and focus, so a slider cannot be adjusted with VoiceOver. `describe_range` on dev is read by the Android host only. A disabled `ui.kit.button` is reported as text.

**Proposed behavior**
`v.describe_role(role)` for the roles above, a range that every host reports, `v.on_action(ACT_INCREMENT, msg)` and the same for decrement and show menu, and a secure field whose value never enters the accessibility tree.

**Alternatives**
Putting the role in the label ("Settings, link"). It is not translated and the VoiceOver rotor does not find it.
