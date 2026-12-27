Title: [ui.app] Show an alert of the desktop's own
Labels: enhancement

**Problem**
An app can declare windows, but not a question such as "Delete this?". Drawn in the window it lacks what the system gives an alert: its look, Return and Esc, the order of its buttons, how VoiceOver announces it, and a window behind it that stays still. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`Shell.alert(ui.Alert { title, text, buttons, field })`, declared for as long as the question is open.
- Each button has a role (plain, default, cancel, destructive), may be disabled, and sends a message. The app then stops declaring the alert.
- An optional line to fill in, whose text the app hears as it changes.
- On macOS it is an `NSAlert` on the window. Where the host has none, the same value is drawn in the window, so that it can be tested without one.

**Alternatives**
A second Blood window. It gets the shadow, but none of the rest.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
