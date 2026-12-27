# Secrets on a screen: what the toolkit gives

For the screens sessions. Toolkit: vultisig/blood `vulti/ui-secure`, with a11y merged in. Shown on Linux without a window; not run on a Mac. It replaces the
stand-in `blood/ui_app/core/typed.blood`.

## What `blood/ui_app` still has to change (at cca3e50d, against today's `vulti/ui-secure`)

It does not compile there: `secret_field` has had a new argument, `reveal`, since `dff512b0`, and since `bdebc093` the compiler refuses a `set` whose failure is not handled. Steps 1, 2 and 4
were tried in a copy with the commit before; its 15 `screens_tests` pass.

1. `screens/fields.blood`: the stack `both` with `secret_text` over clear dots goes. In its place one field, which is itself revealed, with kerning, caret and selection:
   ```blood
   v.secret_field("in", prompt, cell, t.shown, ui.FieldSpec { style: inner, w: .Fill }) { move change => .Secret { at, change: move change } }
   ```
   `inner` keeps the text's color in both states. Its font is the one the Swift field has: the old stand-in used the monospaced one for the password alone.
2. `state.blood`, `field_id`: `f.child("both").child("in")` becomes `f.child("in")`.
3. `.Copy`: `s.clip` stays an ordinary `s.secrets.text()`: it now holds a note or an SSH key whole. If `clip.set(t)?` fails, tell the person; now nothing is copied and nothing said.
4. `walk.blood`, `role_name`: `8 | 72 => "AXTextField"`. A secure field's role has a number of its own; `Walk.fields` needs the same if it is to find it without its id.
5. `core/typed.blood`, `Typed.put`: handle the failure of `set`. The text is then over 1 MiB, or not UTF-8: leave the stored value alone, show the field read-only with Copy, and never save
   from it.
6. Fields of several lines (`k.fields[f].multiline`, the notes): `v.secret_editor`, below. For a secret one that is not empty the Swift first shows a button "Reveal to edit"
   (`ItemViews.swift:373`), and has no eye.
7. On lock, wipe `clip` and the other texts (`s.secrets.wipe_all()`), but leave the clipboard: the Swift clears a copied secret after 60 s (`Clipboard.swift:26`) or when the app quits
   (`VultiMacApp.swift:132`, the one caller of `clearSecret`), not on lock.

For the owner: clearing the copy on lock as well would be stricter than the Swift, and is one call, `c.forget_copied()`. It costs a person who copies, locks and then pastes their copy.

## Declare and hold

```blood
struct S { secrets: ui.Secrets, pw: ui.SecretText, reveal: bool, name: ui.TextField }

let secrets = ui.Secrets.new()                 // one for the app, or one a screen
let s = S { secrets, pw: secrets.text(), reveal: false, name: ui.TextField {} }
```

`ui.SecretText` is a handle of 16 bytes: copy it, put it in messages, print it (it says `<secret>`). The text, up to 1 MiB, stays in the store.

## The field, with the eye

```blood
v.secret_field("pw", tr("Password"), s.pw, s.reveal, ui.FieldSpec { style }, |move c| Msg.Pw { change: move c })
// in update
.Pw { change } => { let _ = s.pw.apply_change(change) }
.Eye           => s.reveal = !s.reveal
```

The field keeps its focus, caret and text when `reveal` changes. Empty, it shows its label as the hint. Revealed on a Mac, it is shaped as any text, kerning included;
on Linux and Windows character by character, without.

| | Swift, dots (`SecureField`) | Swift, revealed (a plain `TextField`) | here, both |
|---|---|---|---|
| paste | yes | yes | yes |
| copy, cut | no | yes | revealed only, once the store allows it (below) |
| undo, dragging text out | no | yes | **no** |
| selecting with the mouse, by word when revealed | yes | yes | yes; new with 99d90ee, in every field |
| input method | no | yes | **no**; dead keys work |
| secure keyboard input | yes | no | **yes** |
| VoiceOver | a secure field | the text can be read | **a secure field, no text, no length** |

The bold ones, revealed, differ from the Swift. The first column of the Swift is what macOS does with such a field, from memory; its forms swap the two fields:
`VaultViews.swift:1315`, `ItemViews.swift:380`, `Common.swift:538`, `QuickViews.swift:211` at 3f6bfc16.

## Several lines

```blood
v.secret_editor("key", tr("Private key"), s.key, ui.SecretEditorSpec { width: 440.0, style, min_rows: 3u64 }, |move c| Msg.Key { change: move c })
```

- It always shows the text, so declare it only after "Reveal to edit". `update` is as for the field.
- `width` is the whole field's, in points: where lines wrap depends on it. Monospaced, as the Swift's. It grows with its text; the Swift stops at 12 lines and scrolls: put it in a `v.scroll`
  of that height, and the caret stays in view.
- Enter and paste put in line breaks. Arrows, Home, End and clicks go by row, Up and Down remember the column, Option goes by word. The mouse selects by dragging, by word with a double click,
  by line with a triple one; Shift extends. Input method, copy, cut, undo and VoiceOver: as in the field.
- A key and its frame on Linux, without a display: 0.03 ms at 400 bytes, 0.04 ms at 3,400 (a long private key), 0.5 ms at 100,000. Only the rows in view are drawn.
- Not as in the Swift: after a double click, dragging extends by character, not by word.

## Show without editing

```blood
v.secret_text("shown", tr("Password"), s.pw, ui.SecretTextSpec { per_row: 0u64 })
```

With line breaks, such as a revealed key on an item's page:

```blood
v.scroll("box", ui.Box { w: .Fill, h: .Fixed { pt: 200.0 } }) { mut v =>
    v.secret_lines("key", tr("Private key"), s.key, ui.SecretEditorSpec { width: 440.0, style }, true)
}
```

It sets the text as `secret_editor` does, from the store, and takes no keys that change it. The last argument is `spoken`: `true` on the item's page only (row 4 of `visual-differences.md`, proposed, not decided).

**The height.** The editor and `secret_lines` tell other programs the height of the part in view, not the whole. That hides the number of lines only where the scroll is full: a text shorter than
its box still shows it. And give them a scroll of their own: the position of whatever stands below them in the same scroll tells their full height.

Of one line (`secret_text`): monospaced; the Swift's `CopyRow` is too. Hidden, draw ten dots with `v.text`, as the Swift does: the true number would tell the length. `spoken: true` lets a screen
reader read it. Not selectable; the Swift's is. For one that is, take `secret_lines` with `hug`, below.

## Select and copy by hand (decision 43)

One line, where the store is made: `s.secrets.let_copy(SECRET_FOR)`. Without it nothing in this section happens.

| Where | What a person can do |
|---|---|
| `secret_field` with `reveal`, `secret_editor` | select, Cmd+C and Cmd+X; nothing else changes |
| `secret_lines` | becomes selectable: mouse, double and triple click, Shift, Cmd+A, Cmd+C. No caret, no Tab stop, no message to the app |
| `secret_field` behind dots | nothing: Cmd+C and Cmd+X are refused |
| `secret_text` | nothing: it cannot be selected |

- The copy goes the way of the Copy button (`copy_secret`): marked as concealed, on this Mac only, cleared after the time given to `let_copy`. The app gets no message; `Scene.secret_copy` says how it
  went. On Linux and Windows it is refused, as with the button.
- **To change in the app:** `screens/entry.blood:32` (`copy_row`) shows a revealed value by `secret_text`. For a selectable one:
  ```blood
  v.secret_lines("value", label, cell, ui.SecretEditorSpec { width: room, font, style, min_rows: 1u64, hug: true }, true)
  ```
  `hug` makes it as wide as its one row; a longer text takes `width` and wraps, at a space where there is one. It has the padding of a field: give `style` the one the row needs.
  `screens/items.blood:103` and the fields of `screens/fields.blood` need nothing more.
- **A cut deletes nothing unless the clipboard has the copy**, so on Linux and Windows it does nothing.
- Stricter than the Swift, whose selected text goes to the clipboard as plain text and stays there.

## Ask, compare, hand to the core

```blood
s.pw.is_empty();  s.pw.len();  s.pw.count()         // bytes; characters
s.pw.matches(s.again)                              // typed twice; equally long for any wrong character
s.pw.set(bytes)?                                   // from the core, a generator; then wipe `bytes`
let ok = s.pw.with_bytes(|b: [u8]| core_call(b))   // Option: .None when the store is closed. Do not use the same store inside
```

- Give the core `[u8]` where it takes that. Where it wants a `str`, make one with a block of its own and wipe it: `let t = std.text.with_capacity(b.len() + 1)`,
  push, call, `std.text.zeroize(mut t)`. Never `std.text.from_utf8_slice(b)` for a password: a short one leaves its bytes wherever it is moved.
- **`set` keeps every byte, line breaks and control characters too, or it fails and the text stays as it was. It never cuts.** It fails with `ui.SecretRefused`: `TooLong` (over 1,048,576
  bytes), `NotText` (not UTF-8), `Closed`. The compiler refuses a call that does not handle that.
- Typing and paste are another matter: a field of one line leaves line breaks and control characters out, the editor keeps line breaks and tabs. A paste that is too long does nothing.

## Copy

```blood
c.copy_secret(s.pw, 60_000u64)      // on `ui.Cmds`: concealed, this Mac only, cleared after a minute or when the app ends
c.forget_copied()                   // now, if it is still ours
```

The text is read after `update` returns: do not wipe it in the same turn. Whether it worked is in `Scene.secret_copy` (`Guarded`, `WhileRunning`, `Refused`).

## Lock and end

On lock, in this order (`forget_drawn` is new; it is there once `vulti/ui-all` has "ui: overwrite the texts of earlier frames"):

1. Wipe the state: `s.secrets.wipe_all()` empties every secret text at once and leaves the handles good. `reveal = false`. Plain strings of the vault are the app's to wipe.
2. `c.forget_drawn()` in the same `update`, or `scene.forget_drawn()` outside of one. The next frame is the lock screen, at once and with nothing fading out; then the toolkit overwrites every text of the
   frames before it: usernames, notes, site names, labels, what a screen reader was told. Called while the state still has them, it wipes nothing: the next frame draws them again.
   A window that closes does this by itself.
3. Let that frame be drawn and shown **before the Mac sleeps**: hold the sleep notice until the turn after the frame.

It costs one frame of 0.46 to 0.49 ms instead of 0.21 (the app's list and lock screen, Linux, release, median of 9). Later frames cost what they did.

**What nobody can wipe from here**, so that the app must not promise it:

| | Until when | What to do |
|---|---|---|
| the last picture of the window, in the window server and in the drawables of the GPU | until other frames are shown; there are up to three drawables, and Mission Control or the app switcher may keep a small one | show the lock screen before sleep; draw it a few times if it must reach every drawable |
| the glyph atlas and the last frame's instances on the GPU | atlas: until it is full; instances: until their place in the ring is used again | the atlas has single letters in no order. The instances say which letter stood where |
| what Core Text and the accessibility service allocated for themselves; answers a screen reader already has | not known | nothing |
| the registers and the stack of the processor: the last few dozen bytes that were copied can be saved there by any call | until the next call that uses them | nothing |
| the swap file and the sleep image | macOS encrypts both | nothing |
| temporary strings of the app: `"${user} at ${site}"` in `draw`, texts of messages, the undo steps of a plain `ui.TextField` | until the block is used again | no secret in one; for notes and usernames, hold them in `ui.SecretText` or `std.text.zeroize` them |

The Mac's and the Linux host's own text caches are dropped as well; **open: the Windows host drops no text caches yet** (its
copy of a frame's text is wiped after the frame; that was only read, not built or run). On Linux this is shown with the real HarfBuzz, FreeType and Fontconfig, without a window
(`linux.sh words`); on the Mac nothing has run.

`s.secrets.close()` when the
store is not needed again. Clear a form's texts when it closes: `s.pw.clear()`.

## Moving the focus

Any key may move it, also a letter that fills a field: `c.focus(id)` in the same `update`. The shell takes one key for each turn of the loop and the next one only when the focus is where
the first put it, so what is typed behind it goes to the new field. Not so for a focus that is moved later, by a timer or when a job lands: letters typed until then belong to the field that has
it, input method and all. So do not open a password field that way while the person types elsewhere; put it on the screen and give it the focus in the turn of their key or click.

### In the toolkit: what holds the keys back

For who changes the Mac shell. A hold begins in `inbox_push_core_locked`, where every event enters a window's inbox, by the event's kind (`event_moves_focus`). So a new path needs nothing, but a
**new kind of event that a person's choice causes must be added there.** Found by searching for every push, `ui_system_emit_*` and `makeFirstResponder` in `pkg/ui/mac` at e0eddae:

| Path past the event pump | Comes in as | Holds |
|---|---|---|
| menu bar, pop-up, status item, by mouse or key (`UiSysMenuTarget choose:`); opened files and links; drag ended; native view took or lost the keyboard | `EV_SYSTEM`, in every window | yes |
| Tab out of a native view (`blood_mac_surface_tab`), and whatever else calls `blood_ui_post_event` | the event's own kind | yes, by its kind |
| Edit menu (`dispatch_edit_action`), character panel, dictation, input method | key, text, commit, preedit, select | yes |
| VoiceOver's actions | `EV_A11Y_ACTION` | yes |
| `mouseDown:` and its like in the view; buttons let go after a pop-up (`sys_release_buttons`) | down, up | yes |
| hot keys; files dropped; the window gains or loses the keyboard; a click on the Dock icon | their own kinds | yes |
| `makeFirstResponder` on a click on an overlay, on showing a window, on closing a native view | AppKit's focus only; the field in focus does not change | no need |
| data at a file descriptor, timers, frames, sizes, moves, scrolling, modifier keys, a key let go, quit | | **no**: a stream of them would keep the keys back for ever. What a job or timer does with the focus is the rule above |

## Tests

`w.input_with(mut s, ui.Input.Commit { text: "abc" }, draw, on)` types into the focused field; `s.pw.with_bytes(..)` looks at it. In a picture or a declaration there are only dots.

## Copying on Linux and Windows

`copy_secret` copies nothing there yet and says `Refused`. What each would take, by reading, nothing tried:

| | Conceal | Clear after a time | When the program ends |
|---|---|---|---|
| Linux, X11 | offer the extra type `x-kde-passwordManagerHint` = `secret`; Klipper and some others heed it | give up the selection if it is still ours: the program owns it and knows | the copy goes with the program, unless a clipboard manager took it. No guard needed |
| Linux, Wayland | the same type on the data source | the same, and `cancelled` tells when it is no longer ours | the same |
| Windows | the formats `ExcludeClipboardContentFromMonitorProcessing`, `CanIncludeInClipboardHistory` = 0, `CanUploadToCloudClipboard` = 0 | compare `GetClipboardSequenceNumber`, then `EmptyClipboard` | the copy stays: it needs the guard, rewritten with a process handle in place of the pipe |

Linux is the smaller piece: the selection code is there (`x11_linux.c`, `wayland_linux.c`). It cannot be compiled on this machine without the Wayland and xkbcommon headers.
