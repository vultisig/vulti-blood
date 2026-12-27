<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. Written and tried headless on branch vulti/ui-ios; not yet compiled with Apple's compiler. -->
**Title:** ui.ios: type into Blood's own fields, without a hidden UITextField

**Problem**
`BloodViewController` keeps a copy of the focused field in a hidden `UITextField`. So a password typed into `View.secret_field` is an `NSString`, which cannot be wiped, and UIKit may keep more of them. It also serves one-line fields alone (`ui.ios.editor` asks for `.SingleLine`), so `View.secret_editor` and `View.rich_editor` cannot be typed into.

**Proposed behavior**
The view conforms to `UITextInput` and is what the keyboard writes to. Each piece goes on as `EV_COMMIT` or `EV_PREEDIT` with its bytes; `ui.ios.route_text_with` hands it to the field in focus. The view is lent the text around the caret of a plain field (`Surface.show_typing`), which input methods need. Of a secret field it knows only that it is one: `secureTextEntry` is on, so there is iOS's own keyboard and nothing is suggested or learned.

**Alternatives**
Wiping the `UITextField`: there is no public way to its storage.
