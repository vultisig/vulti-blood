# By hand: what only the owner can settle about accessibility

2026-12-27. The Mac session ran everything that a script can (`a11y-mac.md`). Three things are left. All use a test window with made-up data;
the vault app is not involved.

**Before you start:** the mend must be in. Without it no control tells VoiceOver what it can do, and part C would only find that again.
Use vultisig/blood at `6df8dc56` or later, and build the window once:

```sh
<vulti-blood>/mac/ui-probes/a11y/run.sh <clone of vultisig/blood> /tmp/a11y     # every line must say yes
```

## A. Say yes or no: may a script type Japanese, Korean and Chinese? (2 minutes)

It sends keys to whatever window is in front, so leave the keyboard alone while it runs. It uses only input sources that you have already
switched on (System Settings, Keyboard, Input Sources) and puts the old one back. With your yes, the Mac session runs part 3 of `a11y.md`.

## B. Text size (2 minutes)

1. `swift <vulti-blood>/reports/handoff/mac/ui/a11y-mac/ts.swift`, and keep the lines.
2. System Settings, Accessibility, Display, Text size: note where it stands, then move it well to the right.
3. Run the same line again, and keep those lines too.
4. Put the setting back.

| What changes | What follows |
|---|---|
| nothing (expected) | the app keeps its own text size, as now; there is nothing to follow |
| only the `FontSizeCategory` line | the setting can be read, but from a key that Apple does not document. My advice: do not build on it |
| `NSFont body` or `dynamicTypeSize` | there is a supported way, and the toolkit should follow it |

## C. VoiceOver, typing and keyboard (20 minutes)

`/tmp/a11y/desk` opens the window; Cmd-F5 switches VoiceOver on and off. Go through the twelve points of part 5 in `a11y.md`. If time is
short, these four matter most:

1. **List:** step in, go down past the last visible row. Does it scroll by itself and say which row of how many? A script has shown that the
   request works; whether VoiceOver sends it is the open question.
2. **Password:** it says "secure", and never a letter or how many there are.
3. **Slider:** VO with up and down changes the value, and the new value is spoken.
4. **Row menu:** VO-Shift-M puts "menu 0" at the top of the window.

Answer with the number and "yes", or what happened instead.
