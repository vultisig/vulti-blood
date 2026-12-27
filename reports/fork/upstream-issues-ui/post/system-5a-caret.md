Title: [ui] macOS: let the system blink the caret
Labels: enhancement

**Problem**
A field's caret does not blink. `FieldBlink` exists, but only a test uses it, and blinking from the app costs a frame of the whole window twice a second. While a window draws with Metal, macOS charges it some 170 MB of driver memory and lets go 1 to 1.5 seconds after the last frame (measured on an M5 Max, macOS 26.6), so a blinking caret would keep all of it. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
The app draws the caret, steady, while the text changes. Half a second after the last change the host shows an `NSTextInsertionIndicator` in its place and says so, and one frame is drawn without the app's own. With the next letter it is the app's again, in the frame that has the letter. The user's blinking setting then holds too.

**Alternatives**
Blinking only while the window is awake for another reason. It costs nothing, but the caret then stands still most of the time.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
