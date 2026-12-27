Title: `ui` on macOS: let the system blink the caret and run a countdown
Labels: enhancement

**Problem**
A field's caret never blinks: `FieldBlink` exists, but only a test uses it, and blinking it from the app costs a frame of the whole window twice a second. A one-time code's ring with the seconds in it has the same cost: one frame a second. While a window draws with Metal, macOS charges it some 170 MB of driver memory, and lets go 1 to 1.5 seconds after the last frame (measured on an M5 Max, macOS 26.6), so one frame a second keeps all of it.

**Proposed behavior**
Both can be left to the system, which moves a small layer without the app.
- The caret: Blood draws it, steady, while text changes. Half a second after the last change the host shows an `NSTextInsertionIndicator` in its place and says so; Blood draws one frame without its own. With the next letter it is Blood's again, in the frame that has the letter. The user's blinking setting then holds too.
- `View.countdown`: `left` of `period` seconds as a ring with a number. While nothing lies over it, the host runs both by the clock, and a second that passes brings no frame.

**Alternatives**
Blinking in Blood while the window is awake for another reason only. It costs nothing, but the caret then stands still most of the time.
