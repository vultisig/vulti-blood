# Secrets on a screen: what the toolkit gives

For the screens sessions. Toolkit: vultisig/blood `vulti/ui-secure`, with a11y merged in. Shown on Linux without a window; not run on a Mac. It replaces the
stand-in `blood/ui_app/core/typed.blood`.

## What `blood/ui_app` still has to change (at cca3e50d, against today's `vulti/ui-secure`)

It does not compile there: `secret_field` has had a new argument, `reveal`, since `dff512b0`. Tried in a copy with the first four; its 15 `screens_tests` pass.

1. `screens/fields.blood`: the stack `both` with `secret_text` over clear dots goes. In its place one field, which is itself revealed, with kerning, caret and selection:
   ```blood
   v.secret_field("in", prompt, cell, t.shown, ui.FieldSpec { style: inner, w: .Fill }) { move change => .Secret { at, change: move change } }
   ```
   `inner` keeps the text's color in both states. Its font is the one the Swift field has: the old stand-in used the monospaced one for the password alone.
2. `state.blood`, `field_id`: `f.child("both").child("in")` becomes `f.child("in")`.
3. `state.blood`, `App.new`: `s.clip = .Some(s.secrets.text_to_copy(65536))`. An ordinary text leaves out line breaks and refuses more than 1,024 bytes, so a note or an SSH key was
   copied on one line or not at all. If `clip.set` still says false, say so to the person: `.Copy` now does nothing.
4. `walk.blood`, `role_name`: `8 | 72 => "AXTextField"`. A secure field's role has a number of its own; `Walk.fields` needs the same if it is to find it without its id.
5. `core/typed.blood`, `Typed.put`: **it ignores what `cell.set` answers.** False: refused, and the cell is empty or as before. True: line breaks and control characters may be
   gone. A form that is then saved writes the changed text into the vault. After `set`, compare (`cell.with_bytes(|b| std.bytes.eq(b, x))`); if it differs, clear the cell and keep the text in
   `b`, with the field drawn as the notes are. That holds for a password too, not only for an item's fields of several lines. A test: a password with a line break, one with a tab and one of
   1,025 bytes, opened by Edit and saved unchanged, are the same after.
6. `.Lock` in `on`: add `c.forget_copied()`, and clear `clip` when the vault closes. (`s.secrets.wipe_all()` does it with every other text.)

## Declare and hold

```blood
struct S { secrets: ui.Secrets, pw: ui.SecretText, reveal: bool, name: ui.TextField }

let secrets = ui.Secrets.new()                 // one for the app, or one a screen
let s = S { secrets, pw: secrets.text(), reveal: false, name: ui.TextField {} }
```

`ui.SecretText` is a handle of 16 bytes: copy it, put it in messages, print it (it says `<secret>`). The text, up to 1,024 bytes, stays in the store.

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
| copy, cut, undo, dragging text | no | yes | **no** |
| input method | no | yes | **no**; dead keys work |
| secure keyboard input | yes | no | **yes** |
| VoiceOver | a secure field | the text can be read | **a secure field, no text, no length** |

The bold ones, revealed, differ from the Swift. The first column of the Swift is what macOS does with such a field, from memory; its forms swap the two fields:
`VaultViews.swift:1315`, `ItemViews.swift:380`, `Common.swift:538`, `QuickViews.swift:211` at 3f6bfc16.

## Show without editing

```blood
v.secret_text("shown", tr("Password"), s.pw, ui.SecretTextSpec { per_row: 0u64 })
```

Monospaced; the Swift's `CopyRow` is too. Hidden, draw ten dots with `v.text`, as the Swift does: the true number would tell the length. `spoken: true` lets a screen
reader read it. Not selectable; the Swift's is.

## Ask, compare, hand to the core

```blood
s.pw.is_empty();  s.pw.len();  s.pw.count()         // bytes; characters
s.pw.matches(s.again)                              // typed twice; equally long for any wrong character
s.pw.set(bytes)                                    // from the core, a generator; then wipe `bytes`. false: too long, or not UTF-8
let ok = s.pw.with_bytes(|b: [u8]| core_call(b))   // Option: .None when the store is closed. Do not use the same store inside
```

- Give the core `[u8]` where it takes that. Where it wants a `str`, make one with a block of its own and wipe it: `let t = std.text.with_capacity(b.len() + 1)`,
  push, call, `std.text.zeroize(mut t)`. Never `std.text.from_utf8_slice(b)` for a password: a short one leaves its bytes wherever it is moved.
- `set` leaves out line breaks and control characters, as paste does, **and says true**. A note is not for this field.

## Copy

```blood
c.copy_secret(s.pw, 60_000u64)      // on `ui.Cmds`: concealed, this Mac only, cleared after a minute or when the app ends
c.forget_copied()                   // now, if it is still ours
```

For more than one line or 1,024 bytes copy a `secrets.text_to_copy(cap)`: it keeps every byte. The text is read after `update` returns: do not wipe it in the same turn. Whether it worked is in `Scene.secret_copy` (`Guarded`, `WhileRunning`, `Refused`).

## Lock and end

`s.secrets.wipe_all()` empties every text at once and leaves the handles good: call it on lock, with `reveal = false` and `c.forget_copied()`. `s.secrets.close()` when the
store is not needed again. Clear a form's texts when it closes: `s.pw.clear()`.

## Moving the focus

Any key may move it, also a letter that fills a field: `c.focus(id)` in the same `update`. The shell takes one key for each turn of the loop and the next one only when the focus is where
the first put it, so what is typed behind it goes to the new field. Not so for a focus that is moved later, by a timer or when a job lands: letters typed until then belong to the field that has
it, input method and all. So do not open a password field that way while the person types elsewhere; put it on the screen and give it the focus in the turn of their key or click.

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
