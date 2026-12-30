# The iPhone's two extensions

**30 December.** On Linux: 109 of 109 and 73 of 73, the three Objective-C files read over stubs. New since the 27th, with 26.9's words: the panels wear the vault's colour, and hold the vault in front while
they are up. Apple's compiler has still not seen them; the steps below stand. `blood/ui_shell/listed.blood` is not reached from the iPhone's app yet, so iOS suggests no passkeys or codes by itself.

27 December 2026, for decision 58. An experiment for test vaults; no cryptographer has reviewed it. **Nothing here has run on an iPhone or in a simulator, and Apple's compiler has not seen it.**
Folder: `ios/ext`. Released: `3f6bfc16`, `apple/AutoFill`, `apple/ShareAction`, `apple/Shared/Extension`.

## What there is
| | Released (Swift) | Here |
|---|---|---|
| AutoFill: a site's logins, search, look-alike warning, codes, passkeys made and used | yes | the Mac AutoFill's Blood rules (`app.fill`), unchanged but for one mend, in the iPhone's words |
| "Save this password" (iOS 26.2 on) | yes | `sheet.blood`, over the app's own locked Add |
| Share sheet: Get, change the site, copy with the clipboard's minute, New login | yes | `sheet.blood` |
| **A code that needs another device** | the sheet itself calls the other devices over the network, and fills the code | **missing.** The half is left for the app, and the panel says so in the released app's own words for "nobody answered" |
| The daily reminder after a save | set by the extension | missing: the app sets it when it next opens |
| Import from other password apps | declared here, done by the app | not declared: the iPhone app does not take it yet |

The Objective-C is `Panel.m` (iOS's own list, fields and bar for both), `AutoFill.m` and `Share.m`. They decide nothing. Both extensions use one
`VultiFill.framework`, so the core is there once for the two of them. The app's own copy of the core is a second one.

## Shown on Linux
| Check | Result |
|---|---|
| `check/test.sh`: the share sheet and the save, called as `Panel.m` calls them | 104 of 104 |
| The Mac AutoFill's test on the same library | 60 of 60 |
| `check/broken.sh`: copies with one fault each | 12 of 12 noticed |
| `lib.sh ir`: the Blood sources for arm64 iOS | 108 objects with all of the calls in them; what is left for Apple's linker has no name of macOS's own parts, of the toolkit or of the network |
| `check/read.sh`: the Objective-C against stubs written by hand | reads. That finds a wrong name, not a wrong belief |
| Memory of the whole test, at most | 12 MB. iOS's own part and the screen are not in it |

The names of the calls iOS makes come from developer.apple.com. A misspelt one would never be called and nobody would be told, so `build.sh` looks for each in the SDK.

**Found on the way:** after AutoFill filled a password of up to 23 letters, one copy of it stayed in memory unwiped. The Mac's extension has the same fault.
Mended on main (`70af218`); the first two versions of the check missed it or two broken copies that do not wipe, and were made stricter for that.

Rerun on 28 December on main at `e5cde20`, toolkit `e83a66ea`: 104 of 104 and 60 of 60. The broken copies and the arm64 compile are of the 27th.

On 29 December the patched Blood 0.0.25 compiler at `f81cf33e`
built the Linux release static library using the synthetic stand-ins.
`ios/ext/check/test.sh` passed 109 of 109 share and save checks and
60 of 60 AutoFill checks against that same library. Pending saves are
now consumed when work is discarded. The added case drops the task
before the worker starts, verifies a second discard is refused and
checks that no prompt appears and the form can be retried. This run
does not exercise Apple's extension host, native panels or providers.
The earlier broken-copy and ARM64 results have not been repeated for
this change.


## For the session that makes the app
- `ios/ext/build.sh sim|device OUT` makes `OUT/PlugIns` and `OUT/Frameworks`: copy both into the app, then sign the app (`ios/ui_shell/build.sh` does not do it yet). It takes the
  app's ids by the same patch as `ios/ui_shell/workspace.sh`; another `VB_APP_PATCHES` there, the same here.
- Ids: `org.vulti.blood.autofill` and `org.vulti.blood.share`, app group `group.org.vulti.blood.shared`, keychain group `<team>.org.vulti.blood.shared`: read out of `own_name.blood`,
  not written in the script.
- **They find no vault until the app has left its stand-in keys.** They read the app group's folder and the key in the shared keychain group, as on a Mac.
- **iOS 17.4:** `blood/ui_shell/listed.blood` names `ASOneTimeCodeCredentialIdentity`, which is there from iOS 18 on. Linked as usual, the app would not start on 17.4 either:
  `-weak_framework AuthenticationServices`, as here. By reading Apple's page and the objects; seen nowhere.
- The words are the app's: `words.pack` or `words/` at the top of its bundle.

## For the queue (iOS)
Needs `VULTI`, a clone of vultisig/vulti at `3f6bfc16`, to read alone; an SDK of iOS 26.2 or later.

1. `ios/ext/build.sh sim /tmp/vb-ext/s` and `ios/ext/build.sh device /tmp/vb-ext/d`, unsigned. Apple's compiler sees the three files for the first time: every error and warning whole. The three sizes.
2. With the app that has its real keys, both folders in it, in the simulator, a made-up vault with two logins for one site and one with a code:
   Settings, General, AutoFill & Passwords: Vulti Blood is listed and can be turned on.
3. Safari, a login page, the key over the keyboard: the panel, one Face ID, both fields filled. A picture of the panel with two logins.
4. The panel in German with the simulator in German. In English, the extension could not read the app's bundle.
5. A page that asks for a new password, sent off: iOS offers to save; the form is filled in; Save; Get finds it.
6. Share from Safari: Get; tap the site; New login with Generate; Copy, and after 70 seconds the clipboard is empty.
7. All of 1 to 3 in a simulator of iOS 17.4 too, if one can be had: that it starts, and that a login with a code is filled.
8. `footprint` of VultiAutoFill with its panel up, beside the released one's.

On an iPhone later it needs two more development profiles from the owner, for `.autofill` and `.share`.
