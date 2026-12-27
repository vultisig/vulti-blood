Title: Copy a secret on Windows: out of the clipboard history, gone after a time

**Problem**
A copied password stays in Win+V's history and in the cloud clipboard. `Window.clipboard_write` has no way to say that a text is a secret.

**Proposed behavior**
With the text the three registered formats that Windows documents for this: `ExcludeClipboardContentFromMonitorProcessing`, `CanIncludeInClipboardHistory` = 0, `CanUploadToCloudClipboard` = 0. After a given time, and when the program ends, it is taken off again unless the clipboard's sequence number says that something else was copied; the block is wiped first.

**Alternatives**
Delayed rendering, which hands the text over only when it is pasted, but then keeps it in the program as long.
A version with tests is on our branch `vulti/ui-windows`. Not yet run on Windows.
