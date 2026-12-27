Title: [ui] Keep a password out of the copies that `ui` makes of a text
Labels: enhancement

**Problem**
A field that hides what is typed is one half of a password field. The other is what happens to the text: `ui` handles it as an ordinary `str`, so it is part of messages, the undo history, the declaration, the accessibility tree and text caches, and an app that wants to wipe it afterwards has no way to do so. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
A store that holds such a text once, a `Copy` handle to it for state and messages, and views that take the handle:
```
s.secrets = ui.Secrets.new(); s.pw = s.secrets.text()
v.secret_field("pw", "Password", s.pw, s.reveal, ui.FieldSpec {}, |move c| Msg.Pw { change: move c })
v.secret_text("shown", "Your password", s.pw, ui.SecretTextSpec {})
s.secrets.wipe_all()
```
No undo and no copy from the field; paste works. A screen reader gets the label unless the app says otherwise.

**Alternatives**
A native `NSSecureTextField` over a `View.surface`: macOS only, and outside the toolkit's focus order.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #4314 (a field that hides what is typed).
