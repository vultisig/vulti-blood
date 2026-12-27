# Keys and frames: the rule for the app's loop

**Kept by render's branch.** `vulti/ui-render` (5f311d57) leaves frames out while keys come in, where the pacing is on (`Runner.set_paced`: by itself on a Mac): the encoded frame stays pending, and the poll tells the
host the focus. Checked on Linux with the check below, pacing turned on: all six cases, 12 frames and 116 ms for 300 letters; the Mac measured 45 to 197 ms. `vulti/ui-all` at fa522478 does not have it yet: 302 frames, 2.5 s. So the
2.5 s on the Mac were of a loop without pacing. Nothing is to be built; this is for whoever touches the loop next.

A program that types for a person posts a whole text at once. What makes a password safe is not the frame but the order, so the frames may go and the order may not.

## The rule

Any key can move the focus: Tab, Enter, a letter that fills a field, a letter that is a command. The host turns a key into text by where the focus is: in a plain field through the input method,
in a secret one past it, with secure keyboard input on.

1. **One key at a time.** Asking for events (`poll`) tells the host: what you gave me is handled. `ui_key_hold.h` counts on it. Do not take more keys at once, and do not poll twice for one.
2. **After every key, before the next `poll`, the host has been told where the focus is now** (`set_ime_cursor`). For that the key must be handled wholly: messages, `draw`, commit, routes published.
   This also holds when no frame is shown for it.
3. **While a focus still moves (`ImeCursor.pad` is 1) no key comes.** The loop has to finish the move: step again, and do not wait for a key to do it.
4. **What a frame carries besides the picture is late by one kept-back frame at the most:** the accessibility update, the field's text for the input method, native views, and `sh.forgets` (`forget_drawn`). After
   the last key a frame follows at once.
5. **The screen goes on moving** while a long text comes in.

## Where it breaks

- `poll_window` tells the focus before each poll already (`note_focus_moving`, `flush_ime`, `shell.blood`). With several windows it is the second place with the same two lines. Both must stay outside of what is left out.
- **The caret that `flush_ime` tells comes from `core.encode`.** Leave out the encoding with the frame, and the host is told an old focus: 13 of 16 keys of the first case below then go to the wrong kind of field. The
  app looks right, for the text still arrives, but the password went through the input method. So leave out only the hand-over to the host (`flush_with_anim` in `present_slot`), or give the caret a way of its own.
- `needs_routes_step()` is also what lets a key go on. A step that is left out leaves it true, and the keys wait for their limit of 240 polls.

## The check it must pass

```sh
BLOOD_SRC=<your checkout> BLOOD_STD_STORE=<its std> LOOP_PACED=1 LOOP_FAST=1 blood/ui_secure/linux.sh loop
```

The real `ui.app.Runner` against a host made up in `blood/ui_secure/loop/key_host.h`, which hands over keys with the shell's own `ui_key_hold.h` and counts those that it turned into text for the wrong kind of field.
Its display takes one frame every 8.333 ms and ticks while a frame asked for it; a turn costs 0.3 ms. Six cases: Tab, a full field, there and back, a field that is not there yet, two windows, 300 letters. `LOOP_PACED=1` turns the pacing on, `LOOP_FAST=1` also wants 2 to 60 frames for the 300.

Tried in scratch copies of `vulti/ui-all`, without pacing and with a first, simpler clock, to see that the check can tell:

| | six cases | 300 letters |
|---|---|---|
| as it is | pass | 302 frames, 2,617 ms |
| no hand-over while keys wait, but one every 16 ms | pass | 10 frames, 184 ms |
| the same, and no encoding either | 5 fail | 10 frames |
| the same, and the focus told only with a frame | 5 fail | 10 frames |

The second line was five lines in `present_slot`, a proof and not a proposal. It does not cover rule 3: that is in `blood/ui_secure/keys.m` for the Mac's pump (`linux.sh keys`) and in `secret_tests.blood`. Run `linux.sh keys` too if you touch the pump.
