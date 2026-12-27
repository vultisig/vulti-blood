Title: [ui] macOS: accessibility actions beyond press
Labels: enhancement

**Problem**
On macOS the only actions that a node offers to a screen reader are press and focus. A slider cannot be adjusted with VoiceOver, and a row's menu cannot be opened. `describe_range` has `adjustable` and `slider`, but the macOS host does not read them. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`v.on_action(ACT_INCREMENT, msg)`, and the same for decrement and show menu, and a range that the macOS host reports.

**Alternatives**
Extra buttons beside the control, for screen readers alone.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #352, #3000 (roles).
