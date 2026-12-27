Title: `ui`: a control that is clicked and can also be dragged away
Labels: enhancement

**Problem**
A control with `View.on_drag` never gets its click from the pointer, not even when the press did not move. That is right for a slider, whose press has set its value. It is wrong for a file's row, which is opened by a click and moved by a drag: with the mouse it cannot be opened, while the keyboard and a screen reader still open it, so a test that uses `Activate` does not notice.

**Proposed behavior**
`View.on_pull`, beside `on_drag` and with the same event.
- Until the pointer is more than 4 pt from its press, the handler hears nothing. A release before that, on the control, sends the control's own message.
- After that the handler hears `Move`, `End` and `Cancel`, and no click follows, not even when the pointer comes back.

**Alternatives**
The app sends the message itself on `End`. It then needs its own distance, must remember that the pointer was once farther away, and must check that the control is still under it.
