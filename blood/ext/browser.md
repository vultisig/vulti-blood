# blood/ext/browser: the browser extension's source

The released app's extension (vultisig/vulti, `extension/`, Apache-2.0, © 2026 The Vulti contributors) with its own name, key and host: nothing here is built
as it lies. `mac/ui-shell/extension/own.py make TO` puts ours in; `release/extensions.py` makes the stores' packages.

- What it is: the files of `3f6bfc16`, brought to 26.9 by the released changes of 26.7 to 26.9. Version 26.9.
- Against `extension/` at v26.9 (`fd40ba83`): 18 of the 20 files are the same bytes; `background.js` and `popup.js` have besides what `3f6bfc16` has and v26.9 has not (110 lines of a diff).
- Checked with `checks/ext/test.sh CLONE` (its messages, the released unit checks, which box is which against v26.9) and `checks/ext/chrome/run.py` (Chromium, Edge, Firefox).
- What it asks of the app is one list, `blood/ui_app/tests/d_messages_tests.blood`: both sides are held to it. A message that changes, changes there.
- To take a newer release: merge its `extension/` over these files, then both checks.
