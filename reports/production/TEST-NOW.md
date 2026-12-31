# Test now: every platform's package, where it is and what to do with it

The owner, 31 December: "get all platforms ready to test as fast as possible". One page, kept by the release
session. **Test builds, for made-up vaults only**: no cryptographer has reviewed this; nothing here is signed with
the owner's identities, uploaded to a store or published beyond workflow artifacts in this repository.

Built from the train's tree `vulti-wip/app-0.0.27-d` **071fb4fd0** (Blood 0.0.27: compiler 565f42c7 `f77f9ca7…b712b`,
toolkit 7877893d). Rebuilt from main's landing commit at about 08:00 UTC on 31 December; the rows are replaced then.
A row says **awaited** where its session has not sent its package yet: that is not a package, do not go looking.

Status at 31 December 06:00 UTC: Windows, the wasm page and the extensions are there; the others awaited from their sessions.

## The packages

| Platform | Where the package is | SHA-256 | Built from | State |
|---|---|---|---|---|
| Linux .deb, .rpm, x64 | awaited (Linux session) | | | |
| Linux .deb, .rpm, arm64 | awaited (Linux session) | | | |
| Linux AppImage | awaited: whether there is one | | | |
| Windows EXE, MSI, x64 and arm64 | workflow run [52902968845](https://github.com/vultisig/vulti-blood/actions/runs/52902968845), artifacts `programs-x64` and `programs-arm64` (a GitHub sign-in is needed; gone after 2027-01-01 04:50 UTC). In each take `setup-0.0.1.exe` OR `setup-0.0.1.msi` and nothing else | x64 EXE `646fd052e6f54429115d4950f0d6332362a0c498fe305ad36f249a565d003d30`, x64 MSI `04fcd3dfc623b445463793f9478ac2c9d9427b89d223fae52f88ca01940602e2`, arm64 EXE `59c09193224245b3b205ec408bc7d2db03c3b545de7b87f0e7b9de0d34dd311e`, arm64 MSI `0aa4cc8222ec4b839f1e624d54b83a3ca7bed93b47d6d5eae7c9a85d1fd7df29` | 308fc8f7b (the final pins; an ancestor of the train's 071fb4fd0, not the train itself, which does not build for Windows without one more commit) | every step green on both processors; each of the four installed and used in its window by a script on GitHub's PCs, 55 good, 0 bad; **no person has** |
| Android APK, arm64 | awaited (Android session) | | | |
| The wasm app | <https://vultisig.github.io/vulti-blood/app.html> (the full app); <https://vultisig.github.io/vulti-blood/> (laptop, phones and a watch in one page, made-up data, keeps nothing) | a folder is served, no archive: `demo.wasm` `066a9149a4bd6b9864476ec247c3274138dfef1a87ba10984e2d2798fe731c12`, 9,669,081 bytes | branch `gh-pages` a797baf29, from commit 86a94973f (compiler 565f42c7, toolkit 7877893d). **Older than the train**: 130 files of app and core changed since | deployed, by GitHub's word; **nobody here has opened the address**; the same files were walked on a local server. Renewed from main once the train has landed (the wasm session) |
| Wear OS | awaited (Wear session) | | | |
| Browser extensions | not downloadable: built by the commands in "Extensions" below, on any machine with git and python3 | on the release session's Linux: chrome = edge `45a93118f4877a3a0aa3b1508ab843437511a795e4a27a96041c7e4003b33e8a`, firefox `3b2b162ea3e26ae2c5fb6dd07bb05067b026e56d77d75c3ac7b624d022a761f0`, try `4902a05c60d2a68c2bad6559d6eff987aef68b740d8c1a08c4fabf40b2942b04` (a Mac's zlib may pack to other bytes; the files inside are the same) | 071fb4fd0 | built, check 0 of 52; loaded in no browser from this commit |
| Mac | built by the Mac agent: "Mac" below | | | commands awaited (shell session) |
| iPhone | built by the iOS agent: "iPhone" below | | | commands awaited (shell session) |
| Apple Watch | built by the iOS agent: "Apple Watch" below | | | commands awaited (Apple Watch session) |

## Per platform: install, try, known not to work

### Linux
Awaited.

### Windows
(the Windows session)

It installs as **"Vulti Blood Screens"**, for the account alone, no administrator; beside the released Vulti and
beside "Vulti Blood", touching neither. The EXE and the MSI refuse each other: choose one.

Install:
1. Download the artifact for the processor, unzip, run the setup file.
2. It is not signed, so SmartScreen may say "Windows protected your PC": "More info", then "Run anyway".
3. On a PC WITH Windows Hello: start "Vulti Blood Screens" from the Start menu. On a PC WITHOUT, in a Command Prompt,
   every time: `set VULTI_TEST_KEYS=1 & "%LOCALAPPDATA%\Programs\Vulti Blood Screens\vulti.exe"` (stand-in keys in
   a plain file: made-up vaults only). Stay with one way: a vault made one way does not open the other.

Try first (made-up data only):
1. Add vault > "This computer and a picture key" > Continue; a made-up name > Create vault.
2. Choose a picture, save it twice in two places, Next, choose one of the two again.
3. Save a backup, Not now.
4. Add a login; lock; unlock with the picture and the vault's name; the login is there.
5. Unlock with the same picture and another name: a decoy opens.
6. Close, start again, unlock.
7. A file, a PDF, a photo, a note; copy a password and look at what Win+V shows.

Known: Windows Hello itself has never been tried by a person with this app: with it, this is the first time. Never
tried by a person: the camera, Wi-Fi, a real graphics card, Narrator, two devices of the app talking by relay on
Windows. Unsigned, unreviewed. It reaches public relays when used. It asks Windows to leave its window out of
screenshots.

### Android
Awaited. Know before you install: a package named `org.vulti.blood` that is signed with another key than the app on
the Pixel is refused by Android as an update; it installs only after that app is removed, **and its vault and keys
go with it**. A package named `org.vulti.blood.try` installs beside it and touches nothing of it.

### The wasm app
(the wasm session)

Open it:
1. Chrome, Edge or another Chromium on a computer (walked: Chromium 159, headless, on Linux). Firefox 162: only the
   tests of a host of our own were run on this build. Safari and phones: never tried.
2. `app.html`, one tab only; about 10 MB the first time.
3. Test vaults only, no real passwords. The vault stays in that browser; clearing its data deletes it.

Try first:
1. Add vault, "This computer and a picture key", a name twice, Create vault.
2. Choose a picture; half a minute or more; save it twice; Next; give one copy back.
3. Save a backup… (it cannot be skipped), then Not now.
4. + Login: site, username, password. A 2FA setup key to try: `JBSWY3DPEHPK3PXP`.
5. + a note, a card, a file. Search.
6. Lock; Unlock with the picture and the vault's name.
7. Reload the page: the vault is there, locked; open it again.
8. Settings, Backup and export: save one more. Then "Delete everything" below the app, Scan, the picture, the backup:
   all is back.
9. "Show a phone" gives a phone in the page; a vault "This computer, a phone": hold the phone up to the laptop's code.

Known not to work: linking with real devices (greyed out); installing, and opening without a network; AutoFill, the
browser extension, the ssh agent, AI agents, the menu bar, Quick Look, the camera (a picture of a code instead). The
fingerprint check always says yes. The app cannot see where a download went, so it counts two saves, not two places.
Files over 64 MB. Dropping files: tried in Chromium only. Other project pages under vultisig.github.io share its
storage.

### Wear OS
Awaited.

### Extensions (Chrome, Edge, Brave, Firefox)
Build, from a clean checkout of the commit above (no compiler needed):

```sh
git clone https://github.com/vultisig/vulti-blood && cd vulti-blood && git checkout 071fb4fd0
mkdir -p /tmp/ext/src && git archive HEAD:blood/ext browser | tar -xf - -C /tmp/ext/src
VB_NAME="Vulti Blood" VB_HOST=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- \
  VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' blood/ui_app/core/extension.blood) \
  VB_EXT_VERSION=26.46.4422 SOURCE_DATE_EPOCH=$(git log -1 --format=%ct) \
  python3 -I release/extensions.py /tmp/ext/src/browser /tmp/ext
ls /tmp/ext    # vulti-blood-try-26.46.4422.zip is the one to load unpacked
```

On Linux the whole of it is `VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh extensions OUT`, which also
searches the result. These talk to the native host `com.vulti.blood.host`, the release name: a trial app
("Vulti Blood Try", host `com.vulti.blood.try.host`) does not answer them. Which app build goes beside them on a Mac,
and the steps per browser: awaited (extensions session).

### Mac
Awaited (shell session): the exact commands for the Mac agent.

### iPhone
Awaited (shell session). Know before you build: a build under the installed app's own id goes over that app's vault
and keys and is made only with `VB_OVER_INSTALLED=yes`, on the owner's word; a build under the trial id
`org.vulti.blood.screens` (decision 84) sits beside it and touches nothing of it.

### Apple Watch
Awaited (Apple Watch session).
