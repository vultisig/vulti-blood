# A password that comes in one piece

2026-12-31. A text of up to 23 bytes lies in Blood's `str` itself. An input that waited in the toolkit's scene for a frame, or for the app's own keys, left its text there when it was moved out, and no wipe
of the moved one reaches that. So a short password that came in one piece, by a paste or a fill, could still be in the memory of our locked app. Letter by letter, as our scripts typed, leaves one letter.

The mend: such a text gets a block of its own, which is wiped. It is in our toolkit (de6535103), and `blood/ui_app/workspace.sh` puts it on a toolkit that lacks it.

| Where | Checked by | Without the mend | With it |
|---|---|---|---|
| Linux, Blood 0.0.23 and 0.0.27 | `blood/ui_app/pasted.py`, in the slow gate (there on 0.0.23) | red | green |
| wasm app, Chromium, Blood 0.0.27 | `PASTE=1 node web-demo/left.cjs` | after Lock 184 places | 0, in a page built from this main |
| Toolkit, Linux | `secret_residue_tests.blood`, "a short secret that comes in one piece ..." | red | green |
| Android 14, emulator, x86-64, a paste | by hand, by the Android session | not run | 0 of the app's own after Lock |

`left.cjs` counts any 8 bytes of the password, so one copy counts more than once. Letter by letter it finds 0 after Lock in both pages. It looks at the page in the repository unless another is named: one built before
the mend is red, so it has to be built again before this check goes into a gate.

Not run: Mac, iPhone, Windows, an Android phone, arm64, Ctrl-V in a Linux window, fills by a password manager or a keyboard's suggestion. Test values only.
