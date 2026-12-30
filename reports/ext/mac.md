# AutoFill, Safari and Chrome on the Mac: what to do

**30 December.** What changed since: the extension's source is `blood/ext/browser`, so give `--browser blood/ext/browser` to `plugins.sh` and no clone of the released app; the team, ids and
host are what `own_name.blood` says in the tree that is built. Brave was tried (`reports/handoff/mac/chrome-try.md`). In steps 8 to 10 look for these too:
- the panel and its buttons are in the vault's own colour; a warning too, but orange in a gold vault;
- with two vaults: while the panel is up the app does not change vaults; after a change the Mac's own suggestions of passkeys and codes are those of the vault in front;
- the passkey page says "You sign in to … with Touch ID, no password." and no more.

For the queue. Nothing here has run on a Mac: the Mac's sources were compiled on Linux for arm64 up to Apple's linker, and the Objective-C was read over hand-written
shapes. An experiment; test vaults only. **Never the released app, its ids (`org.vulti.app*`, `org.vulti.mac`, `org.vulti.shared`) or team 5BP27CHH4Y.**

Needs main at `0a913e5` or later (the patches are in), and the toolkit and std as for the app.

**Done already (28 December, `ui/system-mac-12.md`, `-13.md`, on scratch copies):** the library built and loaded by the signed app, German and Japanese out of `words.pack` in the app itself,
`VultiSafari.appex` built and signed, `safari.sock` there with mode 0600 and closed to a stranger (6). **Never `window FOLDER` with a bundle of the owner's names:** it takes over the real
folder's sockets. Everything else below is open.

## From the owner, once
Two development profiles on team **243DQ8379V**, each with the app group and keychain group `243DQ8379V.org.vulti.blood.screens.shared`:

| Id | Capability |
|---|---|
| `org.vulti.blood.screens` | AutoFill Credential Provider, App Groups, Keychain Sharing |
| `org.vulti.blood.screens.autofill` | the same three |

Those made earlier are for `org.vulti.blood` and `org.vulti.blood.autofill`: other ids, no use here. Safari's extension (`org.vulti.blood.screens.safari`) needs none.

## Build
```sh
export BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<its std>; V=<clone of vultisig/vulti at 3f6bfc16>; C=<certificate of 243DQ8379V>
mac/ext/one/build.sh ONE mac                              # libvulti_blood.dylib, vulti-app, vulti_fill.h
mac/ext/plugins.sh --browser $V/extension --one ONE --profile autofill.provisionprofile --sign $C PLUG
mac/ui-shell/helpers.sh --folder "Vulti Blood Screens" HELP
mac/ui-shell/bundle.sh --screens --exe ONE/vulti-app --library ONE/libvulti_blood.dylib --helper HELP/vulti-mcp --helper HELP/vulti-native-host \
  --words $V/i18n/words --icon <icns> --plugin PLUG/VultiAutoFill.appex --plugin PLUG/VultiSafari.appex --profile app.provisionprofile --sign $C --out OUT
```
Not `--extension`: the browser files are in Safari's extension, once, and the app installs the other browsers' from there. `--sign -` does not do here: macOS
loads a library only into a program of the same team. Send the linker's words if a step fails.

## Checks without a person
| | Do | Say |
|---|---|---|
| 1 | sizes: `find OUT/*.app -type f -exec stat -f '%z %N' {} + \| sort -rn` | the whole, the library, both `.appex`, both helpers |
| 2 | the same app the plain way (`bundle.sh --exe <blood build app.main>`): its start to the first frame, five times each, at a load under 2 | both medians. **If the library's start is slower by more than 10 ms the plain way stays** |
| 3 | `otool -L` of `VultiAutoFill`; `codesign --verify --deep --strict` | the library by `@rpath`, no Swift library of ours; whole |
| 4 | `harness-helpers/build.sh OUT2 relays`, then `mcp pending`, `mcp twice`, `mcp late`, `mcp update 50 1`, `host sizes`, `host sessions 300 1`, `mcp sessions 300 1` | mismatches: 0 each. The helpers changed (`helpers.patch`) and the Swift ones cannot be built on Linux |
| 5 | `mac/ui-shell/helpers-check.py` as before | the same as before |
| 6 | `ls` of `~/Library/Group Containers/243DQ8379V.org.vulti.blood.screens.shared` while the app runs | `safari.sock` is there, mode 0600; a script that connects to it gets nothing |

## With a person
Browsers: a profile of their own, WITHOUT the released extension. A made-up vault with two logins for one site, one with a 2FA code, and a passkey.

| | Do | Must be seen |
|---|---|---|
| 7 | System Settings, AutoFill & Passwords: Vulti Blood Screens on | it is listed. **With its icon?** The released extension carries its own (630,604 bytes); ours has none. If it is blank: `AppIcon.icns` into the extension, 36,204 |
| 8 | Safari, a login page, the key icon, Vulti | one Touch ID, both fields filled. Time from the click to the panel, beside the released app's: `log stream --predicate 'process == "VultiAutoFill"'` or a film |
| 9 | the same with the Mac in German | the panel in German: it read the app's `words.pack`. English means the sandbox refused: say so, and the pack goes into the extension (213,835) |
| 10 | a 2FA field; a passkey made and used (webauthn.io); a site with a similar name | as `shell.md` section 5's table |
| 11 | the app quit; steps 8 and 10 again | the same: the extension needs no app |
| 12 | Safari, Settings, Extensions: Vulti on; the popup's Get, Save, Generate, a card; then the same with the app quit | filled; the app starts by itself in the background |
| 13 | Chrome: Settings of the app, AutoFill, the steps for Chrome; Get, Command-Shift-L, Save, "Save 2FA code" on a page with a real QR code | as in the released app |
| 14 | `footprint VultiAutoFill` while its panel is up | the number, beside the released extension's |
