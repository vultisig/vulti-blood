# Entry 115: the browser extension in Brave, with a trial app

2026-12-30. `DEV` is the folder that holds the `vulti-blood` checkout. Made-up data only.

**State: ready to try, with one thing to know first.** Brave on this Mac reads the host file from *Chrome's* folder, not from its own. The trial app writes
both files itself when it is opened with a vault in it (step 1). The yes of 30 December names Brave's folder only, so the file in Chrome's folder was not placed by hand.
Do step 1 only if a new file `com.vulti.blood.try.host.json` in Chrome's folder is fine too. The released app's own two files stay as they are.

## The five steps

1. Open `DEV/vulti-blood/target/try/Vulti Blood Try.app`. Add a vault, all made up, with one made-up login for a test site. Quit the app and open it again: this start writes the host files.
2. In Brave open `brave://extensions` and turn on Developer mode.
3. Load unpacked, Command-Shift-G, `~/Library/Application Support/Vulti Blood Try/Vulti Extension`. Its name is "Vulti Blood Try", its id `giombcnemgpojlaibciioemelcgpcjmm`.
4. Pin it. If it says the app isn't reachable: quit and open the trial app, restart Brave, try once more.
5. On the test site's login page click the pinned button, then Get. Not Command-Shift-L: the released extension has the same keys.

There is no ready vault and so no password to give: a vault's keys belong to the program that made it, and the test vault was made by the build with the tests' driver.
The shipping app cannot open that one. A new one needs the window and Touch ID, which are the owner's.

If it says "Too many tries": the tests used up the trial app's allowance of lookups while locked. One comes back every 10 minutes, all within an hour. Unlocking does not give them back.

## What was built

| | |
|---|---|
| Commit in `target/try` | `541e879c7be9978157b91367419b402525b9aeb1` (`vulti-wip/ext-hosts-at-start`), plus the six trial names in `own_name.blood`, not committed |
| Built before it, for comparison | main `c83b41f7a26f6911194dee014fc1b0045f625d99`, the same names |
| Extension | `extension` of the vulti repository at `3f6bfc16` |
| Names | "Vulti Blood Try", `org.vulti.blood.try`, host `com.vulti.blood.try.host` |
| Signature | team 243DQ8379V, hardened runtime, no profile; no AutoFill and no Safari extension inside |
| Cold build, main | about 2 min 11 s: std 17, app 102, helpers 6, bundle 6 (nice 19, 4 jobs, load 24 to 30) |
| Branch, warm cache | app 73 s, helpers 4 s, bundle 2 s |
| `vulti-blood` | `0ea0481e635a60891c9de603772e44dd093d8676e38a84b26ebe0cca24d8dec0` |
| `vulti-mcp` | `c2b9050f871a6d259900736323ce3e169224657b3ea49f0b683ec9e9211c5a69` |
| `vulti-native-host` | `4adea92da0b20767478a2e9f00f9d8fae22bc8564a2cf8811265a8d7d284f8ab` |

`app.sh` ended with exit 1 both times, though both programs were built: `NOT THE SAME no_driver.o +[VBAwake vbPairingDisplay:] 1 bodies, 0 in the one with the driver`. Not mended.

Tools (entry 119): blood 0.0.23 (#a6b7e1c4, store vintage #ce5d0f30); Apple clang 21.0.0 (clang-2100.4.1.1); ld-27106.1; Xcode 27.2 (27B52).
`BLOOD_LIBLLVM=/opt/homebrew/opt/llvm@22/lib/libLLVM-22.dylib`, sha256 `3254f266415c302894d3efb930e52337c4250026f8e21940cf3954563f60f977`; `BLOOD_CC` and `BLOOD_RELEASE_CC` not set.
That this library is the one used is known from the variable only: `DYLD_PRINT_LIBRARIES=1 blood --version` did not show it being loaded.

## What the app writes at start

| Build | Vault | Host files and extension folders |
|---|---|---|
| main | none | none |
| main, with the driver | made up, locked | none (no extension folder in its own folder, no host file in Brave's or Chrome's) |
| branch | none | none |
| branch, with the driver | made up, locked | both extension folders; `com.vulti.blood.try.host.json` for Brave and for Chrome |

The branch was started over a made-up home folder, so nothing went to the real Chrome folder. So on the branch too **a first start without a vault writes nothing**.
Whether making the vault is enough without a new start was not tried.

sha256 of the released app's files, the same in Brave's and Chrome's folders. Unchanged by size, date and SHA-1 from before the first start to the end (SHA-256 taken at the end only);
the copies in the made-up home were unchanged by the branch's start:
- `com.vulti.host.json` `7d6f4f1e436342403606f2e79faa7823b6bdc7dcaf5e657711c9d135291b695e`
- `com.vulti.host.dev.json` `41deea85d55ea6a1b68fbffa5a894e66f30586e76af4d6575785dbd364721d6f`

## Where Brave looks

Brave 159.1.101.63, a home folder of its own. With the file in Brave's folder only, the helper was never started. With it in `Google/Chrome/NativeMessagingHosts`, it was.
So the app's file in Brave's folder does nothing in this version.

## Brave, a profile of its own, local pages

**The signed bundle itself** (main, the build with the driver, vault locked; the driver's "Touch ID" always says yes):
- Two login pages (s001, s002): filled, sent, signed in. Shields on and off.
- A save is offered ("Save the login you just used as ana@example.com?"). That it was kept is not shown: the check said `"ok":false`.
- A one-time code (s049): **not filled**, "Nothing to fill on this page", also with "Code on one device" pressed. The app's answer had no code in it. Cause not found.
- The same two pages on the branch's build: every try was refused with "Too many tries. Wait a minute." So filling is **not shown for the branch's build**.

**The site list, with the tests' own app** (main's code, the Mac's real check of the caller):

| Run | Sites | At once | By itself, again | Failed |
|---|---|---|---|---|
| All but agent and sign-up, Shields on | 143 | 139 | 2 (s053, s063) | s050 s062 |
| The same, Shields off | 143 | 137 | 1 (s070) | s050 s053 s062 s075 s167 |
| Locked, Shields on | 122 | 118 | 1 (s062) | s050 s053 s075 |
| Locked, Shields off | 122 | 118 | 0 | s050 s053 s062 s075 |
| Agent fill and sign-up, Shields on | 29 | 13 | 0 | s113-s116 s119 s122-s128 s169-s172 |
| The same, Shields off | 29 | 13 | 0 | the same 16 |

- s050, s053, s062, s075: `2FA code filled (from the vault): wanted true, got false {"steps":["id","home"],...,"events":["signed-in"]}`. The site did sign in; the test never saw the code page. Which of the two is at fault is not shown.
- s167: `Fill card offered and the card filled: wanted true, got false {"offered":false,"status":""}`, at a load of up to 122. It passed with Shields on.
- Sign-up: `its report says why: a sign-up form: wanted true, got false []`. s122 also: `Invalid parameters Failed to deserialize params.text`. Agent fill: `{"after":null,"reports":[]}`. Not traced.
- Shields off was checked by a canvas page: 258 changed pixels with Shields on, 0 with them off.

## What is on the Mac now, and how to remove it

Quit the trial app first. Each by itself:
1. The extension: `brave://extensions`, Remove on "Vulti Blood Try".
2. `~/Library/Application Support/BraveSoftware/Brave-Browser/NativeMessagingHosts/com.vulti.blood.try.host.json` (placed by hand).
3. After step 1 of the five: the file of the same name in `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/`, and in the folders of other browsers that are installed.
4. `~/Library/Application Support/Vulti Blood Try` (the extension folders were laid there by hand with the app's own code; after the trial, the vault too).
5. `/Users/Shared/Vulti Blood Try`.
6. `~/Library/Preferences/org.vulti.blood.try.plist`.
7. In Keychain Access, the items `org.vulti.blood.try` and `org.vulti.blood.try.shared`, and no others.
8. `DEV/vulti-blood/target/try`.

Never remove `com.vulti.host.json` or `com.vulti.host.dev.json`: they are the released app's.
