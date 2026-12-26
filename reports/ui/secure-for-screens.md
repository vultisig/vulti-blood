# Secrets on a screen: what the toolkit gives

For the screens sessions. Toolkit: vultisig/blood `vulti/ui-secure`, with a11y merged in. Shown on Linux without a window; not run on a Mac. It replaces the
stand-in `blood/ui_app/core/typed.blood` and `app.look.secret`.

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

The field keeps its focus, caret and text when `reveal` changes. Empty, it shows its label as the hint.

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
- `set` leaves out line breaks and control characters, as paste does. A note is not for this field.

## Copy

```blood
c.copy_secret(s.pw, 60_000u64)      // on `ui.Cmds`: concealed, this Mac only, cleared after a minute or when the app ends
c.forget_copied()                   // now, if it is still ours
```

The text is read after `update` returns: do not wipe it in the same turn. Whether it worked is in `Scene.secret_copy` (`Guarded`, `WhileRunning`, `Refused`).

## Lock and end

`s.secrets.wipe_all()` empties every text at once and leaves the handles good: call it on lock, with `reveal = false` and `c.forget_copied()`. `s.secrets.close()` when the
store is not needed again. Clear a form's texts when it closes: `s.pw.clear()`.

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
