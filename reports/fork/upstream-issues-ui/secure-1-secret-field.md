Title: `ui`: a field for passwords, and text that can be wiped
Labels: enhancement

**Problem**
`ui` has no secure field. An app that asks for a password uses `View.text_field`, and then:
- the text moves as `str` through `Input.Commit`, `FieldChange` and the app's message. Moving a short `str` leaves its bytes behind, where `std.text.zeroize` cannot reach them;
- `TextField` keeps up to 1 MiB of earlier texts for undo;
- the value is in the declaration and the accessibility tree;
- on macOS the key goes through the input method, and secure keyboard input is never on.

A password on screen (`View.text`) is copied into the declaration, the accessibility tree and the host's text caches in the same way.

**Proposed behavior**
A store whose texts each have one block that never moves, a `Copy` handle to it for state and messages, and two views:
```
s.secrets = ui.Secrets.new(); s.pw = s.secrets.text()
v.secret_field("pw", "Password", s.pw, s.reveal, ui.FieldSpec {}, |move c| Msg.Pw { change: move c })
v.secret_text("shown", "Your password", s.pw, ui.SecretTextSpec {})
s.secrets.wipe_all()
```
- The field is laid out as dots; the characters go from the host into the store. No undo, copy, cut or composition; paste works.
- macOS: `EnableSecureEventInput` while the field has the focus in the key window, and the secure text field subrole.
- The host gets a shown secret in a buffer that is wiped when its call returns. A screen reader gets the label unless the app says otherwise.
- Revealed, the field is one run that Core Text shapes without the label or frame cache, so its kerning is that of other text. Hosts without a caret map draw one character at a time.
- The host's queue of committed text is wiped when it is read.
- macOS: one poll takes every waiting key while the window still names the field before. With Tab and a password in the queue, all of it goes through the input method with secure input off. After an event that can move the focus, keys and buttons stay in AppKit's queue until that window is polled again.

**Alternatives**
A native `NSSecureTextField` over a `View.surface`: macOS only, and it falls outside the toolkit's focus order and accessibility tree. A patch that does the above is on https://github.com/vultisig/blood/tree/vulti/ui-secure.
