Title: `ui.app`: show an alert of the desktop's own
Labels: enhancement

**Problem**
An app can declare windows, but not a question such as "Delete this?". Drawn in the window it lacks what macOS gives an alert: its look, Return and Esc, the order of its buttons, how VoiceOver announces it, and a window behind it that stays still.

**Proposed behavior**
`Shell.alert(ui.Alert { title, text, buttons, field })`, declared for as long as the question is open.
- Each button has a role (plain, default, cancel, destructive), may be disabled, and sends a message. The app then stops declaring the alert.
- An optional line to fill in, whose text the app hears as it changes, so that a button can wait for the right word.
- On macOS it is an `NSAlert` on the window. Where the host has none, `View.alert`, given the same value, draws it in the window, so scenes without a window can be tested too.

**Alternatives**
A second Blood window. It gets the shadow, but none of the rest.
